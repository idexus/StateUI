// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// The GTK runtime: the mounted tree over GTK widgets, the window around it, and the turn.
/// Design: docs/design/platforms/gtk/runtime.md#the-gtk-runtime
@MainActor
final class GTKRuntime {
    /// The one runtime of the process, made when the application is activated.
    static var shared: GTKRuntime?

    /// What the host says for whoever reads its log: standard error, or wherever a test listens.
    static var log = HostLog(host: "GTK", output: GTKLog.write)

    let frameClock: GTKFrameClock

    /// Whether the user asked for less motion: every animation arrives at once.
    private let reducesMotion: () -> Bool

    /// The application the windows belong to.
    let application: UnsafeMutablePointer<GtkApplication>

    /// The parts every host holds alike - the core's link, the motions, the display cycle, the mounted tree and
    /// the turn - each element's GTK half a `GTKElement`.
    private(set) lazy var runtime = HostRuntime(
        clock: frameClock, reducesMotion: reducesMotion,
        makeNative: { [unowned self] element in GTKElement(element, host: self) }, log: { GTKRuntime.log.error($0) },
        views: { GTKView.liveCount })

    /// GTK's part of the acts: the clock, the dialogs, the screen reader, the focus, the kept values.
    private(set) lazy var actToolkit = GTKActToolkit(runtime: self)

    /// GTK's part of the files the user opens and saves, and of what the desktop launches.
    private(set) lazy var fileToolkit = GTKFileToolkit(runtime: self)

    /// What performs the acts the application calls, and answers them, by the host layer's rules.
    private(set) lazy var acts = HostActPerformer(
        toolkit: actToolkit, files: fileToolkit, network: GTKNetworkToolkit(), answers: runtime.core,
        tree: { [unowned self] in runtime.tree })

    /// The application's ID, which the desktop knows it by - the program's name for one standing without it.
    var applicationID: String {
        (g_application_get_application_id(application.of(GApplication.self)) ?? g_get_prgname()).map { String(cString: $0) } ?? ""
    }

    /// What the application is: what its head carries, else its name and ID as GTK has them.
    var applicationInfo: HostApplicationInfo {
        GTKHost.carried ?? HostApplicationInfo(
            name: g_get_application_name().map { String(cString: $0) } ?? "", packageName: applicationID, version: "", build: "")
    }

    /// The windows the tree holds, each with its controller, in the tree's order.
    private let roster = WindowRoster<GTKWindowController>()

    /// A controller for each window element the tree holds, in the tree's order.
    var windows: [GTKWindowController] {
        roster.controllers
    }

    /// The first window of the first scene; nil before there is one.
    var window: GTKWindow? {
        windows.first?.window
    }

    /// The window the user is in: the one activated last, else the first.
    var userWindow: GTKWindow? {
        let front = runtime.sessionPhases.activatedLast(among: roster.windows.map(\.element))
        return front.flatMap { roster.controller(of: $0)?.window } ?? window
    }

    /// The window a window's act asks in: the one `element` stands in, or, where nil, the one the user is in; nil
    /// where `element` stands in no window shown.
    func window(asked element: MountedElement?) -> GTKWindow? {
        guard let element else { return userWindow }
        return roster.controller(of: element)?.window
    }

    /// The window element whose window is `window`.
    func element(of window: GTKWindow) -> MountedElement? {
        roster.windows.first { $0.controller.window === window }?.element
    }

    /// What is kept of the scenes for the next start: the desktop restores no windows.
    let scenes = SceneKeeper()

    /// Whether the screen the window stands on has been told.
    private var reportedDisplay = false

