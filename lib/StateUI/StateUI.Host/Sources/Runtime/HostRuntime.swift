// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The runtime's parts every host holds alike, wired once: the core's link, the patch's intake, the animator and
/// the motions, the display cycle on the host's frame clock, the mounted tree and the pump - and the roads a
/// user's change takes into them. A host adds its toolkit: its clock, its elements' native halves, and what it
/// presents at a turn's and a frame's end.
/// Design: docs/design/host/runtime.md#the-runtimes-parts
@_spi(Host) @MainActor public final class HostRuntime {
    /// The line to the core.
    public let core = CoreLink()

    /// Where the core's patches come in, in order.
    public let intake = PatchIntake()

    /// What runs every animation the host carries.
    public let animator = Animator()

    /// Each state's one motion channel, shared by every control bound to it.
    public let stateChannels: StateChannels

    /// The animations the tree describes: each a property's animation.
    public let describedMotions: DescribedMotions

    /// A layout's children traveling to their new places.
    public let travelingLayouts: TravelingLayouts

    /// Sidebar views' sidebars sliding in and out, where a host slides them itself.
    public let sidebarSlides: SidebarSlides

    /// The hands holding numbers of states: one hand a number, across every view and window.
    public let holds: HandHolds

    /// The wheels open over layouts, which its frames let go.
    public let framedHands = FramedHands()

    /// One display frame's order: the user's reports, the animations and the core's cycle, a render, one walk
    /// presenting the batch, and a render of whatever presenting asked for.
    public let displayCycle: DisplayCycle

    /// The mounted tree: one element per described node, each with its native half.
    public let tree: MountedTree

    /// The turn: jobs, a pending cycle, a render, the handlers, then the acts.
    public let pump: Pump

    /// What the display's frames serve besides the core's cycle: moving scrollers, and frames the tree reads.
    public private(set) lazy var frames = FrameFollowers(runtime: self)

    /// The host's frame clock, whose frames run the display cycle.
    public let clock: any FrameClock

    /// Whether the user asked for less motion: every animation arrives at once.
    public let reducesMotion: () -> Bool

    /// Where the application, its scenes and its windows stand, as the toolkit told it.
    public let sessionPhases = SessionPhases()

    /// What the runtime shows and performs through: the toolkit's windows and its acts.
    public weak var toolkit: (any RuntimeToolkit)? {
        didSet { if let toolkit { core.setLocalClock(toolkit.localClock) } }
    }

    /// Work that waits for the layout pass under way to end.
    public let afterLayout = AfterLayout()

    /// Whether a settling of what the toolkit told waits for its turn.
    private var settling = false

    /// The links the application was asked to open that wait for a window hearing them, and whether a turn is
    /// asked to give them.
    private var links = LinkInbox()
    private var givingLinks = false

    /// The tabs shown instead of ones their selections named that went, each by its tabbed view, and whether a turn
    /// is asked to tell them.
    private var shownInstead: [(tabbed: MountedElement, index: Int)] = []
    private var tellingShownInstead = false

