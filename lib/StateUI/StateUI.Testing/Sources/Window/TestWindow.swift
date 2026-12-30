// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A window an application's test shows a page in, and uses as the application's user does: it finds a view by the
/// identifier automation knows it by or by its handle, acts on it and reads what it holds.
///
///     @MainActor
///     func testClicksAreCounted() async throws {
///         let window = try await TestWindow(motionLaw: .none) { MainPage() }
///         let button = try window.element("main.click")
///
///         try await button.perform(.activate)
///
///         XCTAssertEqual(try button.value(TextElementContract.text), "Clicked 1 time")
///         try await window.close()
///     }
///
/// The page runs on StateUI's core without a platform toolkit. A new test window closes the previous one.
/// `close()` waits for the page's lifecycle work. Dropping the window begins the same cleanup without waiting.
@MainActor
public final class TestWindow {
    /// The driver the window acts and reads through.
    let driver: any HostDriver
    let diagnostics = WindowDiagnostics()

    /// Complaints raised by this window before process-wide deduplication, including its initial render.
    public var complaints: [Complaint] { diagnostics.complaints }

    private var acknowledged: Set<Int> = []

    /// Checks and acknowledges one occurrence of an expected refusal. The full history stays in `complaints`.
    /// Use `checkForUnhandledErrors()` for a throwing handler.
    ///
    ///     try window.expectComplaint(.unsupportedContext)
    ///
    /// - Throws: `TestFailure.Code.mismatch` when no such unacknowledged refusal has occurred.
    @discardableResult
    public func expectComplaint(_ code: Complaint.Code) throws -> Complaint {
        let history = complaints
        guard code != .handlerFailed, let index = history.indices.first(where: {
            !acknowledged.contains($0) && history[$0].code == code
        }) else {
            throw TestFailure(code: .mismatch, description: "Expected a refusal [\(code)] in this window.")
        }
        acknowledged.insert(index)
        return history[index]
    }

    /// Reports outstanding handler errors once, including after close, without waiting for services.
    public func checkForUnhandledErrors() throws {
        try report(diagnostics.takeFailures(since: nil), "in the window")
    }

    /// The tree the page mounted; nil once the window closed.
    private var tree: MountedTree?

    /// The application this window started; an old window never closes a later registration.
    private let registration: UInt64

    /// The one teardown this window began, shared by every caller waiting for its end.
    private var closing: HostTeardown?

    /// The window standing: one at a time.
    private static weak var standing: TestWindow?

    /// The clock winding the window by hand; nil where the window runs its frames itself.
    let clock: TestClock?

    /// Whether the window stands: it has not been closed.
    var isOpen: Bool { tree != nil }

    /// Where the press under way stands; nil with none.
    var pressedAt: Point?

    /// The count of runs begun before the first act sent with no wait; nil while none was sent. What the runs begun
    /// since threw fails the flush that ran them.
    var sentSince: Int?
    var stepNumber = 0

    /// Number of actions and expectations attempted by this window.
    public var steps: Int { stepNumber }

    /// Shows `page` in a window, every change in it animating under `law` - `.none` for a change shown at once,
    /// where a test reads what it changed with no waiting.
    ///
    /// Given a `clock`, the window stands at the clock's time and moves none: a movement in it travels only as the
    /// test advances the clock.
    ///
    ///     let clock = TestClock()
    ///     let window = try await TestWindow(clock: clock) { PanelPage() }
    ///
    /// Acts are then sent with `TestElement.send(_:)`, which waits for nothing; `flush()` shows what they changed at
    /// the present time, and `clock.advance(by:)` moves it on.
    ///
    /// - Throws: `TestFailure` where `clock` already winds an open window.
    public convenience init(
        motionLaw law: MotionLaw = .standard, clock: TestClock? = nil,
        @ViewBuilder _ page: @escaping @MainActor () -> some View
    ) async throws {
        try await self.init(configuration: TestConfiguration(), motionLaw: law, clock: clock, page)
    }

    /// Opens a window with test measurements or services installed before the first render.
    public convenience init(
        configuration: TestConfiguration, motionLaw law: MotionLaw = .standard, clock: TestClock? = nil,
        @ViewBuilder _ page: @escaping @MainActor () -> some View
    ) async throws {
        if let wound = clock?.window, wound.isOpen {
            throw TestFailure(description: "the clock already winds an open window: one clock winds one at a time")
        }
        try await Self.standing?.close()
        let driver = ToolkitlessDriver()
        driver.layout = configuration.layout
        driver.responses = configuration.responses
        self.init(driver: driver, law: law, clock: clock, page)
        if let clock {
            clock.window = self
            try await flush()
        } else {
            try await settle(since: nil)
        }
    }

