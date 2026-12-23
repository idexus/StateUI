// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Whether the application below shows its panel whole, and the handle on that panel.
@MainActor private let panelShown = State(wrappedValue: true)
@MainActor private let fadingPanel = Control<Stack>()

/// A panel that fades by its own motion, beside a line that stands.
private struct Fading: View {
    var body: some View {
        VStack {
            VStack { Text("panel") }
                .opacity(panelShown.wrappedValue ? 1 : 0)
                .motionLaw(.eased(.milliseconds(200), curve: .linear))
                .control(fadingPanel)
            Text("beside")
        }
    }
}

private struct FadingApplication: Application {
    var body: some Scene { WindowGroup { Fading() } }
}

/// Two states a host carries - one moving a line in the panel, one a line beside it - and the handle on the panel.
@MainActor private let panelShift = State(wrappedValue: 0.0)
@MainActor private let besideShift = State(wrappedValue: 0.0)
@MainActor private let slidingPanel = Control<Stack>()

/// A panel whose line a state moves, beside a line another state moves.
private struct Sliding: View {
    var body: some View {
        VStack {
            VStack { Text("panel").translationX(panelShift.projectedValue) }
                .control(slidingPanel)
            Text("beside").translationX(besideShift.projectedValue)
        }
        .motionLaw(.eased(.milliseconds(200), curve: .linear), for: panelShift.projectedValue)
        .motionLaw(.eased(.milliseconds(600), curve: .linear), for: besideShift.projectedValue)
    }
}

private struct SlidingApplication: Application {
    var body: some Scene { WindowGroup { Sliding() } }
}

/// A presentation change on the host's side: what its render starts under the view it is made at is what it waits
/// for, and each of its two answers is said once.
@MainActor
final class PresentationChangesTests: XCTestCase {
    /// A tree of a root stack holding a panel and a line beside it, on a clock a test winds.
    @MainActor
    private final class Bench {
        let clock = WoundClock()
        let runtime: HostRuntime