    /// A runtime on `clock`, its elements' native halves made by `makeNative`, a drift the intake refused told to
    /// `log`, and the host's own views alive counted by `views` for the tally.
    public init(
        clock: any FrameClock, reducesMotion: @escaping () -> Bool,
        makeNative: @escaping (MountedElement) -> any NativeElement, log: @escaping (String) -> Void,
        views: (() -> Int)? = nil
    ) {
        self.clock = clock
        self.reducesMotion = reducesMotion
        core.clockStarted()
        stateChannels = StateChannels(animator: animator)
        stateChannels.restingLaw = { [core] in core.restingLaw(of: $0, lane: $1) }
        stateChannels.engineAnimates = { [core] in core.engineAnimates($0) }
        weak var cycle: DisplayCycle?
        let instant = { cycle?.presentationTime() ?? clock.now() }
        holds = HandHolds(channels: stateChannels, now: instant, reducesMotion: reducesMotion)
        describedMotions = DescribedMotions(animator: animator)
        travelingLayouts = TravelingLayouts(animator: animator, now: instant, reducesMotion: reducesMotion)
        sidebarSlides = SidebarSlides(animator: animator, now: instant, reducesMotion: reducesMotion)
        displayCycle = DisplayCycle(
            core: core, clock: clock, animator: animator, stateChannels: stateChannels,
            describedMotions: describedMotions, travelingLayouts: travelingLayouts, sidebarSlides: sidebarSlides,
            framedHands: framedHands, reducesMotion: reducesMotion)
        var diagnostics = Diagnostics.environment
        cycle = displayCycle
        diagnostics.views = views
        HostProbe.start(where: diagnostics)
        tree = MountedTree(
            core: core, intake: intake, stateChannels: stateChannels, describedMotions: describedMotions,
            travelingLayouts: travelingLayouts, now: displayCycle.presentationTime, reducesMotion: reducesMotion,
            diagnostics: diagnostics, makeNative: makeNative)
        pump = Pump(core: core, intake: intake, tree: tree, displayCycle: displayCycle, now: clock.now, log: log)

        pump.presenter = self
        displayCycle.presenter = self
        tree.tellPhase = { [weak pump] handler in pump?.handlers.enqueuePhase(handler) }
        tree.raise = { [weak pump] handler, payload in pump?.dispatch(handler, payload: payload) }
        tree.left = { [weak self] mount in
            self?.frames.forget(mount)
            self?.sidebarSlides.forget(mount)
            self?.holds.left(mount)
        }
        tree.interactionChanged = { [weak self] element, before in
            self?.holds.programChanged(on: element, from: before)
        }
        clock.onFrame = { [weak self] now in self?.displayFrame(now: now) }
        // A way begun moves nothing yet, and puts what it carries elsewhere for whoever reads a frame.
        // Design: docs/design/host/runtime.md#two-rectangles
        travelingLayouts.onStart = { [weak self] in
            self?.frames.laidOut()
            self?.displayCycle.hold()
        }
        sidebarSlides.onStart = { [weak self] in self?.displayCycle.hold() }
        framedHands.onOpen = { [weak self] in self?.displayCycle.hold() }
        displayCycle.runtime = self
        tree.changes.framesAreRead = { [weak self] in self?.frames.followsViews == true }
        tree.onAnimation = { [weak self] in self?.displayCycle.hold() }
        tree.spaceTurned = { [weak self] in self?.frames.laidOut() }
    }

    /// One frame of the display. Where a view's frame is read and the toolkit has no pass of its own after it, what the
    /// frame moved is laid out in it, what reads it says where it stands, and what that changes is laid out before it is
    /// drawn; a move come since the last frame is laid out first, so no reading of it meets the next.
    /// Design: docs/design/host/runtime.md#where-a-view-stands
    public func displayFrame(now: Double) {
        displayCycle.atDisplayTime(now) {
            _ = laysOutForReaders()
            displayCycle.frame(now: now)
            if laysOutForReaders(), frames.reportLaidOut() { toolkit?.layOutWindows() }
        }
    }

    /// Lays the windows out where anything reads a frame and no pass of the toolkit's does; whether it did.
    private func laysOutForReaders() -> Bool {
        guard let toolkit, !toolkit.laysOutAfterFrame, frames.followsViews else { return false }
        toolkit.layOutWindows()
        return true
    }

    /// Starts the runtime in the one order every host keeps: what it realizes, the environment it reports, the
    /// reader of the platform's store (`CoreLink.readsKept`) - before any state reads a kept key - the language's
    /// direction, the windows, then the turns. Each step but the first and the direction is the host's.
    /// Design: docs/design/host/runtime.md#starting
    public func start(
        realizing realization: HostRealization, unrealized: [any ElementContract.Type],
        register: @autoclosure @escaping () -> HostRegister? = nil, complainingTo log: HostLog,
        environment: () -> Void, kept: () -> Void = {}, windows: () -> Void = {}, turns: () -> Void = {}
    ) {
        log.hearComplaints()
        core.setRealization(realization, unrealized: unrealized, register: register())
        environment()
        kept()
        tree.followTheLanguagesDirection()
        windows()
        turns()
    }