    convenience init<App: Application>(application: @escaping @MainActor () -> App) async throws {
        try await Self.standing?.close()
        let driver = ToolkitlessDriver()
        driver.installApplication = { Renderer.shared.setApplication(application()) }
        self.init(driver: driver, law: .none, clock: nil) { Text("") }
        try await settle(since: nil)
    }

    /// Changes the test viewport without creating a new window.
    public func resize(to size: Size) async throws {
        guard isOpen, let driver = driver as? ToolkitlessDriver else {
            throw TestFailure(description: "Only an open model window can be resized")
        }
        guard size.width.isFinite, size.height.isFinite, size.width >= 0, size.height >= 0 else {
            throw TestFailure(description: "Invalid viewport")
        }
        if driver.layout == nil { driver.layout = TestLayout(size: size) }
        driver.layout?.size = size
        diagnostics.observing { driver.arrange() }
        try await flush()
    }

    /// Shows `page` through `driver` - a host's own, on its toolkit - every change animating under `law`, a second
    /// of its frames run: what a host's suite walks a window through (`TestWindowWalk`).
    @_spi(Host) public convenience init(
        driver: any HostDriver, motionLaw law: MotionLaw = .standard,
        @ViewBuilder _ page: @escaping @MainActor () -> some View
    ) {
        self.init(driver: driver, law: law, clock: nil, page)
        // The page's own work - a service begun as it appears - is the page's, not an act's: a second of frames.
        try? settleNow(since: nil)
    }

    /// Mounts `page` through `driver`, its frames at `clock`'s time where one is given, and runs none.
    private init(
        driver: any HostDriver, law: MotionLaw, clock: TestClock?,
        @ViewBuilder _ page: @escaping @MainActor () -> some View
    ) {
        self.driver = driver
        self.clock = clock
        if let clock {
            let start = ContinuousClock.now
            diagnostics.now = { start + clock.now }
            diagnostics.sleep = clock.sleep
        }
        Self.standing?.beginClose()
        if !(driver is ToolkitlessDriver) { HostBoundary.keepHandlerFailures() }
        // End the previous registration before setting the new window's law.
        // Design: docs/design/host/testing.md#a-window-with-no-toolkit
        _ = Renderer.shared.clearApplication(expected: Renderer.shared.applicationRegistration)
        HostBoundary.application.motionLaw = law
        tree = diagnostics.observing { driver.start(clock: clock?.source, reducesMotion: false) { page() } }
        registration = Renderer.shared.applicationRegistration
        Self.standing = self
    }

    isolated deinit {
        beginClose()
    }

    /// Closes the window, cancels the page's owned work and waits for its disappearing and destroying handlers to
    /// finish. A closed window has no views to find. Calling this again waits for the same cleanup, without running
    /// it twice; it never closes a later window.
    ///
    ///     try await window.close()
    ///
    /// - Throws: `TestFailure` for outstanding handler errors, unexpected coded refusals, unsatisfied replies
    ///   or cleanup still under way after ten seconds. Throws `CancellationError` if
    ///   the task waiting for it is cancelled. The window remains closed in either case.
    public func close() async throws {
        try await close(until: .now + Self.patience)
    }

    /// Asks to close the window as its user does - the close button, the system's Back - and waits for what its
    /// page answers (`onWindowCloseRequested`): true where the window closed, false where a page keeps it open,
    /// everything in it as it stood. A window nothing in which is asked closes.
    ///
    ///     XCTAssertFalse(try await window.requestClose(), "the draft is unsaved")
    ///
    /// A window that closed is closed as `close()` leaves it: it has no views to find, and `close()` after it does
    /// nothing more.
    ///
    /// - Throws: `TestFailure` for a window closed already, and where the page's answer threw an error nobody
    ///   caught - the window stays open then.
    public func requestClose() async throws -> Bool {
        guard let window = root?.windows.first else {
            throw TestFailure(code: .windowClosed, description: "the window is closed already: there is none to ask to close")
        }
        return try await requestClose(window)
    }

    func requestClose(_ window: MountedElement) async throws -> Bool {
        let begun = HostBoundary.runsBegun
        try diagnostics.observing { try driver.perform(.close, on: window) }
        try await answered(since: begun)
        try failIfHandlersFailed(since: begun, "during the request to close the window")
        guard root?.windows.contains(where: { $0 === window }) != true else { return false }
        if root?.windows.isEmpty != false { try await close() }
        return true
    }

    /// Waits for the answer of the pages asked whether the window may close: the asking runs no handler of its own
    /// between the pages' answers, so the runs begun alone do not say it is over.
    /// Design: docs/design/host/testing.md#a-close-asked-for
    private func answered(since begun: Int) async throws {
        guard clock != nil else {
            try await settle(since: begun)
            let deadline = ContinuousClock.now + Self.patience
            while HostBoundary.closeBeingAsked {
                guard ContinuousClock.now < deadline else {
                    throw TestFailure(description: "the page's answer to the request to close never came after \(Self.patience)")
                }
                diagnostics.observing { driver.step() }
                await Task.yield()
            }
            return
        }
        for _ in 0..<Self.flushRounds {
            try await flush()
            if !HostBoundary.closeBeingAsked, HostBoundary.runsUnderWay(since: begun) == 0 { return }
        }
        throw TestFailure(description: "the page's answer to the request to close never came with no time passing: "
            + "it waits for something the clock or another task gives")
    }

