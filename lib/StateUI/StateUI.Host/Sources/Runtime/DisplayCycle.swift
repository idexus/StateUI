// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a frame presents through: the runtime, for the mounted tree and the windows around it.
@MainActor protocol FramePresenter: AnyObject {
    /// Whether a scroller still moves or owes a report, or a frame read may have moved: it wants frames.
    var wantsFrames: Bool { get }

    /// Commits what the user did on the scrollers since the last frame, then where read frames stand, as one batch.
    func commitUserReports(now: Double)

    /// Presents one frame's batch in one walk: bound states' values and moved properties.
    func present(states: [Int32: CarriedForm], properties: [UInt64: Set<PropertyKey>])

    /// Renders when the core has changed since the last render.
    func renderIfNeeded()

    /// The element running the layout program `slot` names, by its mount, where its children stand somewhere new;
    /// nil where none runs it or nothing moved.
    func mount(ofLayout slot: UInt64) -> UInt64?

    /// Steps the children still on their way to the places a layout program gave them, and answers the elements
    /// whose children stand somewhere new, by mount.
    func stepLayoutBodies() -> [UInt64]

    /// Whether such a child is still on its way: the frames go on for it.
    var layoutBodiesMove: Bool { get }

    /// The elements the hand moved by themselves since the last frame, where no layout program places them, by
    /// mount.
    func takeLocalMoves() -> [UInt64]

    /// The layouts whose parameters one of `states` moved this frame, asked where they stand now: those whose
    /// children stand somewhere new, by mount.
    func layouts(movedBy states: Set<Int32>) -> [UInt64]

    /// The layouts that came to rest since they were last asked: what hears each, and where its parameters stand.
    func takeRestedLayouts() -> [(handler: Int32, parameters: [Double])]
}

extension FramePresenter {
    func takeLocalMoves() -> [UInt64] { [] }
    func layouts(movedBy states: Set<Int32>) -> [UInt64] { [] }
    func takeRestedLayouts() -> [(handler: Int32, parameters: [Double])] { [] }
}

/// One frame of the display's clock, in the order every runtime keeps.
/// Design: docs/design/host/runtime.md#one-frame
@_spi(Host) @MainActor public final class DisplayCycle {
    /// What the frame presents through.
    weak var presenter: (any FramePresenter)?

    /// The runtime an open wheel's let-go is said in.
    weak var runtime: HostRuntime?

    private let core: CoreLink
    private let clock: any FrameClock
    private let animator: Animator
    private let stateChannels: StateChannels
    private let describedMotions: DescribedMotions
    private let travelingLayouts: TravelingLayouts
    private let sidebarSlides: SidebarSlides
    private let framedHands: FramedHands
    private let reducesMotion: () -> Bool

    /// Whether the core's last cycle said it has more to do.
    private var continues = false

    /// The latest time the cycle ran at. The display's frames come stamped on its clock and a turn between them on
    /// the runtime's own; neither takes the cycle back.
    /// Design: docs/design/host/runtime.md#one-frame
    private var time = -Double.infinity

    /// Where a display frame under way stands: hearing its input, working it out, or past its one walk. Nil
    /// between frames, where a drain shows what it worked out at once.
    private enum Phase { case hearing, working, shown }
    private var phase: Phase?

    /// The frame gathers reports before it runs the engines and renders their results.
    var isHearing: Bool { phase == .hearing }

    /// Whether the toolkit lays out the frame the cycle last ran at, whose time stands while it does.
    private var layingOut = false

    /// The output of the drains contributing to one presentation, detached before the tree calls into native layout.
    private struct Presentation {
        var states: [Int32: CarriedForm] = [:]
        var properties: [UInt64: Set<PropertyKey>] = [:]
        var stirred: [UInt64] = []
        var finished: [HostFinishedMotion] = []
        var actions: [() -> Void] = []
        var placesTraveled = false
        var needsLayout = false
        var needsReadings = false

        var waits: Bool { needsLayout || needsReadings || !states.isEmpty || !actions.isEmpty }
    }

    private var pending = Presentation()

    /// The time a reading held back by its cadence waits for; nil where none does.
    /// Design: docs/design/host/runtime.md#a-wake-at-a-time
    private var wakes: Double?
    let wake = FrameWake()