    /// Reports a native event and runs its handler, then a turn; one raised while a patch applies, or inside a
    /// user's transaction, waits for it.
    public func dispatch(_ handler: Int32, payload: [MemberValue] = [], ended: (@MainActor () -> Void)? = nil) {
        pump.dispatch(handler, payload: payload, ended: ended)
    }

    /// Runs `body` as one of the user's transactions: the handlers it raises run in order once it ends, and one
    /// turn then renders everything it changed.
    public func performUserTransaction(_ body: () -> Void) {
        pump.performUserTransaction(body)
    }

    /// Reports a value set through a bound state - the user's, unless `origin` says the platform measured it - and
    /// draws what it moves; whether the state took it.
    @discardableResult
    public func report(
        _ value: CarriedForm, through attachment: HostStateAttachment, origin: WriteOrigin = .user
    ) -> Bool {
        guard core.report(value, through: attachment, origin: origin) else { return false }
        displayCycle.drain(now: clock.now(), reported: [attachment.state: value])
        return true
    }

    /// Takes a channel the host carries at the position the user set; whether it took it.
    @discardableResult
    public func take(_ value: [Double], through attachment: HostStateAttachment) -> Bool {
        // The channel takes whatever it is handed: whether the state hears it is the core's to say, and first.
        guard core.hears(attachment.state), stateChannels.take(value, through: attachment) else { return false }
        displayCycle.drain(now: clock.now())
        return true
    }

    /// What the application stands on changed - the theme, the locale, the power, the network: `report` tells the
    /// core what stands now, the tree follows the language's direction, and a turn renders what it all changed. A
    /// report that repeats what stands takes no turn; answers whether it changed anything.
    /// Design: docs/design/host/runtime.md#the-environment
    @discardableResult
    public func environmentChanged(_ report: () -> Void) -> Bool {
        let changes = core.environmentChanges
        report()
        guard core.environmentChanges != changes else { return false }
        tree.followTheLanguagesDirection()
        pump.turn()
        return true
    }

