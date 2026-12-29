// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The Web runtime: the mounted tree over DOM elements, the browser's window around it, and the turn.
/// Design: docs/design/platforms/web/runtime.md#the-web-runtime
@MainActor
final class WebRuntime {
    /// The one runtime of the page.
    static var shared: WebRuntime?

    /// What the host says for whoever reads its log: the browser's console.
    static var log = HostLog(host: "Web")

    let frameClock: WebFrameClock

    /// Whether the user asked for less motion: every animation arrives at once.
    private let reducesMotion: () -> Bool

    /// Where the children of the page's traveling layouts stand, read around each call's changes.
    let placements = WebPlacements()

    /// What the application is - its name, identifier, version - which the core tells the application.
    let application: HostApplicationInfo

    /// What the browser keeps the application's values under: its identifier, else its name.
    var keptUnder: String { application.packageName.isEmpty ? application.name : application.packageName }

    /// What the host hears the page by - its focus and visibility, its leaving, the user's appearance - for as
    /// long as it runs the page.
    private(set) var pageListeners: [Int32] = []

    /// The parts every host holds alike, each element's Web half a `WebElement`.
    private(set) lazy var runtime = HostRuntime(
        clock: frameClock, reducesMotion: reducesMotion,
        makeNative: { [unowned self] element in WebElement(element, host: self) }, log: { WebRuntime.log.error($0) },
        views: { WebDOMView.liveCount })

    /// The Web's part of the acts and of the files, and what performs them and answers them by the host layer's rules.
    private(set) lazy var actToolkit = WebActToolkit(runtime: self)
    private(set) lazy var acts = HostActPerformer(
        toolkit: actToolkit, files: WebFileToolkit(runtime: self), network: WebNetworkToolkit(), answers: runtime.core,
        tree: { [unowned self] in runtime.tree })

    /// The windows the tree holds, each with its controller, in the tree's order. The browser shows the first.
    let roster = WindowRoster<WebWindowController>()

    /// The window element the browser shows, which a question and a file dialog stand over.
    var shownWindow: MountedElement? { roster.windows.first?.element }

    /// The window a window's act asks in: the one the browser shows, where the act names it or none; nil for
    /// another.
    func window(asked element: MountedElement?) -> MountedElement? {
        guard let shownWindow, element == nil || element?.enclosing(type: .window) === shownWindow else { return nil }
        return shownWindow
    }

    /// The popovers shown since their pages last stood in sight, by their mounts.
    private struct ShownPopover {
        weak var element: WebElement?
    }

    private var shownPopovers: [UInt64: ShownPopover] = [:]

    func popoverShows(_ popover: WebElement) {
        shownPopovers[popover.element.mount] = ShownPopover(element: popover)
    }

    /// Takes down each menu whose page is out of sight now, and each popover whose view is - its page covered, its tab another,
    /// itself hidden by a state alone: a popover waits to come back with it.
    private func hideCoveredPopovers() {
        WebMenu.hideCovered()
        // The later made first: one in another goes before the browser takes it down with that one.
        for (mount, shown) in shownPopovers.sorted(by: { $0.key > $1.key }) {
            guard let popover = shown.element, popover.element.lifecycle == .active, popover.element.asksToShow else {
                shownPopovers[mount] = nil
                continue
            }
            guard popover.popoverLostItsPage else { continue }
            shownPopovers[mount] = nil
            popover.configurePopover()
        }
    }

    /// What is kept of the scenes for the page's next start.
    let scenes = SceneKeeper()

    /// A runtime of `application`, on the page's clock or on `clock`, with the motion `reducesMotion` allows.
    init(
        application: HostApplicationInfo, clock: (() -> Double)? = nil,
        reducesMotion: @escaping () -> Bool = { MainActor.assumeIsolated { WebRelay.reducesMotion } }
    ) {
        self.application = application
        frameClock = clock.map { WebFrameClock(now: $0, ticksWithBrowser: false) } ?? WebFrameClock()
        self.reducesMotion = reducesMotion
        runtime.toolkit = self
    }

    /// Starts the host in the page: told what the page stands on, the application rendered in one new scene, and a
    /// turn after every call the page makes from then on.
    /// Design: docs/design/platforms/web/runtime.md#starting
    static func start(application: HostApplicationInfo) {
        WebRuntime(application: application).run()
    }