    /// A cycle over the runtime's elements, on `clock`.
    public init(
        core: CoreLink,
        clock: any FrameClock,
        animator: Animator,
        stateChannels: StateChannels,
        describedMotions: DescribedMotions,
        travelingLayouts: TravelingLayouts,
        sidebarSlides: SidebarSlides,
        framedHands: FramedHands = FramedHands(),
        reducesMotion: @escaping () -> Bool
    ) {
        self.core = core
        self.clock = clock
        self.animator = animator
        self.stateChannels = stateChannels
        self.describedMotions = describedMotions
        self.travelingLayouts = travelingLayouts
        self.sidebarSlides = sidebarSlides
        self.framedHands = framedHands
        self.reducesMotion = reducesMotion
    }

    /// One display frame gathers input, runs its engines, renders and settles, then presents the batch once.
    public func frame(now: Double) {
        let now = onward(now)
        let outer = phase
        phase = .hearing
        HostProbe.timed(.events) { presenter?.commitUserReports(now: now) }
        if let runtime { framedHands.pace(now: now, in: runtime) }
        if let outer {
            phase = outer
            return
        }

        phase = .working
        work(now: now, settling: false)
        presenter?.renderIfNeeded()
        show()
        runtime?.tree.changes.frameEnded()
        runtime?.tree.shared.frameEnded()
        // Work requested by presenting the frame keeps its instant and contributes to the next presentation.
        presenter?.renderIfNeeded()
        phase = nil
        hold()
    }

    /// Advances the animations and runs the core's cycle. A display frame gathers every drain into one presentation.
    /// `reported` holds the values the user changed for the other controls showing them.
    public func drain(now: Double, reported: [Int32: CarriedForm] = [:]) {
        let now = onward(now)
        pending.states.merge(reported) { _, reported in reported }
        guard !isHearing else { return collectStateChannels() }
        work(now: now, settling: phase != nil)
        showIfBetweenFrames()
    }

    /// Works a drain out and shows nothing: the animations stepped and the frame's cycle run, where it is no
    /// round of a frame already worked out, then the rounds that settle it.
    private func work(now: Double, settling: Bool) {
        let reducesMotion = reducesMotion()
        if !settling {
            sidebarSlides.pace(now: now)
            HostProbe.timed(.animations) {
                follow(animator.advance(to: now, reducesMotion: reducesMotion))
            }
            // An exit expires after the frame's animations have had their chance to land.
            // Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
            runtime?.tree.exits.expire(now: now)
        }

        pending.needsLayout = true
        var cycle = HostProbe.timed(.cycle) { core.cycle(now: now, reducesMotion: reducesMotion, settling: settling) }
        take(cycle, now: now, reducesMotion: reducesMotion)

        // The frame settles at its own instant: what the channels answered the cycle's writes may stir an engine,
        // which runs in a round of this frame - no animation stepped, nothing presented between.
        // Design: docs/design/host/runtime.md#a-frame-settles
        var rounds = 0
        while core.cyclesAsked, rounds < Self.mostRounds {
            rounds += 1
            cycle = HostProbe.timed(.cycle) { core.cycle(now: now, reducesMotion: reducesMotion, settling: true) }
            take(cycle, now: now, reducesMotion: reducesMotion)
        }
        if rounds == Self.mostRounds, core.cyclesAsked {
            core.complain("A frame settled in \(Self.mostRounds) rounds with engines still at work: the rest of it "
                + "runs in the next cycle.")
        }

        continues = cycle.continues
    }

    private func prepareLayouts(_ frame: inout Presentation) {
        HostProbe.timed(.layouts) {
            // A layout the cycle stirred is asked where its children stand now.
            // Design: docs/design/host/layout.md#a-layout-program
            for slot in frame.stirred {
                if let mount = presenter?.mount(ofLayout: slot) { frame.properties[mount, default: []].insert(.area) }
            }
            // And the children still on their way to their places take this frame's step.
            // Design: docs/design/host/layout.md#bodies
            for mount in presenter?.stepLayoutBodies() ?? [] { frame.properties[mount, default: []].insert(.area) }
        }
        // And a view the hand moved by itself is drawn by its own transform.
        // Design: docs/design/host/interaction.md#a-views-own-press-and-drag
        for mount in presenter?.takeLocalMoves() ?? [] { frame.properties[mount, default: []].insert(.translationX) }

        // A layout whose parameters moved this frame is asked where they stand, in this frame - before whoever
        // reads a frame is told what the frame moved.
        // Design: docs/design/host/layout.md#asked-in-the-hosts-frame
        HostProbe.timed(.layouts) {
            for mount in presenter?.layouts(movedBy: Set(frame.states.keys)) ?? [] {
                frame.properties[mount, default: []].insert(.area)
            }
        }
    }