    /// The user's text size changed: once the toolkit's views have taken it - each told in the same pass as the host,
    /// in an order the toolkit chooses - every measurement goes (`MountedTree.textSizeChanged`).
    /// Design: docs/design/host/layout.md#the-users-text-size
    public func textSizeChanged() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            tree.textSizeChanged()
            if tree.holdsSheets { toolkit?.fitSheets() }
        }
    }

    /// The toolkit told what `window` does now. It settles a turn later, with whatever else the toolkit tells in
    /// this one: a window deactivated as another is activated is one move.
    /// Design: docs/design/host/runtime.md#the-applications-phase
    public func windowStateChanged(_ window: MountedElement, inBackground: Bool, activated: Bool) {
        sessionPhases.report(window, inBackground: inBackground, activated: activated)
        settleLater()
    }

    /// The toolkit hid the whole application, or showed it again; it settles a turn later.
    public func applicationHidden(_ hidden: Bool) {
        sessionPhases.isHidden = hidden
        settleLater()
    }

    /// Settles what the toolkit told: the core hears the application's phase, then each scene and window what it
    /// means for them, each rendered before the next, and the windows stand again where their standing moved.
    public func settlePhases() {
        settling = false
        let before = sessionPhases.phase
        let changes = sessionPhases.settle(windows: tree.root?.windows ?? [])
        if let phase = changes.phase { core.setApplicationPhase(phase) }
        // Back at the front from behind or out of sight: what changed meanwhile is read before the user looks.
        // Design: docs/design/host/runtime.md#facts-read-again-at-the-front
        if changes.phase == .active, let before, before != .active { toolkit?.readEnvironmentAgain() }
        tell(changes.heard)
        if changes.standing { toolkit?.presentRendered(touchedChrome: true) }
    }

    /// Hands the core a window the platform made - its first, a new one of no kind, or one it kept, of `kind`, for
    /// the value written `value`, with its scene's kept `values` - and lets the turns held for the first run. Answers
    /// the number of the scene it opened in; nil where no scene declares it, for the host to close it.
    @discardableResult
    public func connectWindow(
        kind: String? = nil, value: String? = nil, restoring values: [String: MemberValue] = [:]
    ) -> String? {
        pump.waitsForFirstWindow = false
        return core.connectWindow(kind: kind, value: value, restoring: values)
    }

    /// The application was asked to open `address` - a link the user chose elsewhere - the platform naming the
    /// `window` it gave it to where it names one: the window the host layer's rule chooses hears it, at once, or as
    /// soon as a window that hears links stands.
    /// Design: docs/design/host/runtime.md#a-link-opened
    public func openLink(_ address: String, in window: MountedElement? = nil) {
        links.opened(address, in: window)
        giveLinks()
    }

    /// The same where the application goes on with no window, as a Mac's does and a browser's page: one opens for the
    /// `addresses` where none stands once the application started.
    /// Design: docs/design/host/runtime.md#a-link-opened
    public func openLinksInAWindow(_ addresses: [String]) {
        for address in addresses { openLink(address) }
        guard !addresses.isEmpty, let root = tree.root, root.windows.isEmpty else { return }
        connectWindow()
        pump.turn()
    }

    /// Gives the waiting links to the views of the windows the rule chooses, each rendered before the next.
    private func giveLinks() {
        givingLinks = false
        let given = links.deliver(to: tree.root?.windows ?? [], activatedLast: sessionPhases.activatedLast(among:))
        guard !given.isEmpty else { return }
        for each in given {
            if let handler = each.view.handler(.linkOpened) {
                pump.handlers.enqueuePhase(handler, payload: [.string(each.address)])
            }
        }
        pump.turn()
    }

    /// What the runtime presents ends, its application going on in another or ending with it: every change and movement it
    /// carried is answered, its tree leaves, and it asks for no more frames.
    /// Design: docs/design/host/runtime.md#a-presentation-that-ends
    public func endPresentation() {
        displayCycle.performWhatWaits()
        tree.changes.endPresentation()
        stateChannels.endPresentation(for: core)
        tree.root?.leave()
        displayCycle.end()
    }

    /// The application is ending: every window hears it is going.
    public func ending() {
        tell(SessionPhases.ending(windows: tree.root?.windows ?? []))
    }

    /// The user selected tab `selected` of `tabbed`, which showed `previous`: the pages hear it, then the state the
    /// selection carries - in a turn taken here where nothing the selection carries takes one - and the window's
    /// chrome shows again for the page the user sees, whether or not anything renders.
    /// Design: docs/design/host/pages.md#a-pages-phases
    public func tabSelected(_ tabbed: MountedElement, from previous: Int, to selected: Int) {
        let tabs = tabbed.arrangedChildren
        guard tabs.indices.contains(selected) else { return }

        if tabbed.isPagePresented {
            if tabs.indices.contains(previous) { tabs[previous].setPagePresented(false, reason: .appearance) }
            tabs[selected].setPagePresented(true, reason: .appearance)
        }
        tabbed.reportUserChange(.selectedTab, .selectedTabChanged, .number(Double(selected)), in: self)
        showChromeAgain()
    }

    /// The pages the user sees are others: the turn is taken here where nothing they carry takes one, and the chrome
    /// shows again once, whether or not anything renders.
    private func showChromeAgain() {
        tree.chromeTouched = true
        pump.turnIfWanted()
        if tree.takeChromeTouched() { toolkit?.presentRendered(touchedChrome: true) }
    }

    /// `tabbed` shows tab `index` instead of the one its selection named, which went (`TabSelection.ask`): its tree is
    /// told once the turn that showed it ends - a report raised while a patch is applied is the program's and goes
    /// unheard.
    /// Design: docs/design/host/pages.md#tabs
    public func tabShownInstead(_ tabbed: MountedElement, _ index: Int) {
        shownInstead.append((tabbed, index))
        guard !tellingShownInstead else { return }
        tellingShownInstead = true
        Task { @MainActor [weak self] in self?.tellShownInstead() }
    }

    private func tellShownInstead() {
        tellingShownInstead = false
        let told = shownInstead
        shownInstead = []
        for (tabbed, index) in told {
            // Another tab shown since is told by whoever showed it.
            guard tabbed.arrangedChildren.indices.contains(index), tabbed.selectedTab === tabbed.arrangedChildren[index] else {
                continue
            }
            tabbed.send(TabViewContract.tabShownInstead.token, [.number(Double(index))], in: self)
        }
        pump.turnIfWanted()
    }

    /// The sidebar of `split` showed or hid on screen: its page hears it, then the state its binding carries, and the
    /// chrome shows again - a hidden sidebar's actions stand on its detail's bar.
    /// Design: docs/design/host/pages.md#a-pages-actions
    public func sidebarShown(_ split: MountedElement, _ shown: Bool) {
        if split.isPagePresented { split.arrangedChildren.first?.setPagePresented(shown, reason: .appearance) }
        split.reportUserChange(.showsSidebar, .showsSidebarChanged, .bool(shown), in: self)
        showChromeAgain()
    }

    /// The user took `stack`'s top pages away through the toolkit - its back button, a swipe, the keys - leaving
    /// `staying` pages: its path is told how long it is now, the root aside.
    /// Design: docs/design/host/pages.md#the-way-back
    public func stackPopped(_ stack: MountedElement, staying: Int) {
        guard staying >= 1, let handler = stack.handler(.popped) else { return }
        dispatch(handler, payload: [.number(Double(staying - 1))])
    }

    /// Goes `way` back in `window`: a stack's top page goes, the path told it is one shorter, or sheets go, the
    /// state of each told it closed - the user's dismissal, written onto it.
    /// Design: docs/design/host/pages.md#the-way-back
    public func goBack(_ way: BackNavigation, in window: MountedElement) {
        switch way {
        case .pop(let stack):
            guard stack.children.count > 1 else { return }
            stackPopped(stack, staying: stack.children.count - 1)
        case .dismissSheets(let pages):
            // One render for them all: none between may ask again for a sheet already gone.
            performUserTransaction {
                for sheet in pages.compactMap({ $0.enclosing(type: .sheet) }) {
                    sheet.reportUserChange(.isPresented, .isPresentedChanged, .bool(false), in: self)
                }
            }
        }
    }

    /// The user asks to close `window` - its close button, the system's Back - before the toolkit closes it: true
    /// where nothing in it is asked, and the toolkit closes it as it would; false where a page of it is asked
    /// first - the host keeps the window open, the request goes to the core, and the tree closes the window once
    /// its pages agree.
    /// Design: docs/design/host/runtime.md#a-window-asked-before-it-closes
    public func userAsksToClose(_ window: MountedElement) -> Bool {
        guard Self.isAskedToClose(window), let request = window.handler(.closeRequested) else { return true }
        pump.handlers.enqueuePhase(request)
        pump.turn()
        return false
    }

    /// Whether a page or an arrangement of `window` answers for its close: what a host that registers its
    /// toolkit's question only while one does reads after a render.
    public static func isAskedToClose(_ window: MountedElement) -> Bool {
        !closeHandlers(in: window).isEmpty
    }

    private static func closeHandlers(in window: MountedElement) -> [Int32] {
        var ids: [Int32] = []
        func visit(_ node: MountedElement) {
            guard node.lifecycle == .active, node.standsShown, node.type != .sheet else { return }
            for child in node.children where node.shows(child) { visit(child) }
            if let handler = node.handler(.windowCloseRequested) { ids.append(handler) }
        }
        for sheet in (window.tree?.presentedSheets(in: window) ?? []).reversed() { visit(sheet) }
        visit(window)
        return ids
    }

    /// The user closed `window`: what that tells (`toldOnClosing`) runs in order, each rendered before the next.
    public func userClosed(_ window: MountedElement) {
        for each in Self.toldOnClosing(window) { pump.handlers.enqueuePhase(each.handler, payload: each.payload) }
        pump.turn()
    }

    /// What the user closing `window` tells, in order: the window that it is going, then its scene that one of its
    /// windows closed, by the window's key.
    /// Design: docs/design/host/runtime.md#a-window-the-user-closes
    public static func toldOnClosing(_ window: MountedElement) -> [(handler: Int32, payload: [MemberValue])] {
        let told: [(handler: Int32?, payload: [MemberValue])] = [
            (window.handler(.destroying), []),
            (window.enclosing(type: .scene)?.handler(.windowClosed), [window.id.memberValue]),
        ]
        return told.compactMap { each in each.handler.map { (handler: $0, payload: each.payload) } }
    }

    private func tell(_ heard: [SessionPhases.Heard]) {
        for each in heard {
            if let handler = each.element.handler(each.event) { pump.handlers.enqueuePhase(handler) }
        }
        pump.turn()
    }

    private func settleLater() {
        guard !settling else { return }
        settling = true
        Task { @MainActor [weak self] in self?.settlePhases() }
    }
}

