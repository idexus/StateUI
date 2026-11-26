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
    func present(states: [Int32: HostStateValue], properties: [UInt64: Set<Prop>])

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
    private let describedMotion: DescribedMotion
    private let layoutMotion: LayoutMotion
    private let sidebarSlide: SidebarSlide
    private let handPace: HandPace
    private let reducesMotion: () -> Bool

    /// Whether the core's last cycle said it has more to do.
    private var continues = false

    /// The latest time the cycle ran at. The display's frames come stamped on its clock and a turn between them on
    /// the runtime's own; neither takes the cycle back.
    /// Design: docs/design/host/runtime.md#one-frame
    private var time = -Double.infinity

    /// Whether a frame is hearing the user's reports: its own cycle works them out, and none runs before it.
    private var committing = false

    /// Whether a display frame is under way, and whether its own cycle has run: what a turn of that frame works
    /// out after it is a round of the frame.
    private var (framing, worked) = (false, false)

    /// Whether a frame is hearing the user's reports still: a render waits for the cycle that works them out.
    var isHearing: Bool { committing }

    /// Whether the toolkit lays out the frame the cycle last ran at, whose time stands while it does.
    private var layingOut = false

    /// The frame's batch: bound states' values, and moved properties per mounted element.
    private var states: [Int32: HostStateValue] = [:]
    private var properties: [UInt64: Set<Prop>] = [:]

    /// The time a reading held back by its cadence waits for; nil where none does.
    /// Design: docs/design/host/runtime.md#a-wake-at-a-time
    private var wakes: Double?
    let deadline = FrameDeadline()

    /// A cycle over the runtime's elements, on `clock`.
    public init(
        core: CoreLink,
        clock: any FrameClock,
        animator: Animator,
        stateChannels: StateChannels,
        describedMotion: DescribedMotion,
        layoutMotion: LayoutMotion,
        sidebarSlide: SidebarSlide,
        handPace: HandPace = HandPace(),
        reducesMotion: @escaping () -> Bool
    ) {
        self.core = core
        self.clock = clock
        self.animator = animator
        self.stateChannels = stateChannels
        self.describedMotion = describedMotion
        self.layoutMotion = layoutMotion
        self.sidebarSlide = sidebarSlide
        self.handPace = handPace
        self.reducesMotion = reducesMotion
    }

    /// One frame: the user's reports, the animations, the core's cycle, one walk, the hold, a render.
    public func frame(now: Double) {
        let now = onward(now)
        // What the user did since the last frame is said here and worked out in this frame's one cycle.
        // Design: docs/design/host/runtime.md#one-frame
        // A frame entered again from inside its own hearing is the frame still: the flags stand as it found them.
        // From here to its end every turn is the frame's, at the frame's instant - a press the hand's pace lights
        // turns the pump before the frame's own drain, and that turn's cycle is the frame's.
        let (hearing, outer) = (committing, framing)
        (committing, framing) = (true, true)
        HostProbe.timed(.events) { presenter?.commitUserReports(now: now) }
        committing = hearing
        if let runtime { handPace.pace(now: now, in: runtime) }
        drain(now: now)
        // A change waiting for the layout pass after its patch counts the frame.
        // Design: docs/design/host/motion.md#a-change-and-what-it-started
        runtime?.tree.changes.frameEnded()
        runtime?.tree.shared.frameEnded()
        presenter?.renderIfNeeded()
        framing = outer
        if !framing { worked = false }
        hold()
    }

    /// Advances the animations, runs the core's cycle, presents what moved and holds the clock.
    /// `reported` holds states the user changed, worn by every other bound control in the same walk.
    public func drain(now: Double, reported: [Int32: HostStateValue] = [:]) {
        let now = onward(now)
        states.merge(reported) { _, reported in reported }
        // The frame's own cycle is still to come: the state takes the user's word now, so what the user says
        // next - a rest after a move - reads it.
        guard !committing else { return collectStateChannels() }

        let reducesMotion = reducesMotion()
        sidebarSlide.pace(now: now)
        HostProbe.timed(.animations) {
            follow(animator.advance(to: now, reducesMotion: reducesMotion), reducedMotion: reducesMotion)
        }
        // A view kept past its time as it leaves is let go: after the frame's motions, so one landing now ends
        // as landed. Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
        runtime?.tree.exits.expire(now: now)

        // A display frame is one cycle: what a turn of it asks for after - a view its render made - is a round.
        let round = framing && worked
        if framing { worked = true }
        var cycle = HostProbe.timed(.cycle) { core.cycle(now: now, reducesMotion: reducesMotion, settling: round) }
        var (stirred, finished) = (cycle.stirred, cycle.finished)
        take(cycle.changes, now: now, reducesMotion: reducesMotion)

        // The frame settles at its own instant: what the channels answered the cycle's writes may stir an engine,
        // which runs in a round of this frame - no animation stepped, nothing presented between.
        // Design: docs/design/host/runtime.md#a-frame-settles
        var rounds = 0
        while core.cyclesAsked, rounds < Self.mostRounds {
            rounds += 1
            cycle = HostProbe.timed(.cycle) { core.cycle(now: now, reducesMotion: reducesMotion, settling: true) }
            stirred += cycle.stirred.filter { !stirred.contains($0) }
            finished += cycle.finished
            take(cycle.changes, now: now, reducesMotion: reducesMotion)
        }
        if rounds == Self.mostRounds, core.cyclesAsked {
            core.complain("A frame settled in \(Self.mostRounds) rounds with engines still at work: the rest of it "
                + "runs in the next cycle.")
        }

        HostProbe.timed(.layouts) {
            // A layout the cycle stirred is asked where its children stand now.
            // Design: docs/design/host/layout.md#a-layout-program
            for slot in stirred {
                if let mount = presenter?.mount(ofLayout: slot) { properties[mount, default: []].insert(.area) }
            }
            // And the children still on their way to their places take this frame's step.
            // Design: docs/design/host/layout.md#bodies
            for mount in presenter?.stepLayoutBodies() ?? [] { properties[mount, default: []].insert(.area) }
        }
        // And a view the hand moved by itself is drawn by its own transform.
        // Design: docs/design/host/interaction.md#a-views-own-press-and-drag
        for mount in presenter?.takeLocalMoves() ?? [] { properties[mount, default: []].insert(.translationX) }

        collectStateChannels()
        // A layout whose parameters moved this frame is asked where they stand, in this frame - before whoever
        // reads a frame is told what the frame moved.
        // Design: docs/design/host/layout.md#asked-in-the-hosts-frame
        HostProbe.timed(.layouts) {
            for mount in presenter?.layouts(movedBy: Set(states.keys)) ?? [] {
                properties[mount, default: []].insert(.area)
            }
        }
        tellFrameReaders()
        present()
        // And one that came to rest - no hand, its parameters where they are going, every child at its place -
        // says so once the frame that brought it there is shown.
        for rested in presenter?.takeRestedLayouts() ?? [] {
            runtime?.dispatch(rested.handler, payload: [.numbers(rested.parameters)])
        }

        // What an engine of the application finished is answered once its last frame is shown.
        for finished in finished {
            _ = core.complete(finished.completion, as: finished.outcome)
        }

        continues = cycle.continues
        hold()
    }

    /// How many rounds a frame settles in at most: a chain of engines each sampling what the one before wrote
    /// takes one a link. Past them the rest of the work is carried over to the next cycle, which is said once -
    /// a long sequence engines step through on purpose reaches the bound too, so no loop is accused.
    private static let mostRounds = 8

    /// Hands the channels what a cycle published, and tells the core what they answered at once.
    private func take(_ changes: [HostStateChange], now: Double, reducesMotion: Bool) {
        for change in changes {
            states[change.state] = change.value
            stateChannels.receive(change, now: now, reducesMotion: reducesMotion)
        }
        collectStateChannels()
    }

    /// Advances every animation to `now` and presents what moved.
    public func advanceAnimations(now: Double, reducesMotion: Bool) {
        let now = onward(now)
        sidebarSlide.pace(now: now)
        follow(animator.advance(to: now, reducesMotion: reducesMotion), reducedMotion: reducesMotion)
        tellFrameReaders()
        present()
        hold()
    }

    /// Presents the state channels on their own, after a render attached new ones, and holds the clock for what the
    /// render set moving.
    public func presentStateChannels() {
        collectStateChannels()
        present()
        hold()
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

    /// `now`, or the cycle's latest time where `now` stands before it or a layout pass holds the frame's.
    private func onward(_ now: Double) -> Double {
        // A frame's instant stands while the frame is worked out, as it does through the toolkit's layout pass.
        if !(layingOut || framing) || time == -.infinity { time = max(time, now) }
        return time
    }

    /// Holds the frame clock while an animation or the core's cycle moves, or the presenter wants frames.
    public func hold() {
        clock.held = continues
            || animator.isMoving
            || handPace.isOpen
            || core.cyclesPending
            || presenter?.wantsFrames == true
            || presenter?.layoutBodiesMove == true
            || runtime?.tree.changes.wantsFrames == true

        // A reading that waits for its window's end asks for one frame then, and for none meanwhile.
        if let wakes, !clock.held {
            deadline.arm(at: wakes, from: clock.now()) { [weak self] in self?.clock.held = true }
        } else {
            deadline.cancel()
        }
    }

    /// Has whoever reads a frame say it again where this frame draws a view elsewhere than the last did with no
    /// toolkit laying anything out: a place its layout's run moved, a transform presented.
    /// Design: docs/design/host/runtime.md#two-rectangles
    private func tellFrameReaders() {
        let moved = properties.values.contains { !$0.isDisjoint(with: Self.presentedGeometry) }
        if moved || placesTraveled { runtime?.frames.laidOut() }
        placesTraveled = false
    }

    /// What a frame presents that moves where a view is drawn.
    private static let presentedGeometry = MountedElement.transformProperties.union([.area])

    /// Whether the animator moved a child's place on this frame.
    private var placesTraveled = false

    private func follow(_ steps: [AnimationStep], reducedMotion: Bool) {
        stateChannels.follow(steps, reducedMotion: reducedMotion)
        describedMotion.follow(steps)
        layoutMotion.follow(steps)
        if steps.contains(where: { if case .placed = $0.target { true } else { false } }) { placesTraveled = true }
        sidebarSlide.follow(steps)
        collectStateChannels()

        for output in describedMotion.takeOutputs() {
            properties[output.key.mount, default: []].insert(output.key.property)
        }
    }

    /// Takes the channels' values into the batch, and their reports to the core at once.
    private func collectStateChannels() {
        for output in stateChannels.takeOutputs() {
            states[output.state] = HostBoundary.value(of: output.journey)

            // Every report of one frame names its time: the samples the core keeps are of one frame.
            if let report = output.report {
                _ = core.report(
                    output.journey, updating: report, through: output.binding, at: time, origin: output.origin)
            }
        }
    }

    /// What is shown is shown: the core is told what the views read show now, and takes its readings - as a frame
    /// is presented, and as the toolkit's layout pass ends (`FrameFollowers.reportLaidOut`).
    /// Design: docs/design/host/runtime.md#a-wake-at-a-time
    func tellReadings() {
        if let reads = runtime?.tree.shownReads, !reads.isEmpty { reads.tell(core) }
        if core.readingsWait || wakes != nil { wakes = core.frameApplied(at: max(time, clock.now())) }
    }

    /// Presents the batch in one walk, then answers every finished animation's waiter.
    private func present() {
        if !states.isEmpty || !properties.isEmpty {
            HostProbe.timed(.present) { presenter?.present(states: states, properties: properties) }
        }

        states.removeAll(keepingCapacity: true)
        properties.removeAll(keepingCapacity: true)

        // The readings of what this frame shows, now that it is shown - and before a movement's waiter is
        // answered, so whoever awaited the movement finds its last reading taken.
        tellReadings()

        for completion in stateChannels.takeCompletions() {
            _ = core.complete(completion.id, as: completion.outcome)
        }
    }
}