    /// How many rounds a frame settles in at most: a chain of engines each sampling what the one before wrote
    /// takes one a link. Past them the rest of the work is carried over to the next cycle, which is said once -
    /// a long sequence engines step through on purpose reaches the bound too, so no loop is accused.
    private static let mostRounds = 8

    /// Hands the channels what a cycle published, and tells the core what they answered at once.
    private func take(_ cycle: HostCycleResult, now: Double, reducesMotion: Bool) {
        for slot in cycle.stirred where !pending.stirred.contains(slot) { pending.stirred.append(slot) }
        pending.finished += cycle.finished
        for change in cycle.changes {
            pending.states[change.state] = change.value
            stateChannels.receive(change, now: now, reducesMotion: reducesMotion)
        }
        collectStateChannels()
    }

    /// Advances every animation to `now` and presents what moved.
    public func advanceAnimations(now: Double, reducesMotion: Bool) {
        let now = onward(now)
        sidebarSlides.pace(now: now)
        follow(animator.advance(to: now, reducesMotion: reducesMotion))
        showIfBetweenFrames()
    }

    /// Presents the state channels on their own, after a render attached new ones, and holds the clock for what the
    /// render set moving.
    public func presentStateChannels() {
        collectStateChannels()
        showIfBetweenFrames()
    }

    /// Runs `body` within the toolkit's layout pass of the frame the cycle last ran at: every turn it takes runs at
    /// that frame's time, so what the pass says moves no animation on.
    /// Design: docs/design/host/runtime.md#where-a-view-stands
    public func inLayoutPass(_ body: () -> Void) {
        let outer = layingOut
        layingOut = true
        defer { layingOut = outer }
        body()
    }

    /// Runs `body`, a whole display frame with the layouts around its cycle, at the instant `now`: what sets out in any of
    /// them sets out together.
    /// Design: docs/design/host/runtime.md#where-a-view-stands
    func atDisplayTime(_ now: Double, _ body: () -> Void) {
        _ = onward(now)
        inLayoutPass(body)
    }

    /// The first reading sets the initial instant. A later reading between passes can start
    /// new work now without advancing the frame the toolkit is still laying out.
    func presentationTime() -> Double {
        if time == -.infinity { time = clock.now() }
        else if phase == nil && !layingOut { return max(time, clock.now()) }
        return time
    }

    /// `now`, or the frame's instant while a frame or the toolkit's layout pass holds it; never before the last.
    private func onward(_ now: @autoclosure () -> Double) -> Double {
        if (phase == nil && !layingOut) || time == -.infinity { time = max(time, now()) }
        return time
    }

    /// Whether nothing moves or waits: no animation, no cycle asked or carried, no hand open, nothing the presenter
    /// or the tree's changes want frames for - what stands is where the host comes to rest.
    public var isAtRest: Bool {
        !(continues
            || pending.waits
            || animator.isMoving
            || framedHands.isOpen
            || core.cyclesPending
            || presenter?.wantsFrames == true
            || presenter?.layoutBodiesMove == true
            || runtime?.tree.changes.wantsFrames == true)
    }

    /// Holds the frame clock while an animation or the core's cycle moves, or the presenter wants frames; at rest,
    /// the lists the toolkit laid out since are checked for room.
    public func hold() {
        guard !isOver else { return }
        clock.held = !isAtRest
        if !clock.held { runtime?.frames.cameToRest() }

        let next = [wakes, runtime?.tree.exits.deadline].compactMap { $0 }.min()
        if let next, !clock.held {
            wake.arm(at: next, from: clock.now()) { [weak self] in self?.clock.held = true }
        } else {
            wake.cancel()
        }
    }

    /// Has every view whose frame is read say it again where this frame draws a view elsewhere than the last did with no
    /// toolkit laying anything out: a place its layout's run moved, a transform presented.
    /// Design: docs/design/host/runtime.md#two-rectangles
    private func reportMovedFrames(_ frame: Presentation) {
        let transformed = frame.properties.values.contains { !$0.isDisjoint(with: MountedElement.transformProperties) }
        if transformed || movesPlaces(frame) { runtime?.frames.laidOut() }
    }

    /// Whether `frame` places a view elsewhere: a place on its way, or a layout asked where its children stand.
    private func movesPlaces(_ frame: Presentation) -> Bool {
        frame.placesTraveled || frame.properties.values.contains { $0.contains(.area) }
    }