    /// Runs this host in the page, in place of any before it, on the page's thread claimed as the UI thread.
    func run() {
        runtime.core.claimUIThread()
        WebRelay.start()
        Self.shared = self
        let core = runtime.core
        WebRelay.afterEntry = { [weak self] in self?.entryEnded() }
        pageListeners = [
            WebRelay.listener { [weak self] in self?.pageChanged(WebRelay.pageState) },
            WebRelay.listener { [weak self] in self?.runtime.ending() },
        ]
        WebRelay.listenToPage(changed: pageListeners[0], leaving: pageListeners[1])
        let shortcuts = WebRelay.listener { [weak self] in self?.pressedShortcut() }
        let keys = WebRelay.listener { [weak self] in self?.pressedKey() }
        pageListeners += [shortcuts, keys]
        WebRelay.hear(WebRelay.body, .shortcut, shortcuts)
        WebRelay.hear(WebRelay.body, .key, keys)
        // Layouts hear the focus move between their descendants. Design: docs/design/host/runtime.md#the-focus
        let focus = WebRelay.listener { [weak self] in
            self?.runtime.tree.root?.reportLayoutFocus { held in
                (held.native as? WebElement)?.view.map { WebRelay.holdsFocus($0.node) }
            }
        }
        pageListeners.append(focus)
        WebRelay.listenToFocus(focus)
        // A link into the application is the page's address with a fragment, as it starts and as the fragment moves.
        // Design: docs/design/platforms/web/runtime.md#a-link-opened
        let links = WebRelay.listener { [weak self] in
            let address = WebRelay.pageLink
            if !address.isEmpty { self?.runtime.openLinksInAWindow([address]) }
        }
        pageListeners.append(links)
        WebRelay.listenForLinks(links)
        // A phone's keyboard over the page stands in the foot of its safe area.
        // Design: docs/design/platforms/web/pages.md#the-keyboard
        let viewport = WebRelay.listener { [weak self] in
            let told = WebRelay.viewport
            self?.viewportMoved(layout: told.layout, top: told.top, visible: told.visible, scale: told.scale)
        }
        pageListeners.append(viewport)
        WebRelay.listenToViewport(viewport)
        runtime.start(
            realizing: WebRegistrations.registry.realization, unrealized: WebRealization.unmade,
            register: WebRealization.register,
            complainingTo: WebRuntime.log,
            environment: {
                WebEnvironment.report(to: core, application: application)
                pageListeners.append(WebEnvironment.watch { [weak self] in
                    self?.runtime.environmentChanged { WebEnvironment.reportChanging(to: core) }
                })
                // Design: docs/design/host/layout.md#the-users-text-size
                let textSize = WebRelay.listener { [weak self] in self?.runtime.textSizeChanged() }
                pageListeners.append(textSize)
                WebRelay.listenToTextSize(textSize)
            },
            kept: { WebKeptValues.readKept(into: core, application: keptUnder) },
            // The scenes kept when the page was left come back; else the window launch opens.
            windows: { scenes.restore(WebKeptValues.readScenes(keptUnder), in: runtime) },
            // The start is a call from the page too: what it puts in the page ends with it.
            turns: { WebRelay.entry {} })
    }

    /// A key going down before the element holding the keyboard has it, sent to a view taking it (`KeyPresses`) -
    /// the element holding the focus, or for Escape a divider the hand moves on the page in front; where one takes
    /// it, nothing else hears the key.
    private func pressedKey() {
        let told = (0...4).map { Int32(WebRelay.eventNumber($0)) }
        guard let pressed = WebShortcuts.shortcut(named: told[0], written: told[1], physical: told[3], held: told[2]),
              let window = runtime.tree.root?.first(type: .window),
              let controller = roster.windows.first(where: { $0.0 === window })?.1
        else { return }
        guard KeyPresses.press(
            pressed.key, modifiers: pressed.modifiers, focused: holder(under: window),
            page: controller.shownWindow.frontPage, typing: WebShortcuts.typing(told[4]), in: runtime)
        else { return }
        WebRelay.takeEvent()
    }

    /// A key pressed in the page reaching the element of the window stating it as a shortcut; where one takes it,
    /// the browser does nothing more with the key.
    private func pressedShortcut() {
        let told = (0...4).map { Int32(WebRelay.eventNumber($0)) }
        guard let shortcut = WebShortcuts.shortcut(named: told[0], written: told[1], physical: told[4], held: told[2]),
              let window = runtime.tree.root?.first(type: .window),
              KeyboardShortcuts.press(
                  shortcut, under: window, in: runtime, typing: WebShortcuts.typing(told[3]),
                  focused: holder(under: window))
        else { return }
        WebRelay.takeEvent()
    }

    /// The element under `window` holding the focus: the deepest whose node holds it.
    private func holder(under window: MountedElement) -> MountedElement? {
        KeyPresses.holder(under: window) { held in
            (held.native as? WebElement)?.view.map { WebRelay.holdsFocus($0.node) } ?? false
        }
    }

    /// The outermost call from the page ends with a turn, and asks the page to call again where work is left or a
    /// job kept for later comes due (`WebRelay.entry`).
    /// Design: docs/design/platforms/web/runtime.md#the-relay
    func entryEnded() {
        runtime.pump.turn()
        placements.settle()
        // A layout this call placed no child of stands as the browser has it.
        if let window = shownWindow { runtime.travelingLayouts.passEnded(in: window.mount) }
        // What the call laid out says where it stands before the browser draws, so a size read from a frame is
        // drawn with the page it measures.
        if runtime.frames.reportLaidOut() {
            runtime.pump.turn()
            placements.settle()
        }
        if let wait = runtime.core.nextWake { WebRelay.wake(after: wait) }
    }