    /// A runtime whose windows belong to `application`, on GLib's monotonic clock or on `clock`, with the motion
    /// `reducesMotion` allows.
    init(
        application: UnsafeMutablePointer<GtkApplication>,
        clock: (() -> Double)? = nil,
        reducesMotion: @escaping () -> Bool = { MainActor.assumeIsolated { GTKEnvironment.reducesMotion } }
    ) {
        self.application = application
        let frameClock = clock.map { GTKFrameClock(now: $0, ticksWithGTK: false) } ?? GTKFrameClock()
        self.frameClock = frameClock
        self.reducesMotion = reducesMotion
        runtime.toolkit = self
        // A pass is over at the priority after GTK's layout and paint.
        runtime.afterLayout.askForPassEnd = {
            g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, { _ in
                MainActor.assumeIsolated {
                    guard let runtime = GTKRuntime.shared?.runtime, runtime.afterLayout.passEnded() else { return }
                    runtime.pump.turn()
                }
                return 0
            }, nil, nil)
        }
    }

    /// The desktop asked the application to open `addresses` - links of a scheme its head's entry takes: each reaches
    /// a window by the host layer's rule.
    /// Design: docs/design/platforms/gtk/runtime.md#a-link-opened
    func openLinks(_ addresses: [String]) {
        for address in addresses { runtime.openLink(address) }
    }

    /// The application was activated on GLib's thread: the first time, the host claims it as the UI thread and
    /// starts; after that, a second launch brings the window forward.
    /// Design: docs/design/platforms/gtk/runtime.md#starting
    nonisolated static func activated(_ application: UnsafeMutablePointer<GtkApplication>) {
        let core = CoreLink()
        core.claimUIThread()
        nonisolated(unsafe) let application = application

        MainActor.assumeIsolated {
            if let window = shared?.window {
                window.present()
            } else {
                start(application: application)
            }
        }
    }

    /// Starts the host: the application rendered whole, then the doorbell for everything after.
    @discardableResult
    static func start(application: UnsafeMutablePointer<GtkApplication>) -> GTKRuntime {
        shared?.runtime.endPresentation()

        let host = GTKRuntime(application: application)
        shared = host
        host.start(turns: GTKDoorbell.install)
        GTKMainQueue.watch()
        return host
    }

    /// Starts the runtime in the host layer's order, told what the host stands on and what it kept: the scenes kept
    /// for this start come back, else one new scene; `turns` posts the turns after it.
    /// Design: docs/design/host/runtime.md#starting
    func start(turns: () -> Void = {}) {
        runtime.start(
            realizing: GTKRegistrations.registry.realization, unrealized: GTKRealization.unmade,
            register: GTKRealization.register,
            complainingTo: GTKRuntime.log,
            environment: {
                GTKEnvironment.report(to: runtime.core, application: applicationInfo)
                GTKEnvironment.watch { [weak self] in self?.environmentChanged() }
            },
            kept: { GTKKeptValues.readKept(into: runtime.core, applicationID: applicationID) },
            windows: { scenes.restore(GTKKeptValues.readScenes(applicationID: applicationID), in: runtime) },
            turns: turns)
    }

    /// The desktop's style, the power or the network changed: the core hears what stands now, the tree follows the
    /// language's direction, and a turn renders what it changed.
    func environmentChanged() {
        runtime.environmentChanged { GTKEnvironment.reportChanging(to: runtime.core) }
    }

    /// Shows every window element in a GTK window of its own, in the tree's order - a window the tree no longer
    /// holds closes - each page hearing that it shows, each window told once, in its turn, that it was made.
    /// Design: docs/design/platforms/gtk/runtime.md#the-window
    private func showWindows() {
        // The display's facts are the first window's: read again as another is first.
        if roster.update(
            root: runtime.tree.root, make: { [application] in GTKWindowController($0, application: application) },
            close: { $0.window.close() }) {
            reportedDisplay = false
        }
        acts.windowsOpen(roster.windows.map(\.element))
        for (element, controller) in roster.windows {
            controller.present(element, in: runtime)
        }
        followFrames()
        reportDisplayOnceRealized()
        refreshChrome()
    }

    /// Ticks the display cycle with a window GTK draws - one hidden by its scene or minimized stops its frames - by
    /// the host layer's rule (`SessionPhases.framesWindow`).
    /// Design: docs/design/host/runtime.md#one-frame
    private func followFrames() {
        let element = runtime.sessionPhases.framesWindow(among: roster.windows.map(\.element))
        let widget = element.flatMap { roster.controller(of: $0)?.window.widget }
        if frameClock.widget != widget { frameClock.widget = widget }
    }

    /// The display's facts, told once the first window is realized - which GTK does after the render making it.
    private func reportDisplayOnceRealized() {
        guard !reportedDisplay, let window, gtk_widget_get_realized(window.widget) != 0 else { return }
        reportedDisplay = true
        GTKEnvironment.reportDisplay(to: runtime.core, window: window.widget)
    }

    /// Writes every window's chrome again from what it shows now.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    func refreshChrome() {
        for controller in windows { controller.refreshChrome() }
    }

    /// Goes the way back the window the user is in offers, as the user does; whether there was one.
    func goBack() -> Bool {
        let front = runtime.sessionPhases.activatedLast(among: roster.windows.map(\.element))
        let controller = front.flatMap { roster.controller(of: $0) } ?? windows.first
        return controller?.goBack(in: runtime) ?? false
    }

    /// The focus moved in the window numbered `number`: its observing layouts hear where the focus stands, a view
    /// holding it where it or a view in it has it.
    /// Design: docs/design/host/runtime.md#the-focus
    func focusMoved(number: Int64) {
        guard let controller = windows.first(where: { $0.window.number == number }) else { return }
        let focus = gtk_widget_get_root(controller.window.widget).flatMap { gtk_root_get_focus($0) }
        controller.element?.reportLayoutFocus { held in
            guard let widget = (held.native as? GTKElement)?.view?.widget else { return nil }
            guard let focus else { return false }
            return focus == widget || gtk_widget_is_ancestor(focus, widget) != 0
        }
    }

    /// The window numbered `number` turned active or not, minimized or not: the host layer settles what that means
    /// for the application, its scenes and its windows.
    /// Design: docs/design/platforms/gtk/runtime.md#a-windows-life
    func windowStateChanged(number: Int64) {
        guard let controller = windows.first(where: { $0.window.number == number }), !controller.window.isClosed,
              let element = controller.element
        else { return }
        guard controller.window.statesChanged() else { return }
        runtime.windowStateChanged(
            element, inBackground: controller.window.isMinimized, activated: controller.window.isActive)
        followFrames()
    }

    /// The window numbered `number` is asked to close: whether GTK closes it now. One the tree is closing does,
    /// telling nothing; one nothing in which is asked does, heard as its user's; one a page of which is asked
    /// first stays, and the tree closes it once its pages agree.
    /// Design: docs/design/platforms/gtk/runtime.md#a-windows-life
    func windowCloseRequested(number: Int64) -> Bool {
        guard let controller = windows.first(where: { $0.window.number == number }), !controller.window.isClosed
        else { return true }
        if let element = controller.element, !runtime.userAsksToClose(element) { return false }
        windowClosed(number: number)
        return true
    }

    /// The window numbered `number` went: one the tree closed tells nothing; one the user closed is heard by it and
    /// its scene.
    /// Design: docs/design/host/runtime.md#a-window-the-user-closes
    func windowClosed(number: Int64) {
        guard let controller = windows.first(where: { $0.window.number == number }), !controller.window.isClosed
        else { return }
        controller.window.closed()
        if let element = controller.element { runtime.userClosed(element) }
    }
}