    private func follow(_ steps: [AnimationStep]) {
        stateChannels.follow(steps)
        describedMotions.follow(steps)
        travelingLayouts.follow(steps)
        if steps.contains(where: { if case .placed = $0.target { true } else { false } }) { pending.placesTraveled = true }
        sidebarSlides.follow(steps)
        collectStateChannels()

        for output in describedMotions.takeFrames() {
            pending.properties[output.key.mount, default: []].insert(output.key.property)
        }
    }

    /// Takes the channels' values into the batch, and their reports to the core at once.
    private func collectStateChannels() {
        for output in stateChannels.takeFrames() {
            pending.states[output.state] = HostBoundary.value(of: output.standing)

            // Every report of one frame names its time: the samples the core keeps are of one frame.
            if let reported = output.reported {
                _ = core.report(
                    output.standing, updating: reported, through: output.attachment, at: time, origin: output.origin)
            }
        }
    }

    /// What is shown is shown: the core is told what the views read show now, and takes its readings - as a frame
    /// is presented, and as the toolkit's layout pass ends (`FrameFollowers.reportLaidOut`).
    /// Design: docs/design/host/runtime.md#a-wake-at-a-time
    func tellReadings() {
        if let tree = runtime?.tree, !tree.dirtyCanvases.isEmpty, phase != .hearing {
            tree.drawCanvases(at: time.isFinite ? time : presentationTime())
        }
        if let reads = runtime?.tree.shownReads, !reads.isEmpty {
            reads.tell(core, places: runtime?.frames.placesOwed != true)
        }
        if core.readingsWait || wakes != nil { wakes = core.frameApplied(at: presentationTime()) }
    }

    /// A layout pass inside a frame contributes its readings to the presentation that shows its geometry.
    func readLayoutWhenShown() {
        switch phase {
        case nil, .hearing: tellReadings()
        case .working: break
        case .shown: pending.needsReadings = true
        }
    }

    /// An act issued during a frame runs once the interface its handler changed is shown. Between frames it
    /// waits for no tick: what the frame before left for its next presentation is shown with the act's turn.
    func whenPresented(_ action: @escaping () -> Void) {
        guard phase == nil else { return pending.actions.append(action) }

        if pending.waits {
            show()
            hold()
        }
        action()
    }

    /// The runtime presents no more: what waited for its next frame is said and performed on what stands, as that frame
    /// would - the movements finished, then the acts - so whoever awaits one hears of it.
    func performWhatWaits() {
        let (finished, actions) = (pending.finished, pending.actions)
        (pending.finished, pending.actions) = ([], [])
        for motion in finished { _ = core.complete(motion.completion, as: motion.result) }
        for action in actions { action() }
    }

    /// The presentation is over: it asks for no frame from here on, nor for one at a time a reading waits for.
    func end() {
        isOver = true
        wakes = nil
        wake.cancel()
        clock.held = false
    }
    private var isOver = false

    /// Shows what a drain worked out at once between frames; inside a frame it waits for the frame's walk.
    private func showIfBetweenFrames() {
        guard phase == nil else {
            pending.needsReadings = true
            return
        }
        show()
        hold()
    }

    /// The one walk of what waits: the layouts asked where their views stand, the batch presented, then the
    /// readings of what is shown, the answers to what finished, and the acts that waited for it.
    private func show() {
        collectStateChannels()
        var frame = pending
        pending = Presentation()
        let completions = stateChannels.takeCompletions()
        if frame.needsLayout { prepareLayouts(&frame) }
        reportMovedFrames(frame)
        if !frame.states.isEmpty || !frame.properties.isEmpty {
            HostProbe.timed(.present) { presenter?.present(states: frame.states, properties: frame.properties) }
        }
        if phase == .working { phase = .shown }
        if movesPlaces(frame) { runtime?.frames.placesPresented(inAFrame: phase == .shown) }
        tellReadings()
        for completion in completions { _ = core.complete(completion.id, as: completion.result) }
        if frame.needsLayout {
            for rested in presenter?.takeRestedLayouts() ?? [] {
                runtime?.dispatch(rested.handler, payload: [.numbers(rested.parameters)])
            }
        }
        for motion in frame.finished { _ = core.complete(motion.completion, as: motion.result) }
        runtime?.tree.changes.answer()
        for action in frame.actions { action() }
    }
}
