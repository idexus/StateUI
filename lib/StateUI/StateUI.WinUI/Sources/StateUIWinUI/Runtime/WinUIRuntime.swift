// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// The WinUI runtime: the mounted tree over WinUI elements, the window around it, and the turn.
/// Design: docs/design/platforms/winui/runtime.md#the-winui-runtime
@MainActor
final class WinUIRuntime {
    /// The one runtime of the process, made when WinUI stands.
    static var shared: WinUIRuntime?

    /// What the host says for whoever reads its log: standard error, or wherever a test listens.
    static var log = HostLog(host: "WinUI", output: WinUILog.write)

    let frameClock: WinUIFrameClock

    /// Whether the user asked for less motion: every animation arrives at once.
    private let reducesMotion: () -> Bool

    /// The parts every host holds alike - the core's link, the motions, the display cycle, the mounted tree and
    /// the turn - each element's WinUI half a `WinUIElement`.
    private(set) lazy var runtime = HostRuntime(
        clock: frameClock, reducesMotion: reducesMotion,
        makeNative: { [unowned self] element in WinUIElement(element, host: self) }, log: { WinUIRuntime.log.error($0) },
        views: { WinUIView.liveCount })

    /// What is kept of the scenes for the next start: Windows restores no windows.
    let scenes = SceneKeeper()

    /// WinUI's part of the acts: the clock, the dialogs, Narrator, the focus, the store.
    private(set) lazy var actToolkit = WinUIActToolkit(runtime: self)

    /// WinUI's part of the files the user opens and saves, and of what Windows launches.
    private(set) lazy var fileToolkit = WinUIFileToolkit(runtime: self)

    /// WinUI's part of the requests the application sends.
    private(set) lazy var network = WinUINetworkToolkit()

    /// What performs the acts the application calls, and answers them, by the host layer's rules.
    private(set) lazy var acts = HostActPerformer(
        toolkit: actToolkit, files: fileToolkit, network: network, answers: runtime.core,
        tree: { [unowned self] in runtime.tree })

    /// The windows the tree holds, each with its controller, in the tree's order.
    private let roster = WindowRoster<WinUIWindowController>()

    /// A controller for each window element the tree holds, in the tree's order.
    var windows: [WinUIWindowController] {
        roster.controllers
    }

    /// The first window of the first scene; nil before there is one.
    var window: WinUIWindow? {
        windows.first?.window
    }

    /// The window the user is in: the one activated last, else the first.
    var userWindow: WinUIWindow? {
        let front = runtime.sessionPhases.activatedLast(among: roster.windows.map(\.0))
        return front.flatMap { controller(of: $0)?.window } ?? window
    }

    /// The window a window's act asks in: the one `element` stands in, or, where nil, the one the user is in; nil
    /// where `element` stands in no window shown.
    func window(asked element: MountedElement?) -> WinUIWindow? {
        guard let element else { return userWindow }
        return controller(of: element)?.window
    }

    /// The window element whose window is `window`.
    func element(of window: WinUIWindow) -> MountedElement? {
        roster.windows.first { $0.controller.window === window }?.element
    }

    /// A runtime on the performance counter and WinUI's frames, or on `clock` and the frames its owner gives, with
    /// the motion `reducesMotion` allows.
    init(clock: (() -> Double)? = nil, reducesMotion: @escaping () -> Bool = { !stateui_winui_animations_enabled() }) {
        frameClock = clock.map { WinUIFrameClock(now: $0, ticksWithWinUI: false) } ?? WinUIFrameClock()
        self.reducesMotion = reducesMotion
        runtime.toolkit = self
        // A pass is over in the next turn posted: WinUI lays out before the queue's next message.
        runtime.afterLayout.askForPassEnd = { stateui_winui_post_turn() }
    }

    /// WinUI stands on this thread: the host claims it as the UI thread, then starts.
    /// Design: docs/design/platforms/winui/runtime.md#starting
    /// Windows asked the application to open `addresses` - links of a scheme it registered: each reaches a window by
    /// the host layer's rule.
    /// Design: docs/design/platforms/winui/runtime.md#a-link-opened
    func openLinks(_ addresses: [String]) {
        for address in addresses { runtime.openLink(address) }
    }