    /// Waits for this window's cleanup alone, with a bounded deadline.
    func close(until deadline: ContinuousClock.Instant) async throws {
        let ending = beginClose()
        while !ending.isFinished {
            try Task.checkCancellation()
            try Self.checkCloseDeadline(deadline)
            diagnostics.observing { driver.step() }
            await Task.yield()
        }
        try verifyClose()
    }

    /// The same wait in a native host's own loop, whose steps run the UI thread's work.
    @_spi(Host) public func closeNow() throws {
        let ending = beginClose()
        let deadline = ContinuousClock.now + Self.patience
        while !ending.isFinished {
            try Self.checkCloseDeadline(deadline)
            diagnostics.observing { driver.step() }
        }
        try verifyClose()
    }

    private func verifyClose() throws {
        let failures = diagnostics.takeFailures(since: nil)
        var messages = failures
        let reason: TestFailure.Code = failures.isEmpty ? .unexpectedComplaint : .handlerFailed
        for (index, issue) in complaints.enumerated() {
            guard let code = issue.code, code != .handlerFailed, acknowledged.insert(index).inserted else { continue }
            messages.append(issue.description)
        }
        do { try (driver as? ToolkitlessDriver)?.verifyReplies(closing: true) }
        catch let failure as TestFailure {
            if messages.isEmpty { throw failure }
            messages.append(failure.description)
        }
        guard !messages.isEmpty else { return }
        throw TestFailure(code: reason, description: "Window closed with unhandled issues:\n" + messages.joined(separator: "\n"))
    }

    /// One teardown for explicit closure, replacement and release, scoped to the application this window made.
    /// Design: docs/design/host/testing.md#closing-a-window
    @discardableResult
    private func beginClose() -> HostTeardown {
        if let closing { return closing }
        tree = nil
        diagnostics.sleep = { _ in throw CancellationError() }
        clock?.cancelDelays()
        let ending = diagnostics.observing { Renderer.shared.clearApplication(expected: registration) }
        closing = ending
        if Renderer.shared.applicationRegistration == registration { driver.close() }
        if Self.standing === self { Self.standing = nil }
        return ending
    }

    private static func checkCloseDeadline(_ deadline: ContinuousClock.Instant) throws {
        guard ContinuousClock.now < deadline else {
            throw TestFailure(description: "the window closed, but its lifecycle work did not finish before the deadline")
        }
    }

    /// Counts matching views, optionally only those accepting contact. A closed window throws.
    public func count(_ identifier: String, activeOnly: Bool = false) throws -> Int {
        try TestElement(window: self, finding: .identifier(identifier)).countMatches(activeOnly)
    }

    /// The view automation knows by `identifier` - its `accessibilityIdentifier`; it fails where no view, or more
    /// than one, has it.
    ///
    ///     let button = try window.element("main.click")
    public func element(_ identifier: String) throws -> TestElement {
        let element = TestElement(window: self, finding: .identifier(identifier))
        _ = try element.mounted()
        return element
    }

    /// The view `handle` is pinned on; it fails where the handle is on no view, or on several. The view is found
    /// again each time the element is used, so a handle pinned on another view meanwhile finds that one.
    ///
    ///     let page = SignInPage()  // keeping `@State var name = Control<TextField>()`
    ///     let window = try await TestWindow(motionLaw: .none) { page }
    ///     let field = try window.element(page.name)
    public func element<Target>(_ handle: Control<Target>) throws -> TestElement {
        let element = TestElement(window: self, finding: .control { handle.places })
        _ = try element.mounted()
        return element
    }

    /// The elements the page mounted now, searched from the window's root; none once the window closed.
    var root: MountedElement? { tree?.root }

    /// The model lays out and comes to rest at once: the lists are checked for room as a host's are at rest.
    /// Design: docs/design/host/items.md#a-list-with-no-room
    private func checkRoom() {
        guard let driver = driver as? ToolkitlessDriver, driver.layout != nil, let runtime = driver.runtime else { return }
        diagnostics.observing { runtime.frames.checkRooms() }
    }