    /// Shows the first window element in the browser's window - a window the tree no longer holds closes, what was
    /// asked over it answered as dismissed - each told once, in its turn, that it was made.
    private func showWindows() {
        let shown = roster.windows.first?.controller
        roster.update(
            root: runtime.tree.root, make: { [runtime] in WebWindowController($0, runtime: runtime) },
            close: { [actToolkit] closing in
                if closing === shown { actToolkit.windowWent() }
                closing.close()
            })
        acts.windowsOpen(roster.windows.map(\.element))
        if let (element, controller) = roster.windows.first {
            element.reportOnScreenKeyboard(keyboard > 0)
            controller.present(element, in: runtime)
            controller.refreshChrome()
        }
    }

    /// The page's tab shows or not, and the page holds the keyboard or not: the window it shows is put away while
    /// its tab hides - it stops - and is the one in front while the page holds the keyboard.
    /// Design: docs/design/platforms/web/runtime.md#the-window
    func pageChanged(_ state: (shown: Bool, focused: Bool)) {
        guard let window = roster.windows.first?.element else { return }
        runtime.windowStateChanged(window, inBackground: !state.shown, activated: state.shown && state.focused)
    }

    /// How far a phone's keyboard stands over the page's foot now, in CSS pixels.
    private(set) var keyboard = 0.0

    /// The visible part of the page moved, as the browser tells it - the page's viewport `layout` high, the part of it
    /// visible from `top`, `visible` high, at `scale`: the foot of the safe area keeps clear of the keyboard it leaves.
    /// Design: docs/design/platforms/web/pages.md#the-keyboard
    func viewportMoved(layout: Double, top: Double, visible: Double, scale: Double) {
        let height = WebKeyboardPlace.height(layout: layout, top: top, visible: visible, scale: scale)
        guard height != keyboard else { return }
        keyboard = height
        roster.windows.first?.element.reportOnScreenKeyboard(height > 0)
        WebRelay.useKeyboard(height)
    }

    /// Writes the window's chrome again from what it shows now.
    func refreshChrome() {
        roster.controllers.first?.refreshChrome()
    }

    /// Where a page's content may stand on the page: the window's room below its bar, which stands over the room's
    /// top - as deep as the room keeps its content clear of it - or the whole room where no bar shows.
    /// Design: docs/design/platforms/web/pages.md#the-safe-area
    var contentBox: Rect {
        guard let window = roster.controllers.first?.window else { return Rect(x: 0, y: 0, width: 0, height: 0) }
        let room = WebRelay.box(of: window.room.node)
        let bar = WebRelay.box(of: window.bar.node)
        let top = max(room.y, bar.height > 0 ? bar.y + bar.height : room.y)
        return Rect(x: room.x, y: top, width: room.width, height: max(0, room.y + room.height - top))
    }
}

extension WebRuntime: RuntimeToolkit {
    var localClock: HostLocalClock { WebRelay.clock }

    /// The browser's places are read once the call into Swift ends.
    /// Design: docs/design/host/runtime.md#two-rectangles
    var laysOutAfterFrame: Bool { true }

    /// The zone a browser tells no change of, read again as the page comes back to the front; the languages it
    /// tells (`languagechange`).
    /// Design: docs/design/host/runtime.md#facts-read-again-at-the-front
    func readEnvironmentAgain() {
        let core = runtime.core
        runtime.environmentChanged { WebEnvironment.reportChanging(to: core) }
    }

    func presentRendered(touchedChrome: Bool) {
        // Before a sheet's dialog comes, which closes every popover itself.
        hideCoveredPopovers()
        if touchedChrome { showWindows() } else { roster.controllers.first?.adaptSidebar() }
        // What a render wrote may move a view without resizing it, which no observer of the page tells.
        runtime.frames.laidOut()
        showWaitingPopovers()
        if let text = scenes.changed(root: runtime.tree.root) { WebKeptValues.writeScenes(text, application: keptUnder) }
    }

    func presentFrame(movedChrome: Bool) {
        hideCoveredPopovers()
        if movedChrome { showWindows() }
        // What a frame wrote may move a view without resizing it, which no observer of the page tells.
        runtime.frames.laidOut()
        // A popover a state alone opened, with no render, holds those waiting for it.
        showWaitingPopovers()
    }

    private func showWaitingPopovers() {
        for popover in runtime.tree.takeWaitingPopovers() { popover.web.configurePopover() }
    }

    func perform(_ call: HostActCall) {
        acts.perform(call)
    }

    func open(link address: String) {
        acts.open(link: address)
    }

    func focus(_ element: MountedElement) {
        acts.focus(element)
    }

    func cancelBarSearch(_ element: MountedElement) {
        guard let field = (element.native as? WebElement)?.view as? WebTextInputView else { return }
        field.closeBarSearch()
    }

    func turn(_ toggle: MountedElement) {
        ((toggle.native as? WebElement)?.view as? any WebToggling)?.turnAsTheUser()
    }
}