    nonisolated static func launch() {
        CoreLink().claimUIThread()

        MainActor.assumeIsolated { _ = start() }
    }

    /// Starts the host: the application rendered whole, then the doorbell for everything after.
    @discardableResult
    static func start() -> WinUIRuntime {
        shared?.runtime.endPresentation()

        let previous = shared
        let host = WinUIRuntime()
        shared = host
        host.start(restoringKept: previous == nil, turns: WinUIDoorbell.install)
        WinUIMainQueue.watch()
        stateui_winui_watch_environment()
        return host
    }

    /// The user answered a question put under `ticket`, or WinUI could not ask it: its caller hears the answer, and
    /// what it changes renders.
    func answered(ticket: Int64, _ answer: Result<HostQuestion.Given, ActFailure>) {
        actToolkit.answered(ticket: ticket, answer)
    }

    /// The words of the prompt asked under `ticket` changed, an input method `composing` them or not.
    func promptTyped(ticket: Int64, _ words: String, composing: Bool) {
        actToolkit.typed(ticket: ticket, words, composing: composing)
    }

    /// Windows said the theme, the power, the network or a screen changed, or a window moved onto another screen: the
    /// core hears it, and renders what it changed.
    func environmentChanged() {
        runtime.environmentChanged {
            WinUIEnvironment.reportChanging(to: runtime.core)
            if let window { WinUIEnvironment.reportDisplay(to: runtime.core, window: window) }
        }
    }

    /// The window numbered `number` was activated, deactivated, or sent to the background or back - minimized or
    /// hidden: the host layer settles what that means for the application, its scenes and its windows, where it
    /// is one of this runtime's windows.
    /// Design: docs/design/platforms/winui/runtime.md#the-applications-phase
    func windowStateChanged(number: Int64, inBackground: Bool, activated: Bool) {
        guard let controller = windows.first(where: { $0.window.number == number }), !controller.window.isClosed,
              let element = controller.element
        else { return }
        runtime.windowStateChanged(element, inBackground: inBackground, activated: activated)
    }

    /// The focus moved somewhere: each observing layout hears where it stands, a view holding it where it or a view in it
    /// has it.
    /// Design: docs/design/host/runtime.md#the-focus
    func focusMoved() {
        runtime.tree.root?.reportLayoutFocus { held in
            (held.native as? WinUIElement)?.view.map { stateui_winui_focused($0.handle) }
        }
    }

    /// The user asks to close the window numbered `number`: whether it closes now, by the host layer's rule - one
    /// the tree is closing does, unasked.
    /// Design: docs/design/platforms/winui/runtime.md#a-window-asked-before-it-closes
    func windowCloseRequested(number: Int64) -> Bool {
        guard let controller = windows.first(where: { $0.window.number == number }), !controller.window.isClosed,
              let element = controller.element
        else { return true }
        return runtime.userAsksToClose(element)
    }

    /// A layout pass of the window numbered `number` is over, before its frame is drawn: what reads a frame says where it
    /// stands; whether anything was laid out to say.
    func windowLaidOut(number: Int64) -> Bool {
        // The pass leaves out a layout whose children measure as they did: it stands as it did.
        // Design: docs/design/host/motion.md#layout-motion
        if let window = windows.first(where: { $0.window.number == number })?.element {
            runtime.travelingLayouts.passEnded(in: window.mount)
        }
        // What the pass placed is drawn by its size, and laid out again with what the reports move, before the frame is drawn.
        let drew = WinUIView.drawPlaced()
        return runtime.frames.reportLaidOut() || drew
    }

    /// The window numbered `number` closed: one the tree closed tells nothing; one the user closed is heard by it
    /// and its scene.
    /// Design: docs/design/host/runtime.md#a-window-the-user-closes
    func windowClosed(number: Int64) {
        guard let controller = windows.first(where: { $0.window.number == number }), !controller.window.isClosed
        else { return }
        controller.window.closed()
        if let element = controller.element { runtime.userClosed(element) }
    }