    /// Runs the work that is ready and shows what it changed, at the present time: the handlers an act raised, the
    /// build they asked for, the patch. No time passes, so a movement begun stands where it began and an engine
    /// asking for its next frame waits for the clock. A closed window has nothing to flush.
    ///
    ///     try button.send(.activate)
    ///     try await window.flush()
    ///
    /// - Throws: `TestFailure` where work keeps coming with no time passing, where a handler resumed never runs
    ///   again, and where a handler an act sent raised threw an error nobody caught.
    /// Design: docs/design/host/testing.md#a-clock-wound-by-hand
    public func flush() async throws {
        var quiet = 0
        var rounds = 0
        let deadline = ContinuousClock.now + Self.patience
        while isOpen, quiet < 2 {
            guard rounds < Self.flushRounds else {
                throw TestFailure(description: "the page's work never came to rest at one time: \(rounds) turns ran")
            }
            let waited = HostBoundary.wantsTurn || resumeLanding
            diagnostics.observing { driver.turn() }
            await Task.yield()
            let landing = resumeLanding
            quiet = waited || HostBoundary.wantsTurn || landing ? 0 : quiet + 1
            // A turn spent waiting for a resume to land is no work that keeps coming: time bounds it, not turns.
            // Design: docs/design/host/testing.md#a-wake-still-landing
            guard landing else {
                rounds += 1
                continue
            }
            guard ContinuousClock.now < deadline else {
                throw TestFailure(description: "a handler resumed never ran again after \(Self.patience)")
            }
        }
        checkRoom()
        if let sentSince { try failIfHandlersFailed(since: sentSince, "after an act was sent") }
    }

    /// Whether a handler resumed has yet to run again: one the library resumed, or a sleeper the clock woke.
    private var resumeLanding: Bool {
        HostBoundary.resumesWaiting || (clock?.wakesPending ?? 0) > 0
    }

    /// Fails where a run descending from one begun after `mark` threw an error nobody caught - the handlers an act
    /// raised and what they began, the runs its wait is for - saying each error once, `when` it was heard.
    /// Design: docs/design/host/testing.md#a-handler-that-throws
    func failIfHandlersFailed(since mark: Int, _ when: String) throws {
        let reasons = driver is ToolkitlessDriver
            ? diagnostics.takeFailures(since: mark) : HostBoundary.takeHandlerFailures(since: mark)
        // A mismatch of the script fails the act with the errors taken here, said together, none left unsaid.
        do { try (driver as? ToolkitlessDriver)?.verifyReplies(closing: false) }
        catch let mismatch as TestFailure where !reasons.isEmpty {
            throw TestFailure(
                code: .handlerFailed,
                description: "\(mismatch.description); a handler failed \(when): \(reasons.joined(separator: "; "))")
        }
        try report(reasons, when)
    }

    private func report(_ reasons: [String], _ when: String) throws {
        guard !reasons.isEmpty else { return }
        throw TestFailure(code: .handlerFailed, description: "a handler failed \(when): \(reasons.joined(separator: "; "))")
    }

    /// One display frame at the clock's time, the work ready before it and what it raised after.
    func frame() async throws {
        try await flush()
        guard isOpen else { return }
        diagnostics.observing { driver.frame() }
        try await flush()
    }

    /// How many turns a flush takes before it says the work never rests.
    private static let flushRounds = 1_000

    /// Runs the page's work until nothing more waits: the runs begun since `mark` - the handlers an act raised, the
    /// work they began - to their end, and a second of frames after the last, the UI thread's work run between the
    /// steps; a second of frames alone where `mark` is nil.
    /// - Throws: `TestFailure` where a run begun since `mark` is still under way as the patience runs out.
    func settle(since mark: Int?) async throws {
        var frames = 0
        let deadline = ContinuousClock.now + Self.patience
        while frames < Self.turns {
            if try Self.waiting(since: mark, until: deadline) { frames = 0 }
            diagnostics.observing { driver.step() }
            frames += 1
            await Task.yield()
        }
        checkRoom()
    }

    /// The same, the driver's steps alone running the UI thread's work - a host's own loop, turned by its driver.
    func settleNow(since mark: Int?) throws {
        var frames = 0
        let deadline = ContinuousClock.now + Self.patience
        while frames < Self.turns {
            if try Self.waiting(since: mark, until: deadline) { frames = 0 }
            diagnostics.observing { driver.step() }
            frames += 1
        }
    }

    /// Whether a run begun since `mark` is still under way; it fails where `deadline` has passed with one standing.
    private static func waiting(since mark: Int?, until deadline: ContinuousClock.Instant) throws -> Bool {
        guard let mark else { return false }
        let standing = HostBoundary.runsUnderWay(since: mark)
        guard standing > 0 else { return false }
        guard ContinuousClock.now < deadline else {
            throw TestFailure(description: "\(standing) run(s) the act began are still under way after \(patience)")
        }
        return true
    }

    /// How many steps a settling takes after the last run ends: a second of frames, the work waiting between them.
    private static let turns = 60

    /// How long a settling waits on the runs an act began before failing.
    private static let patience = Duration.seconds(10)
}