        /// A bench whose views keep a child that left where `keeps`, the application moving in `milliseconds`.
        init(keeps: Bool = true, motion milliseconds: Int = 200) {
            runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in
                let view = NoView()
                view.animatesProperties = true
                view.keepsExits = keeps
                return view
            }, log: { _ in })
            runtime.travelingLayouts.applicationLaw = .eased(.milliseconds(milliseconds), curve: .linear)
            show(panel: 1, beside: 1, lines: ["line"], complete: true)
            place("line", at: 0)
        }

        var tree: MountedTree { runtime.tree }

        /// A text of `id` at `opacity`, moving there in `milliseconds` where given.
        private static func text(_ id: String, _ opacity: Double?, in milliseconds: Int?) -> HostPatch {
            var patch = HostPatch(id: .named(id), type: .text)
            if let opacity { patch.properties = [.opacity: .number(opacity)] }
            if let milliseconds {
                patch.describedMotions = [.opacity: HostDescribedMotion(law: .eased(.milliseconds(milliseconds), curve: .linear))]
            }
            return patch
        }

        /// Says the panel's opacity and the line's beside it, each moving there in so many milliseconds; nil says
        /// nothing of one, which stands as it is. `lines` are the texts the panel holds, where they change.
        func show(
            panel: Double?, over panelTime: Int? = nil, beside: Double?, besideOver besideTime: Int? = nil,
            lines: [String]? = nil, complete: Bool = false
        ) {
            var root = HostPatch(id: .named("root"), type: .stack)
            var panelPatch = HostPatch(id: .named("panel"), type: .stack)
            if let panel { panelPatch.properties = [.opacity: .number(panel)] }
            if let panelTime {
                panelPatch.describedMotions = [.opacity: HostDescribedMotion(law: .eased(.milliseconds(panelTime), curve: .linear))]
            }
            if let lines {
                panelPatch.children = .arranged(lines.map { name in
                    var line = HostPatch(id: .named(name), type: .text)
                    // A line named "going" leaves by fading.
                    if name == "going" { line.properties = [.transition: Self.fades.memberValue] }
                    return line
                })
            }
            root.children = .arranged([panelPatch, Self.text("beside", beside, in: besideTime)])
            tree.apply(root, complete: complete)
        }

        static let fades = Transition(enter: .identity, exit: .opacity)

        var panel: MountedElement { tree.root!.children[0] }

        /// The views places are given to, by the line's name.
        private var views: [String: Placed] = [:]

        /// The panel's layout pass: stands its line `name` at `y`, as an arrangement placing what a patch said.
        func place(_ name: String, at y: Double, entering: Bool = false) {
            guard let line = panel.children.first(where: { $0.id == .named(name) }) else { return }

            let view = views[name, default: Placed()]
            views[name] = view
            let law = MotionLaw.eased(.milliseconds(200), curve: .linear)
            runtime.travelingLayouts.place(
                view, mount: line.mount, at: Rect(x: 0, y: y, width: 100, height: 20), stated: [], words: .none,
                natural: { _ in Size(width: 100, height: 20) },
                enter: entering ? { entry in line.enter(Shown(), as: entry, presentsOpacity: true) } : nil,
                in: ArrangementMotion(law: law, lanes: .all, joins: true), room: nil)
        }

        /// A change at the panel - or at a view that stands nowhere - whose render `apply` applies.
        func change(at name: String = "panel", applying apply: () -> Void) -> PresentationChange {
            let change = Renderer.shared.change(at: [.named("root"), .named(name)])
            tree.changes.begin(Renderer.shared.takeChanges(), in: tree)
            apply()
            tree.changes.close()
            // A render ends by showing what it brought (`Pump.render`).
            tree.changes.answer()
            return change
        }

        func frame(at time: Double) {
            clock.time = time
            runtime.displayCycle.frame(now: time)
        }
    }

    /// A view a place is given to.
    private final class Placed: PlacedView {
        var placedFrame = Rect(x: 0, y: 0, width: 0, height: 0)
    }

    /// A view an entry fades.
    private final class Shown: FadingView {
        var isShown = true
        var opacity = 1.0
        func setShown(_ shown: Bool) {}
        func setOpacity(_ opacity: Double) { self.opacity = opacity }
        func setIgnoresInput(_ ignores: Bool) {}
    }

    override func setUp() async throws {
        _ = Renderer.shared.takeChanges()
    }

    /// A CHANGE WAITS FOR THE PLACES ITS PATCH MOVED, though they set out in the layout pass after it: the panel's
    /// line travels to where the next arrangement stands it, and the change is settled as it lands.
    func testAChangeWaitsForThePlacesItsPatchMoved() {
        let bench = Bench()

        let change = bench.change { bench.show(panel: 0.9, beside: nil) }
        XCTAssertNil(change.answered.settled, "its layout has not placed anything yet")
        bench.place("line", at: 40)
        bench.frame(at: 50)
        bench.frame(at: 100)
        XCTAssertNil(change.answered.settled, "the line is on its way")

        bench.frame(at: 250)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A CHANGE WAITS FOR THE ENTRY OF A VIEW ITS PATCH BROUGHT: the entry is told in the layout pass, as the view is
    /// given its first place.
    func testAChangeWaitsForTheEntryOfAViewItBrought() {
        let bench = Bench()
        let comes = Transition(enter: .opacity, exit: .identity)

        let change = bench.change {
            var root = HostPatch(id: .named("root"), type: .stack)
            var panel = HostPatch(id: .named("panel"), type: .stack)
            var coming = HostPatch(id: .named("coming"), type: .text)
            coming.properties = [.transition: comes.memberValue]
            panel.children = .arranged([HostPatch(id: .named("line"), type: .text), coming])
            root.children = .arranged([panel, HostPatch(id: .named("beside"), type: .text)])
            bench.tree.apply(root, complete: false)
        }
        bench.place("coming", at: 20, entering: true)
        XCTAssertTrue(bench.tree.describedMotions.isActive, "the entry is under way")
        bench.frame(at: 50)
        bench.frame(at: 100)
        XCTAssertNil(change.answered.settled, "the view is fading in")

        bench.frame(at: 400)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A CHANGE WAITS FOR THE EXIT OF A VIEW ITS PATCH DROPPED: the view is the application's no more at once, and
    /// the change is settled as its exit lands.
    func testAChangeWaitsForTheExitOfAViewItDropped() {
        let bench = Bench()
        bench.show(panel: nil, beside: nil, lines: ["line", "going"])

        let change = bench.change { bench.show(panel: nil, beside: nil, lines: ["line"]) }
        bench.frame(at: 50)
        bench.frame(at: 100)
        XCTAssertNil(change.answered.settled, "the view is fading out")

        bench.frame(at: 250)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// AN EXIT NOTHING DRAWS IS SAID: where the view holding it keeps no child that left, the change ends
    /// `.interrupted` - as where the budget of kept views cuts it short, or the same view comes back as it leaves.
    func testAnExitNotDrawnToItsEndIsInterrupted() {
        let unkept = Bench(keeps: false)
        unkept.show(panel: nil, beside: nil, lines: ["line", "going"])
        let refused = unkept.change { unkept.show(panel: nil, beside: nil, lines: ["line"]) }
        unkept.frame(at: 16)
        unkept.frame(at: 32)
        XCTAssertEqual(refused.answered.settled, .interrupted)

        let slow = Bench(motion: 3_000)
        slow.show(panel: nil, beside: nil, lines: ["line", "going"])
        let limited = slow.change { slow.show(panel: nil, beside: nil, lines: ["line"]) }
        slow.frame(at: 1_000)
        XCTAssertNil(limited.answered.settled, "kept, and fading")
        slow.frame(at: RetainedExits.timeLimit + 100)
        XCTAssertEqual(limited.answered.settled, .interrupted)

        let returning = Bench()
        returning.show(panel: nil, beside: nil, lines: ["line", "going"])
        let left = returning.change { returning.show(panel: nil, beside: nil, lines: ["line"]) }
        returning.frame(at: 50)
        returning.show(panel: nil, beside: nil, lines: ["line", "going"])
        returning.frame(at: 66)
        XCTAssertEqual(left.answered.settled, .interrupted, "the view came back before it had gone")
    }

    /// A CHANGE'S LAYOUT WINDOW ENDS WITH THE SECOND FRAME AFTER IT: a patch that reached the view and moved nothing
    /// is settled then, and holds the frame clock until then - while a change whose patch reached nothing under
    /// its view is settled at once.
    func testAChangesLayoutWindowEndsWithTheSecondFrame() {
        let bench = Bench()

        let change = bench.change { bench.show(panel: 0.9, beside: nil) }
        XCTAssertNil(change.answered.settled)
        XCTAssertTrue(bench.tree.changes.wantsFrames, "the frames go on for it")
        bench.frame(at: 16)
        XCTAssertNil(change.answered.settled, "one frame: a toolkit may lay out after it")
        bench.frame(at: 32)
        XCTAssertEqual(change.answered.settled, .settled)
        XCTAssertFalse(bench.tree.changes.wantsFrames)

        let beside = bench.change { bench.show(panel: nil, beside: 0.5) }
        XCTAssertEqual(beside.answered.settled, .settled, "nothing under its view was reached")
    }

    /// AN ARRANGEMENT IS ITS PATCH'S: what a later patch's layout pass moves is no part of an earlier change, and
    /// two changes whose patches wait for one pass both have what it moves.
    func testAnArrangementBelongsToThePatchesThatWaitedForIt() {
        let bench = Bench()
        let first = bench.change { bench.show(panel: 0.9, beside: nil) }
        bench.place("line", at: 0)
        bench.frame(at: 16)
        let second = bench.change { bench.show(panel: 0.8, beside: nil) }
        bench.place("line", at: 40)
        bench.frame(at: 32)
        XCTAssertEqual(first.answered.settled, .settled, "its own pass moved nothing; the later one is not its own")
        XCTAssertNil(second.answered.settled)
        bench.frame(at: 300)
        XCTAssertEqual(second.answered.settled, .settled)

        let third = bench.change { bench.show(panel: 0.7, beside: nil) }
        let fourth = bench.change { bench.show(panel: 0.6, beside: nil) }
        bench.place("line", at: 80)
        bench.frame(at: 316)
        bench.frame(at: 332)
        XCTAssertNil(third.answered.settled, "one pass placed what both patches said")
        XCTAssertNil(fourth.answered.settled)
        bench.frame(at: 600)
        XCTAssertEqual(third.answered.settled, .settled)
        XCTAssertEqual(fourth.answered.settled, .settled)
    }

    /// A CHANGE WAITS FOR WHAT ITS RENDER STARTED UNDER ITS VIEW, AND FOR NOTHING ELSE: applied once the patch is,
    /// settled as the panel's own movement rests - while a movement beside the panel is still under way.
    func testAChangeWaitsForWhatItsRenderStartedUnderItsView() {
        let bench = Bench()

        let change = bench.change { bench.show(panel: 0, over: 200, beside: 0, besideOver: 600) }
        XCTAssertEqual(change.answered.applied, true)
        bench.frame(at: 100)
        XCTAssertEqual(bench.tree.changes.waitingCount, 1, "its movement is under way")

        bench.frame(at: 200)
        XCTAssertEqual(bench.tree.changes.waitingCount, 0)
        XCTAssertEqual(change.answered.settled, .settled)
        XCTAssertTrue(bench.tree.describedMotions.isActive, "the movement beside it goes on, and was never waited for")
    }

    /// THE CORE AND THE HOST LAYER TOGETHER: a change an application makes through its handle is carried by the next
    /// render, waits for the movement its write started, and is answered as that rests - and one that writes
    /// nothing still gets its turn, and is settled at once.
    func testAnApplicationsChangeIsAnsweredAsItsMovementRests() throws {
        panelShown.wrappedValue = true
        FadingApplication.register()
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in
            let view = NoView()
            view.animatesProperties = true
            return view
        }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()

        let fading = try fadingPanel.presentationChange { panelShown.wrappedValue = false }
        runtime.pump.turn()
        XCTAssertEqual(fading.answered.applied, true)
        XCTAssertEqual(runtime.tree.changes.waitingCount, 1, "the fade is under way")

        for time in [125.0, 250] {
            clock.time = time
            runtime.displayCycle.frame(now: time)
        }
        XCTAssertEqual(fading.answered.settled, .settled)

        let idle = try fadingPanel.presentationChange {}
        runtime.pump.turn()
        XCTAssertEqual(idle.answered.settled, .settled, "a change that wrote nothing is carried all the same")
    }

    /// A runtime showing the sliding application, both its states at rest at nought, on a clock wound by hand.
    private func sliding() -> (runtime: HostRuntime, frame: (Double) -> Void) {
        panelShift.projectedValue.land(0)
        besideShift.projectedValue.land(0)
        SlidingApplication.register()
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, { time in
            clock.time = time
            runtime.pump.turn()
            runtime.displayCycle.frame(now: time)
        })
    }

    /// A CHANGE WAITS FOR THE RUN OF A STATE ITS WRITES SENT, where that state is shown under its view - the run is
    /// born in the core's cycle, before the render that carries the change - and for no run of a state shown
    /// only beside it.
    func testAChangeWaitsForTheRunOfAStateItSent() throws {
        let (runtime, frame) = sliding()

        let change = try slidingPanel.presentationChange {
            panelShift.wrappedValue = 100
            besideShift.wrappedValue = 100
        }
        frame(0)
        XCTAssertEqual(change.answered.applied, true)
        frame(100)
        XCTAssertNil(change.answered.settled, "its state is on its way")

        frame(250)
        XCTAssertEqual(change.answered.settled, .settled)
        XCTAssertTrue(runtime.animator.isMoving, "the state beside the view travels on, and was never waited for")
    }

    /// A RUN STOPPED, OR SENT ELSEWHERE BY A LATER WRITE, ENDS THE CHANGE SAYING SO; and a write that sends a state
    /// where it stands starts nothing, and is settled once the change's window is over.
    func testARunStoppedOrSentElsewhereEndsTheChangeSayingSo() throws {
        let (_, frame) = sliding()

        let stopped = try slidingPanel.presentationChange { panelShift.wrappedValue = 100 }
        frame(0)
        frame(100)
        try XCTUnwrap(panelShift.projectedValue.motionChannel).stop()
        frame(116)
        XCTAssertEqual(stopped.answered.settled, .interrupted)

        let superseded = try slidingPanel.presentationChange { panelShift.wrappedValue = 200 }
        frame(200)
        frame(216)
        panelShift.wrappedValue = 0
        frame(232)
        XCTAssertEqual(superseded.answered.settled, .interrupted)

        frame(600)
        let still = try slidingPanel.presentationChange { panelShift.wrappedValue = 0 }
        frame(616)
        frame(632)
        frame(648)
        XCTAssertEqual(still.answered.settled, .settled, "there already: nothing set out")
    }

    /// A CHANGE THAT SENDS A LAYOUT'S PARAMETERS WAITS FOR THE LAYOUT'S REST: its views travel on after the
    /// parameters arrived, and the change is settled as the layout says it rests - once.
    func testAChangeWaitsForTheRestOfALayoutItsWritesMoved() async throws {
        let bench = LayoutBench()
        let phase = State(wrappedValue: 0.0)
        let handle = Control<Stack>()
        var rested = 0
        bench.laid {
            VStack {
                Layout([0, 1], parameters: phase.projectedValue) { Text("\($0)") } placements: { _, at in
                    (0..<2).map { Placement(Rect(x: (Double($0) - at) * 100, y: 0, width: 10, height: 10)) }
                }
                // A body that lags behind a place the parameters move, and settles onto it after they arrived.
                .layoutBodies(.followsLayout(response: .milliseconds(900)))
                .onSettled { _ in rested += 1 }
            }
            .control(handle)
            .motionLaw(.eased(.milliseconds(200)), for: phase.projectedValue)
            .node
        }

        let change = try handle.presentationChange { phase.wrappedValue = 2 }
        bench.frames(20)
        await bench.settle()
        XCTAssertEqual(bench.standing?.value, [2], "the parameters arrived")
        XCTAssertEqual(rested, 0, "its views are still on their way")
        XCTAssertNil(change.answered.settled)

        bench.frames(240)
        await bench.settle()
        XCTAssertEqual(rested, 1)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A CHANGE THAT STARTED NOTHING IS SETTLED AT ONCE, AND ONE AT NOTHING SHOWN IS NOT PRESENTED.
    func testAChangeThatStartedNothingIsSettledAtOnce() {
        let bench = Bench()

        let still = bench.change { bench.show(panel: nil, beside: 0, besideOver: 200) }
        XCTAssertEqual(still.answered.applied, true)
        XCTAssertEqual(still.answered.settled, .settled, "what moved was not under its view")

        let nowhere = bench.change(at: "absent") { bench.show(panel: 0, over: 200, beside: nil) }
        XCTAssertEqual(nowhere.answered.applied, false)
        XCTAssertEqual(nowhere.answered.settled, .notPresented)
    }

    /// A LATER WRITE THAT SENDS THE VIEW ELSEWHERE INTERRUPTS THE CHANGE, and the movement that write
    /// started is the later change's alone: it prolongs no wait of the first.
    func testALaterWriteInterruptsAndJoinsNothing() {
        let bench = Bench()
        let first = bench.change { bench.show(panel: 0, over: 200, beside: nil) }
        bench.frame(at: 100)

        let second = bench.change { bench.show(panel: 1, over: 200, beside: nil) }
        bench.frame(at: 116)
        XCTAssertEqual(first.answered.settled, .interrupted)
        XCTAssertEqual(bench.tree.changes.waitingCount, 1, "the later change waits for the movement it started")

        bench.frame(at: 300)
        XCTAssertEqual(second.answered.settled, .settled)
    }

    /// A VIEW THAT LEAVES WHILE ITS MOVEMENT IS UNDER WAY INTERRUPTS THE CHANGE.
    func testAViewThatLeavesInterruptsTheChange() {
        let bench = Bench()
        let change = bench.change { bench.show(panel: 0, over: 200, beside: nil) }
        bench.frame(at: 100)

        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([HostPatch(id: .named("beside"), type: .text)])
        bench.tree.apply(root, complete: false)
        bench.frame(at: 116)

        XCTAssertEqual(change.answered.settled, .interrupted)
    }

    /// A LAYOUT AT REST IS WAITED FOR NO LONGER: placed by one number of a state, it never moves as the change sends
    /// another number of that state, and the change is settled as that number arrives.
    func testAChangeWaitsForNoLayoutAnotherNumberOfItsStatePlaces() throws {
        let bench = LayoutBench()
        let table = State(wrappedValue: Table())
        let handle = Control<Stack>()
        bench.laid {
            VStack {
                Layout([0], parameters: table.projectedValue.turn) { Text("\($0)") } placements: { _, at in
                    [Placement(Rect(x: at * 10, y: 0, width: 10, height: 10))]
                }
                Text("zoomed").scale(table.projectedValue.zoom)
            }
            .control(handle)
            .motionLaw(.eased(.milliseconds(200)), for: table.projectedValue)
            .node
        }

        let change = try handle.presentationChange { table.wrappedValue.zoom = 2 }
        bench.frames(4)
        XCTAssertNil(change.answered.settled, "the zoom is on its way")
        bench.frames(60)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A CHANGE WAITS FOR A STATE AN ENGINE ANIMATES: no run of the host's tells of it, and the change is settled as
    /// the engine brings the state there - interrupted where a later write sends it elsewhere.
    func testAChangeWaitsForAStateAnEngineAnimates() throws {
        drivenShift.projectedValue.land(0)
        DrivenApplication.register()
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        func frames(_ count: Int) {
            // A display gives a frame only while the runtime holds the clock for it.
            for _ in 0..<count {
                runtime.pump.turn()
                clock.time += 16
                if clock.held { runtime.displayCycle.frame(now: clock.time) }
            }
        }
        frames(2)

        let change = try drivenPanel.presentationChange { drivenShift.wrappedValue = 300 }
        frames(5)
        XCTAssertNil(change.answered.settled, "the engine is on its way")
        frames(60)
        XCTAssertEqual(change.answered.settled, .settled)

        let taken = try drivenPanel.presentationChange { drivenShift.wrappedValue = 600 }
        frames(4)
        drivenShift.wrappedValue = 0
        frames(4)
        XCTAssertEqual(taken.answered.settled, .interrupted, "sent elsewhere")
    }

    /// A CHANGE'S WAITER FINDS ITS LAST READING TAKEN, as a movement's does: the change is answered once the frame its
    /// movement lands on is shown and read.
    func testAChangesWaiterFindsItsLastReadingTaken() throws {
        panelShown.wrappedValue = true
        defer { heardOpacity = { _ in } }
        ReadFadingApplication.register()
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in
            let view = NoView()
            view.animatesProperties = true
            return view
        }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()

        let fading = try readPanel.presentationChange { panelShown.wrappedValue = false }
        var answeredAtTheLast: PresentationResult??
        heardOpacity = { read in if read == 0 { answeredAtTheLast = .some(fading.answered.settled) } }
        runtime.pump.turn()
        for time in stride(from: 16.0, through: 256, by: 16) {
            clock.time = time
            runtime.displayCycle.frame(now: time)
        }
        XCTAssertEqual(fading.answered.settled, .settled)
        XCTAssertEqual(answeredAtTheLast, .some(nil), "the change was answered before its last reading was taken")
    }

    /// AN ENGINE STOPPED BETWEEN FRAMES ENDS A CHANGE'S WAIT: the stop takes the display's frames away with it, and the
    /// change is answered all the same.
    func testAChangeHearsAnEngineStoppedBetweenFrames() throws {
        drivenShift.projectedValue.land(0)
        DrivenApplication.register()
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        // The frames a display gives: those the runtime holds the clock for, and no other.
        func display(atMost count: Int) {
            for _ in 0..<count {
                guard clock.held else { break }
                clock.time += 16
                runtime.displayCycle.frame(now: clock.time)
            }
        }
        display(atMost: 10)

        let change = try drivenPanel.presentationChange { drivenShift.wrappedValue = 300 }
        runtime.pump.turn()
        display(atMost: 5)
        XCTAssertNil(change.answered.settled, "the engine is on its way")

        try drivenShift.projectedValue.motionChannel?.stop()
        runtime.pump.turn()
        display(atMost: 60)
        XCTAssertEqual(change.answered.settled, .interrupted, "stopped where it stood")
    }

    /// AN ENGINE STOPPED AT ITS DESTINATION, NEVER FINISHED, INTERRUPTS THE CHANGE that waits for it: put there and
    /// waiting, it ends by the stop alone.
    func testAChangeHearsAnEngineStoppedAtItsUnfinishedDestination() throws {
        let bench = LayoutBench()
        let x = State(wrappedValue: 0.0)
        let panel = Control<Stack>()
        bench.mounted {
            VStack {
                Text("Moving").translationX(x.projectedValue)
            }
            .engine(animating: x.projectedValue) { _, motion in
                motion.update(value: motion.destination, velocity: 0)
                return .wait
            }
            .control(panel)
            .node
        }

        let runtime = try XCTUnwrap(bench.runtime)
        let change = try panel.presentationChange { x.wrappedValue = 50 }
        runtime.pump.turn()
        bench.displayed(atMost: 10)

        XCTAssertEqual(change.answered.applied, true)
        XCTAssertNil(change.answered.settled, "the engine never finished")
        let channel = try XCTUnwrap(x.projectedValue.motionChannel)
        try channel.stop()
        runtime.pump.turn()
        bench.displayed(atMost: 10)

        XCTAssertEqual(change.answered.settled, .interrupted,
                       "stopped at its unfinished destination")
    }

    /// A CHANGE WHOSE STATE HAS NO CHANNEL YET TAKES THE FIRST RUN OF A NUMBER IT SENT, and none of another number, whose end is
    /// nothing to it: it would wait for that one for ever.
    func testAChangeTakesTheLaterRunOfItsOwnNumberAlone() {
        for own in [false, true] {
            let bench = Bench()
            let state = Int32(1_000_001)
            var patch = HostPatch(id: .named("panel"), type: .stack)
            patch.driven = .replace([
                .translationY: HostStateAttachment(state: state, direction: .out, door: .animated, laneKind: .number, lane: 1),
            ])
            bench.panel.apply(patch)
            let change = Renderer.shared.change(at: [.named("root"), .named("panel")], writing: [state: 0b10])
            let lanes = [own ? 1 : 0]

            bench.tree.changes.begin(Renderer.shared.takeChanges(), in: bench.tree)
            bench.tree.changes.heard(.born, of: 1, lanes: lanes, of: state)
            bench.tree.changes.close()
            for time in [16.0, 32, 48] { bench.frame(at: time) }
            XCTAssertEqual(change.answered.settled, own ? nil : .settled, "own: \(own)")

            bench.tree.changes.heard(.ended(.reached), of: 1, lanes: lanes, of: state)
            for time in [64.0, 80] { bench.frame(at: time) }
            XCTAssertEqual(change.answered.settled, .settled, "own: \(own)")
            XCTAssertEqual(bench.tree.changes.waitingCount, 0)
        }
    }

    /// A RUN OF TWO NUMBERS CUT SHORT ENDS THE CHANGE OF THE NUMBER TAKEN OUT OF IT, and goes on for the change of the other:
    /// two plain writes of one turn travel together, whoever made each.
    func testARunCutShortEndsTheChangeOfTheNumberTakenAlone() throws {
        for own in [false, true] {
            let table = State(wrappedValue: Table())
            let panel = Control<Stack>()
            let clock = WoundClock()
            Renderer.shared.setApplication(OneWindowApplication {
                VStack {
                    Text("panel").translationX(table.projectedValue.turn).scaleX(table.projectedValue.zoom)
                }
                .control(panel)
                .motionLaw(.eased(.milliseconds(200), curve: .linear), for: table.projectedValue)
            })
            let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
            runtime.connectWindow()
            runtime.pump.turn()
            func frame(_ time: Double) {
                runtime.pump.turn()
                clock.time = time
                runtime.displayCycle.frame(now: time)
            }

            frame(0)
            table.wrappedValue.turn = 100
            let change = try panel.presentationChange { table.wrappedValue.zoom = 2 }
            frame(16)
            frame(32)
            XCTAssertNil(change.answered.settled)

            if own { table.wrappedValue.zoom = 3 } else { table.wrappedValue.turn = 200 }
            frame(48)
            frame(64)
            XCTAssertEqual(change.answered.settled, own ? .interrupted : nil, "own: \(own)")
            frame(400)
            frame(416)
            XCTAssertEqual(change.answered.settled, own ? .interrupted : .settled, "own: \(own)")
        }
    }

    /// A CHANGE WAITS FOR A STATE CONVERTED FROM THE ONE IT SENT, shown under its view in its place.
    func testAChangeWaitsForAStateConvertedFromTheOneItSent() throws {
        let part = State(wrappedValue: 0.0)
        let panel = Control<Stack>()
        let clock = WoundClock()
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Text("panel").translationX(part.projectedValue.convert({ $0 * 100 }, back: { $0 / 100 }))
            }
            .control(panel)
            .motionLaw(.eased(.milliseconds(200), curve: .linear), for: part.projectedValue)
        })
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        func frame(_ time: Double) {
            runtime.pump.turn()
            clock.time = time
            runtime.displayCycle.frame(now: time)
        }

        frame(0)
        let change = try panel.presentationChange { part.wrappedValue = 1 }
        for time in [16.0, 32, 48, 100] { frame(time) }
        XCTAssertNil(change.answered.settled, "the line is on its way")
        for time in [400.0, 416, 2_000, 2_016] { frame(time) }
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A CHANGE THAT MOVED NOTHING TAKES NO LATER MOVEMENT of the state it wrote: that one is the change's that made it.
    func testAnAppliedEqualWriteTakesNoLaterRun() throws {
        let (runtime, frame) = sliding()

        let first = try slidingPanel.presentationChange {
            panelShift.wrappedValue = 0
        }
        runtime.pump.turn()
        XCTAssertEqual(first.answered.applied, true)

        let second = try slidingPanel.presentationChange {
            panelShift.wrappedValue = 100
        }
        frame(16)
        frame(32)
        frame(48)

        XCTAssertNil(second.answered.settled)
        XCTAssertEqual(first.answered.settled, .settled,
                       "the later movement belongs to the later change")

        frame(300)
        XCTAssertEqual(second.answered.settled, .settled)
    }

    /// AN APPLICATION THAT ENDS ANSWERS EVERY CHANGE IT MADE, applied or not, and none crosses into the next one: nobody is left
    /// to show or to rest anything.
    func testEndingAnApplicationAnswersItsOutstandingChanges() throws {
        let (runtime, frame) = sliding()
        let renderer = Renderer.shared

        let applied = try slidingPanel.presentationChange {
            panelShift.wrappedValue = 100
        }
        frame(0)
        XCTAssertEqual(applied.answered.applied, true)
        XCTAssertNil(applied.answered.settled)

        let queued = try slidingPanel.presentationChange {
            panelShift.wrappedValue = 200
        }
        XCTAssertNil(queued.answered.applied)

        // The order of TestWindow.beginClose and ToolkitlessDriver.close.
        _ = renderer.clearApplication(expected: renderer.applicationRegistration)
        runtime.tree.root?.leave()

        XCTAssertEqual(applied.answered.applied, true)
        XCTAssertEqual(applied.answered.settled, .notPresented,
                       "the host went before the movement ended")
        XCTAssertEqual(queued.answered.applied, false)
        XCTAssertEqual(queued.answered.settled, .notPresented)
        XCTAssertTrue(renderer.takeChanges().isEmpty,
                      "no change crosses into the next application")
    }

    /// A MOVEMENT STARTED AFTER A CHANGE, IN ITS OWN TURN, IS NO PART OF IT: a write or a command that sends its number on
    /// before the host heard of either interrupts the change, which waits for nobody else's movement.
    func testAMovementOfTheSameTurnStartedLaterIsNoPartOfAChange() throws {
        for commanded in [true, false] {
            let (runtime, frame) = sliding()
            frame(0)
            let change = try slidingPanel.presentationChange { panelShift.wrappedValue = 100 }
            if commanded {
                _ = try XCTUnwrap(panelShift.projectedValue.motionChannel).move(to: 500, .eased(.seconds(600), curve: .linear))
            } else {
                panelShift.wrappedValue = 500
            }
            for time in [16.0, 32, 48, 64] { frame(time) }
            XCTAssertTrue(runtime.animator.isMoving)
            XCTAssertEqual(change.answered.settled, .interrupted, "commanded: \(commanded)")
        }
    }

    /// A CHANGE THAT TAKES AWAY THE VIEW ITS OWN NUMBER MOVES IS INTERRUPTED BY NOBODY: a panel's content closed, its offset
    /// put back in the same change.
    func testAChangeThatTakesAwayWhatItMovedIsNotInterruptedByItself() throws {
        let (open, offset, panel) = (State(wrappedValue: true), State(wrappedValue: 80.0), Control<Stack>())
        let clock = WoundClock()
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                if open.wrappedValue { Text("content").translationX(offset.projectedValue) }
                Text("panel")
            }
            .control(panel)
            .motionLaw(.eased(.milliseconds(200), curve: .linear), for: offset.projectedValue)
        })
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        func frame(_ time: Double) {
            runtime.pump.turn()
            clock.time = time
            runtime.displayCycle.frame(now: time)
        }

        frame(0)
        let closing = try panel.presentationChange {
            open.wrappedValue = false
            offset.wrappedValue = 0
        }
        for time in [16.0, 32, 48, 300, 316] { frame(time) }
        XCTAssertEqual(closing.answered.settled, .settled)
    }

    /// A CONVERSION A CHANGE'S WRITES HAVE BUILT ANEW SENDS THE CONVERTED STATE FOR THE CHANGE, whether it writes the source too or
    /// the value its arithmetic holds alone: what is waited for is where it goes then.
    func testAConversionBuiltAnewByTheChangeIsItsOwn() throws {
        for both in [true, false] {
            let (part, scale, panel) = (State(wrappedValue: both ? 0.0 : 1.0), State(wrappedValue: 100.0), Control<Stack>())
            let clock = WoundClock()
            Renderer.shared.setApplication(OneWindowApplication {
                let across = scale.wrappedValue
                VStack { Text("panel").translationX(part.projectedValue.convert { $0 * across }) }
                    .control(panel)
                    .motionLaw(.eased(.milliseconds(200), curve: .linear), for: part.projectedValue)
            })
            let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
            runtime.connectWindow()
            func frame(_ time: Double) {
                runtime.pump.turn()
                clock.time = time
                runtime.displayCycle.frame(now: time)
            }

            frame(0)
            let change = try panel.presentationChange {
                if both { part.wrappedValue = 1 }
                scale.wrappedValue = 300
            }
            for time in [16.0, 32, 48, 64] { frame(time) }
            XCTAssertTrue(runtime.animator.isMoving)
            XCTAssertNil(change.answered.settled, "on its way to where the new scale puts it, both: \(both)")
            for time in [400.0, 416, 432, 1_000, 1_016] { frame(time) }
            XCTAssertEqual(change.answered.settled, .settled)
        }
    }

    /// WHAT A HANDLER THE RENDER FOUND SENDS ON IS SENT ON, whether the view shows the number or one converted from it: the change
    /// that sent it first is interrupted alike.
    func testAHandlerOfTheRenderSendsANumberOnConvertedOrNot() throws {
        for converted in [false, true] {
            let (shift, open, panel) = (State(wrappedValue: 0.0), State(wrappedValue: true), Control<Stack>())
            let clock = WoundClock()
            Renderer.shared.setApplication(OneWindowApplication {
                VStack {
                    Text("panel").translationX(converted ? shift.projectedValue.convert { $0 } : shift.projectedValue)
                }
                .control(panel)
                .onChanged(open.wrappedValue) { shift.wrappedValue = 500 }
                .motionLaw(.eased(.milliseconds(200), curve: .linear), for: shift.projectedValue)
            })
            let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
            runtime.connectWindow()
            func frame(_ time: Double) {
                runtime.pump.turn()
                clock.time = time
                runtime.displayCycle.frame(now: time)
            }

            frame(0)
            let change = try panel.presentationChange {
                shift.wrappedValue = 100
                open.wrappedValue = false
            }
            for time in [16.0, 32, 48, 400, 416, 432, 900, 916] { frame(time) }
            XCTAssertEqual(change.answered.settled, .interrupted, "converted: \(converted)")
        }
    }

    /// A NUMBER PUT IN PLACE AT ONCE IS WAITED FOR NO MORE, though its run was yet to come: a movement somebody else starts right
    /// after is theirs.
    func testANumberThatLandsAtOnceTakesNoLaterRun() throws {
        let (scale, panel) = (State(wrappedValue: 100.0), Control<Stack>())
        let part = State(wrappedValue: 1.0)
        let clock = WoundClock()
        Renderer.shared.setApplication(OneWindowApplication {
            let across = scale.wrappedValue
            let shown = part.projectedValue.convert { $0 * across }
            VStack { Text("panel").translationX(shown) }
                .control(panel)
                .motionLaw(.none, for: shown)
        })
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        runtime.displayCycle.frame(now: 0)

        let change = try panel.presentationChange { scale.wrappedValue = 300 }
        // The render sends it, and the cycle after takes it there.
        runtime.pump.turn()
        clock.time = 16
        runtime.displayCycle.frame(now: 16)
        let state = try XCTUnwrap(runtime.tree.root?.first(type: .text)?.driven[.translationX]?.state)
        XCTAssertEqual(runtime.stateChannels.standing(state)?.value, [300], "there at once")
        runtime.tree.changes.heard(.born, of: 77, lanes: [0], of: state)
        for time in [32.0, 48, 64] {
            clock.time = time
            runtime.displayCycle.frame(now: time)
        }
        XCTAssertEqual(change.answered.settled, .settled)
        runtime.tree.changes.heard(.ended(.stopped), of: 77, lanes: [0], of: state)
    }


    /// A CHANNEL THAT OPENS WITH THE CHANGE'S OWN PATCH LANDS NOTHING THE RENDER IS STILL TO SEND: a button let out of its disabled
    /// look goes on to where the change's new scale puts it, and the change waits for it.
    func testAChannelOpeningWithThePatchLeavesTheRunToComeToTheChange() throws {
        let (locked, scale, panel) = (State(wrappedValue: true), State(wrappedValue: 1.0), Control<Stack>())
        let part = State(wrappedValue: 1.0)
        let clock = WoundClock()
        Renderer.shared.setApplication(OneWindowApplication {
            let across = scale.wrappedValue
            let shown = part.projectedValue.convert { $0 * across }
            VStack {
                Button("Go").scale(shown)
                    .isEnabled(!locked.wrappedValue)
                    .controlState(.disabled) { $0.scale(0.5) }
            }
            .control(panel)
            .motionLaw(.eased(.milliseconds(4_000), curve: .linear), for: shown)
        })
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        func frame(_ time: Double) {
            runtime.pump.turn()
            clock.time = time
            runtime.displayCycle.frame(now: time)
        }

        frame(0)
        let change = try panel.presentationChange {
            locked.wrappedValue = false
            scale.wrappedValue = 3
        }
        for time in [16.0, 32, 48, 64, 2_000] { frame(time) }
        XCTAssertTrue(runtime.animator.isMoving)
        XCTAssertNil(change.answered.settled, "the button is on its way to where the new scale puts it")
        for time in [5_000.0, 5_016, 5_032] { frame(time) }
        XCTAssertEqual(change.answered.settled, .settled)
    }


    /// A PRESENTATION THAT ENDS WHILE ITS APPLICATION GOES ON - an activity Android makes again - ANSWERS WHAT IT CARRIED: its
    /// changes interrupted, its movements detached, nobody left waiting on a runtime that runs no more.
    func testAPresentationThatEndsAnswersWhatItCarried() throws {
        let (runtime, frame) = sliding()
        frame(0)
        let movement = try XCTUnwrap(besideShift.projectedValue.motionChannel).move(to: 50, .eased(.seconds(4), curve: .linear))
        let change = try slidingPanel.presentationChange { panelShift.wrappedValue = 100 }
        frame(16)
        XCTAssertEqual(change.answered.applied, true)
        XCTAssertNil(change.answered.settled)
        XCTAssertNil(movement.resultSoFar)

        let registration = Renderer.shared.applicationRegistration
        runtime.endPresentation()

        XCTAssertEqual(Renderer.shared.applicationRegistration, registration, "the application goes on")
        XCTAssertEqual(change.answered.settled, .interrupted, "what presented the change is gone")
        XCTAssertEqual(movement.resultSoFar, .detached, "and the channel its movement ran on")
    }

    /// AN APPLICATION THAT ENDS CLOSES THE CHANNELS OF ITS STATES: a movement under way is answered, and a handle kept past it
    /// commands nothing.
    func testEndingAnApplicationClosesItsMotionChannels() throws {
        let (runtime, frame) = sliding()
        frame(0)
        let channel = try XCTUnwrap(panelShift.projectedValue.motionChannel)
        let movement = try channel.move(
            to: 100, .eased(.seconds(4), curve: .linear))
        frame(16)
        XCTAssertNil(movement.resultSoFar)

        let renderer = Renderer.shared
        _ = renderer.clearApplication(expected: renderer.applicationRegistration)
        runtime.tree.root?.leave()

        XCTAssertEqual(movement.resultSoFar, .detached,
                       "the application ended with a movement unanswered")
        XCTAssertNil(panelShift.projectedValue.motionChannel,
                     "the last consumer left")
        XCTAssertEqual(try channel.move(to: 200).resultSoFar,
                       .notStarted(.noConsumer),
                       "a handle outlived its application")
        XCTAssertEqual(panelShift.wrappedValue, 100)
    }

    /// A LAYOUT ASKED AT ANY MOMENT IS TOLD OF THE CHANGE THAT SENT ITS NUMBER: made, its patch being applied, and waiting.
    func testALayoutAskedAsThePatchIsAppliedKnowsTheChange() {
        let bench = Bench()
        let state = Int32(1_000_001)
        var patch = HostPatch(id: .named("panel"), type: .stack)
        patch.driven = .replace([
            .translationY: HostStateAttachment(state: state, direction: .out, door: .animated, laneKind: .number, lane: 1),
        ])
        bench.panel.apply(patch)
        _ = Renderer.shared.change(at: [.named("root"), .named("panel")], writing: [state: 0b10])
        let changes = bench.tree.changes

        XCTAssertEqual(changes.watches(of: state).map(\.coming), [Lanes([1])], "made")
        changes.begin(Renderer.shared.takeChanges(), in: bench.tree)
        XCTAssertEqual(changes.watches(of: state).map(\.coming), [Lanes([1])], "as its patch is applied")
        changes.close()
        XCTAssertEqual(changes.watches(of: state).map(\.coming), [Lanes([1])], "and waiting")
    }

    /// A CHANGE A NEW PRESENTATION'S FIRST RENDER CARRIES IS MADE AT A VIEW THAT COMES WITH IT: an activity made again as a handler
    /// goes on shows the change, and answers it.
    func testAChangeInAFirstRenderFindsItsView() throws {
        let (shift, panel, clock) = (State(wrappedValue: 0.0), Control<Stack>(), WoundClock())
        Renderer.shared.setApplication(OneWindowApplication {
            VStack { Text("panel").translationX(shift.projectedValue) }
                .control(panel)
                .motionLaw(.eased(.milliseconds(200), curve: .linear), for: shift.projectedValue)
        })
        func runtime() -> HostRuntime {
            let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
            runtime.connectWindow()
            return runtime
        }
        let before = runtime()
        before.pump.turn()
        before.endPresentation()

        let change = try panel.presentationChange { shift.wrappedValue = 100 }
        let after = runtime()
        for time in [16.0, 32, 48, 400, 416, 432] {
            clock.time = time
            after.pump.turn()
            after.displayCycle.frame(now: time)
        }
        XCTAssertEqual(change.answered.applied, true)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A CHANNEL THAT CLOSED CARRIES NOTHING TO THE NEXT: the commands it had yet to cross ended with it.
    func testAnotherRegistrationReplaysNoDetachedCommand() throws {
        let (first, frame) = sliding()
        frame(0)
        let channel = try XCTUnwrap(
            panelShift.projectedValue.motionChannel)

        let out = try channel.move(to: 100, .none)
        let back = try channel.move(
            to: 0, .eased(.seconds(4), curve: .linear))

        let renderer = Renderer.shared
        _ = renderer.clearApplication(
            expected: renderer.applicationRegistration)
        first.endPresentation()

        XCTAssertEqual(out.resultSoFar, .detached)
        XCTAssertEqual(back.resultSoFar, .detached)
        XCTAssertEqual(panelShift.wrappedValue, 0)

        SlidingApplication.register()
        let second = HostRuntime.still()
        second.connectWindow()
        second.pump.turn()

        XCTAssertFalse(second.stateChannels.isActive,
                       "the new channel replayed the old commands")
        XCTAssertEqual(
            second.stateChannels.standing(panelShift.number)?.value,
            [0])
    }
}