extension HostRuntime: TurnPresenter {
    func presentRendered(touchedChrome: Bool) {
        core.readVisibleCloseHandlers { [weak tree] scene, key in
            guard let window = tree?.root?.windows.first(where: {
                $0.id == .named(key) && $0.enclosing(type: .scene)?.id == .named(scene)
            }) else { return nil }
            return Self.closeHandlers(in: window)
        }
        toolkit?.presentRendered(touchedChrome: touchedChrome)
        if tree.takeSheetMeasured() { toolkit?.fitSheets() }
        if !tree.frameCollectors.isEmpty { frames.laidOut() }
        // A window that hears links may stand now: what waits for one is given a turn later.
        guard links.isWaiting, !givingLinks else { return }
        givingLinks = true
        Task { @MainActor [weak self] in self?.giveLinks() }
    }

    /// Has the toolkit perform `call`; one that let go of the runtime already performs nothing, and whoever awaits it hears so.
    func perform(_ call: HostActCall) {
        guard let toolkit else {
            if let waiter = call.completion { _ = core.fail(waiter, reason: "nothing presents the application now") }
            return
        }
        toolkit.perform(call)
    }
}

/// A runtime with no presenter - its host gone, a test's host replaced - presents and renders nothing on its frames.
extension HostRuntime: FramePresenter {
    var wantsFrames: Bool { toolkit != nil && frames.wantsFrames }

    func commitUserReports(now: Double) {
        guard toolkit != nil else { return }
        frames.commit(now: now)
    }

    func present(states: [Int32: CarriedForm], properties: [UInt64: Set<PropertyKey>]) {
        guard let toolkit else { return }
        toolkit.presentFrame(movedChrome: tree.present(states: states, properties: properties).windowChrome)
        if tree.takeSheetMeasured() { toolkit.fitSheets() }
    }

    func renderIfNeeded() {
        guard toolkit != nil, core.needsRender else { return }
        pump.turn()
    }

    func mount(ofLayout slot: UInt64) -> UInt64? { tree.mount(ofLayout: slot) }

    func stepLayoutBodies() -> [UInt64] { tree.stepLayoutBodies() }
    func takeLocalMoves() -> [UInt64] { tree.takeLocalMoves() }
    func layouts(movedBy states: Set<Int32>) -> [UInt64] { tree.layouts(movedBy: states) }
    func takeRestedLayouts() -> [(handler: Int32, parameters: [Double])] { tree.takeRestedLayouts() }

    var layoutBodiesMove: Bool { tree.layoutBodiesMove }
}