extension GTKRuntime: RuntimeToolkit {
    var localClock: HostLocalClock { GTKEnvironment.clock }

    /// GTK allocates the window in the frame clock's layout phase, after its update.
    /// Design: docs/design/host/runtime.md#two-rectangles
    var laysOutAfterFrame: Bool { true }

    /// The zone the desktop tells no change of, read again as the application comes back to the front.
    /// Design: docs/design/host/runtime.md#facts-read-again-at-the-front
    func readEnvironmentAgain() {
        environmentChanged()
    }

    func presentRendered(touchedChrome: Bool) {
        if touchedChrome { showWindows() } else { reportDisplayOnceRealized() }
        for popover in runtime.tree.takeWaitingPopovers() { popover.gtk.configurePopover() }
        if let text = scenes.changed(root: runtime.tree.root) {
            GTKKeptValues.writeScenes(text, applicationID: applicationID)
        }
    }

    /// A frame that moves what the chrome shows - a bar's color, the window's frame - shows the window again.
    func presentFrame(movedChrome: Bool) {
        if movedChrome { showWindows() }
    }

    func fitSheets() {
        roster.controllers.forEach { $0.fitSheets() }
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
        guard let field = (element.native as? GTKElement)?.view as? GTKSearchFieldView else { return }
        field.closeBarSearch()
    }

    func turn(_ toggle: MountedElement) {
        ((toggle.native as? GTKElement)?.view as? GTKToggleView)?.turnAsTheUser()
    }
}

extension GTKRuntime {
    /// Runs `work` once GTK has laid the frame out, then a turn.
    /// Design: docs/design/host/runtime.md#after-a-layout-pass
    static func afterLayout(_ work: @escaping @MainActor () -> Void) {
        shared?.runtime.afterLayout.run(work)
    }
}