/// A state of two numbers: one places a layout, one scales a line beside it.
private struct Table: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Table, Double>] { [\.turn, \.zoom] }
}

/// A state an engine of the application's animates, and the handle on the panel showing it.
@MainActor private let drivenShift = State(wrappedValue: 0.0)
@MainActor private let drivenPanel = Control<Stack>()

/// A panel whose line an engine moves ten points a frame.
private struct Driven: View {
    var body: some View {
        VStack { Text("panel").translationX(drivenShift.projectedValue) }
            .engine(animating: drivenShift.projectedValue) { _, motion in
                let next = min(motion.value + 10, motion.destination)
                guard next < motion.destination else {
                    motion.finish()
                    return .wait
                }
                motion.update(value: next, velocity: 600)
                return .again
            }
            .control(drivenPanel)
    }
}

private struct DrivenApplication: Application {
    var body: some Scene { WindowGroup { Driven() } }
}

/// The handle on a panel whose opacity is read, and who hears each reading.
@MainActor private let readPanel = Control<Stack>()
@MainActor private var heardOpacity: (Double) -> Void = { _ in }

private struct ReadFading: View {
    var body: some View {
        VStack { Text("panel") }
            .opacity(panelShown.wrappedValue ? 1 : 0)
            .motionLaw(.eased(.milliseconds(200), curve: .linear))
            .samples(\.opacity) { heardOpacity($0) }
            .control(readPanel)
    }
}

private struct ReadFadingApplication: Application {
    var body: some Scene { WindowGroup { ReadFading() } }
}