    /// Starts the runtime in the host layer's order, told what the host stands on and, `restoringKept`, what it
    /// kept: the scenes kept for this start come back, else one new scene; `turns` posts the turns after it.
    /// Design: docs/design/host/runtime.md#starting
    func start(restoringKept: Bool = false, turns: () -> Void = {}) {
        runtime.start(
            realizing: WinUIRegistrations.registry.realization, unrealized: WinUIRealization.unmade,
            register: WinUIRealization.register,
            complainingTo: WinUIRuntime.log,
            environment: { WinUIEnvironment.report(to: runtime.core) },
            kept: { if restoringKept { WinUIKeptValues.readKept(into: runtime.core) } },
            windows: { scenes.restore(WinUIKeptValues.readScenes(), in: runtime) },
            turns: turns)
    }

    /// Shows every window element in a WinUI window of its own, in the tree's order - a window the tree no longer
    /// holds closes, what was asked over it answered as dismissed - and tells each, once, in its turn, that it was
    /// made.
    /// Design: docs/design/platforms/winui/runtime.md#the-window
    private func showWindows() {
        var gone: [WinUIWindow] = []
        let first = roster.update(root: runtime.tree.root, make: { WinUIWindowController($0) }) { controller in
            controller.window.close()
            gone.append(controller.window)
        }
        if first, let window {
            // The screen is the first window's, known once there is one and read again as another is first; what
            // reads it renders in the turn after this one.
            WinUIEnvironment.reportDisplay(to: runtime.core, window: window)
            runtime.pump.turn()
        }
        for (element, controller) in roster.windows {
            controller.present(element, in: runtime)
        }
        for window in gone { actToolkit.windowWent(window) }
        acts.windowsOpen(roster.windows.map(\.element))
    }

    /// Composes every window's chrome again from what it shows now.
    func refreshWindowChrome() {
        for controller in windows { controller.refreshChrome(in: runtime) }
    }

    /// The controller of the window `element` stands in; nil for none.
    func controller(of element: MountedElement) -> WinUIWindowController? {
        roster.controller(of: element)
    }

    /// The page's corner in the window `element` stands in, in DIPs: where content stands clear of its chrome.
    func safeAreaOrigin(of element: MountedElement) -> Point {
        (controller(of: element) ?? windows.first)?.safeAreaOrigin ?? Point(x: 0, y: 0)
    }
}

extension WinUIRuntime: RuntimeToolkit {
    var localClock: HostLocalClock {
        HostLocalClock { second in
            var offset: Int32 = 0
            return stateui_winui_utc_offset_at(second, &offset) ? Int(offset) : nil
        }
    }

    /// WinUI lays the window out after the frame's rendering call.
    /// Design: docs/design/host/runtime.md#two-rectangles
    var laysOutAfterFrame: Bool { true }

    /// The zone and the languages Windows tells no change of, read again as the application comes back to the front.
    /// Design: docs/design/host/runtime.md#facts-read-again-at-the-front
    func readEnvironmentAgain() {
        environmentChanged()
    }

    func presentRendered(touchedChrome: Bool) {
        if touchedChrome {
            showWindows()
            refreshWindowChrome()
        }
        for popover in runtime.tree.takeWaitingPopovers() { popover.winUI.configurePopover() }
        if let text = scenes.changed(root: runtime.tree.root) { WinUIKeptValues.writeScenes(text) }
    }

    func presentFrame(movedChrome: Bool) {
        guard movedChrome else { return }
        showWindows()
        refreshWindowChrome()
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
        guard let field = (element.native as? WinUIElement)?.view as? WinUISearchFieldView else { return }
        if !field.text.isEmpty {
            field.setText("")
            field.onTextChanged?("")
        }
        _ = stateui_winui_focus(field.handle, false)
    }

    func turn(_ toggle: MountedElement) {
        ((toggle.native as? WinUIElement)?.view as? WinUIToggleView)?.turnAsTheUser()
    }
}

extension WinUIRuntime {
    /// Runs `work` once the layout pass under way is over: what a pass decides - a sidebar view's first room - is
    /// said once WinUI has finished laying out.
    /// Design: docs/design/host/runtime.md#after-a-layout-pass
    static func afterLayout(_ work: @escaping @MainActor () -> Void) {
        shared?.runtime.afterLayout.run(work)
    }
}
