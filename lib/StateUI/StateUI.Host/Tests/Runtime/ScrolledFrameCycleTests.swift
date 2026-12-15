// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A display frame the user scrolls on is one cycle, whatever the scroll brings with it: a view made as it
/// crosses a line, a frame entered again from inside it - and what the scroller says after its move reads the move.
/// Design: docs/design/host/runtime.md#one-frame
@MainActor
final class ScrolledFrameCycleTests: XCTestCase {
    private final class Presenting: RuntimeToolkit, ViewFrameReporter {
        var onRendered: (() -> Void)?
        func presentRendered(touchedChrome: Bool) { onRendered?() }
        var report: (() -> Void)?
        func reportFrame() { report?() }
        var onFrame: (() -> Void)?
        func presentFrame(movedChrome: Bool) { onFrame?() }
        var onAct: ((HostActCall) -> Void)?
        func perform(_ call: HostActCall) { onAct?(call) }
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    private let clock = WoundClock()
    private let toolkit = Presenting()

    /// The scroller under the user's hand, kept as its host's view keeps it: the frames know it weakly.
    private var scroller: Scrolling?

    /// The page mounted with the chosen input: a moving scroller, or a hand on a layout item.
    private func mounted(_ saying: Scrolling.Saying) throws -> (runtime: HostRuntime, model: Model) {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let model = Model()
        model.saying = saying
        held = model
        Renderer.shared.setApplication(ScrolledApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        frame(runtime)
        guard saying != .drags else { return (runtime, model) }
        let strip = try XCTUnwrap(runtime.tree.root?.first(id: .named("strip")))
        let scroller = Scrolling(strip, in: runtime, saying: saying)
        runtime.frames.serve(scroller, order: 1)
        self.scroller = scroller
        return (runtime, model)
    }

    /// A display frame, 16 ms after the last, with the turns the loop takes around it; what ran in the display's
    /// own callback.
    @discardableResult
    private func frame(_ runtime: HostRuntime) -> Int {
        clock.time += 13
        runtime.pump.turn()
        let before = held.going
        runtime.displayCycle.frame(now: clock.time)
        let ran = held.going - before
        clock.time += 3
        runtime.pump.turn()
        return ran
    }

    private func slowFrame() throws -> (runtime: HostRuntime, model: Model, runs: Int) {
        let (runtime, model) = try mounted(.readsMotion)
        clock.time = 60
        model.progress = 1
        runtime.pump.turn()
        model.readAt.removeAll()
        let before = model.going
        clock.time = 120
        runtime.displayCycle.frame(now: 100)
        XCTAssertEqual(model.scrolled.y, 10)
        XCTAssertEqual(model.readProgress, 1, "the frame presented the end of the unrelated movement")
        return (runtime, model, model.going - before)
    }

    /// A READING SHARES THE DISPLAY'S INSTANT WITH THE ENGINES, including a round the scroll render asks for.
    func testAReadingOnASlowFrameSharesTheEnginesInstant() throws {
        let (_, model, runs) = try slowFrame()
        XCTAssertEqual(model.readAt, [.milliseconds(100)])
        XCTAssertEqual(runs, 1)
    }

    /// A MOVEMENT BEGUN IN A LATE ROUND reports its landing to its writer on the very next display frame.
    func testAWriterMountedOnASlowFrameHearsItsNextFramesLanding() throws {
        let (runtime, model, _) = try slowFrame()
        XCTAssertEqual(model.landings, [0])
        XCTAssertEqual(model.target, 1, "the sampler started the movement")
        runtime.displayCycle.frame(now: 116)
        XCTAssertEqual(model.$target.channelSample?.value, 1)
        XCTAssertEqual(model.landings, [0, 1])
    }

    /// A VIEW MADE AS THE SCROLL CROSSES A LINE COSTS THE FRAME NO SECOND CYCLE: its engine runs in a round of the
    /// frame, and one going on of its own has run once.
    func testAViewMadeByTheScrollCostsTheFrameNoSecondCycle() throws {
        let (runtime, model) = try mounted(.moves)

        for _ in 0..<5 {
            XCTAssertEqual(frame(runtime), 1, "an engine going on ran again in the display's callback")
        }
        XCTAssertGreaterThan(model.late, 0, "the view the scroll made has its engine run")
    }

    /// A FRAME ENTERED AGAIN FROM INSIDE ITS OWN HEARING IS STILL ONE CYCLE.
    func testAFrameEnteredAgainIsStillOneCycle() throws {
        let (runtime, _) = try mounted(.entersAgain)

        for _ in 0..<3 {
            XCTAssertEqual(frame(runtime), 1, "an engine going on ran again in the display's callback")
        }
    }

    /// A FRAME ENTERED AGAIN AT A LATER INSTANT, from inside its own hearing, IS THAT FRAME STILL: one presentation
    /// comes of the two, so one cycle works it out, at the instant the frame began.
    func testALaterTickEnteredFromInsideAFrameIsThatFrame() throws {
        let (runtime, _) = try mounted(.entersLater)

        for _ in 0..<3 {
            XCTAssertEqual(frame(runtime), 1, "an engine going on ran again in the display's callback")
        }
    }

    /// A PRESS LIT AS THE FRAME PACES THE HAND joins the inputs of its single cycle.
    func testAPressLitInsideAFrameCostsItNoSecondCycle() throws {
        let (runtime, model) = try mounted(.moves)
        let pad = try XCTUnwrap(runtime.tree.root?.first(id: .named("pad")))

        frame(runtime)
        _ = pad.buttonPress.step(.began, over: true, waits: true, at: clock.time - 1000)
        runtime.framedHands.opened(pad)
        XCTAssertEqual(frame(runtime), 1, "an engine going on ran again in the display's callback")
        XCTAssertEqual(model.presses, 1, "the press was lit on that frame")
    }

    /// THE FRAME'S INSTANT STANDS WHILE IT IS WORKED OUT: a round a render of the frame asks for runs at the time
    /// the frame began, though the clock has moved on - no animation takes a second step in it.
    func testARoundOfAFrameRunsAtTheFramesInstant() throws {
        let (runtime, model) = try mounted(.moves)
        clock.creep = 0.25

        for _ in 0..<5 {
            model.instants.removeAll()
            clock.time += 13
            runtime.pump.turn()
            runtime.displayCycle.frame(now: clock.time)
            XCTAssertEqual(Set(model.instants).count, 1, "two instants in one display callback: \(model.instants)")
            clock.time += 3
            runtime.pump.turn()
        }
        XCTAssertGreaterThan(model.late, 0, "the view the scroll made ran in a round")
    }

    /// A CHANGE HANDLER OF THE SCROLL READS WHAT THE FRAME'S ENGINES MADE OF IT: the render that finds the change
    /// waits for the frame's cycle.
    func testAChangeHandlerOfTheScrollReadsTheFramesEngines() throws {
        let (runtime, model) = try mounted(.moves)

        frame(runtime)
        frame(runtime)
        XCTAssertEqual(model.seen, [10, 20], "the handler read the engine's result of the frame before")
    }

    /// WHAT THE SCROLLER SAYS AFTER ITS MOVE READS THE MOVE: a rest said on the frame of the move finds the state
    /// where the user put it.
    func testARestSaidAfterAMoveReadsTheMove() throws {
        let (runtime, model) = try mounted(.movesAndRests)

        frame(runtime)
        frame(runtime)
        XCTAssertEqual(model.rested, [10, 20], "the rest's handler read the offset before the move")
    }
}

extension ScrolledFrameCycleTests {
    /// A SCROLL THAT MOUNTS A WRITER presents once, after the render's round runs the new engine.
    /// A layout pass the render triggers reports its width, which the application reads after presentation.
    func testAScrollAndTheWriterItMountsPresentOneFrame() throws {
        let (runtime, model) = try mounted(.readsMotion)
        let measured = try XCTUnwrap(runtime.tree.root?.first(id: .named("measured")))
        toolkit.report = {
            guard let width = measured.number(VisualElementContract.width.token) else { return XCTFail("no declared width") }
            measured.reportFrame([0, 0, width, 40, 0, 0, 0, 0], in: runtime)
        }
        runtime.frames.follow(toolkit, of: measured, reads: measured.readsOwnFrame)
        XCTAssertTrue(runtime.frames.reportLaidOut())
        XCTAssertEqual(model.readWidth, 100)
        toolkit.onRendered = {
            runtime.frames.laidOut()
            XCTAssertTrue(runtime.frames.reportLaidOut())
        }
        var targets: [Double] = []
        toolkit.onFrame = {
            targets.append(model.target)
            XCTAssertEqual(model.readWidth, 100, "the new width is read after the frame is shown")
        }

        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)

        XCTAssertEqual(model.scrolled.y, 10)
        XCTAssertEqual(model.landings, [0], "the scroll mounted the sampler and its round ran")
        XCTAssertEqual(targets, [1], "one presentation after the sampler wrote")
        XCTAssertEqual(model.readWidth, 110)
    }

    /// A DRAG THAT CHANGES A LAYOUT'S DESCRIPTION presents the held item and the new place of its neighbor together.
    func testAHandMoveAndTheLayoutItChangesPresentOneFrame() throws {
        let (runtime, model) = try mounted(.drags)
        let layout = try XCTUnwrap(runtime.tree.root?.first(type: .placementLayout))
        let tile = try XCTUnwrap(layout.children.first?.children.first)
        layout.reportFrame([0, 0, 300, 200, 0, 0, 0, 0], in: runtime)
        frame(runtime)
        tile.hear(.hand(.began, moved: .zero, velocity: nil, point: Point(x: 10, y: 10)), in: runtime)
        frame(runtime)
        tile.hear(.hand(.changed, moved: Point(x: 30, y: 0), velocity: nil), in: runtime)
        XCTAssertEqual(model.draggedTo, 0, "the handler waits for the display's callback")
        var places: [[Double]] = []
        toolkit.onFrame = { places.append(layout.programPlaces.map(\.bounds.x)) }

        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)

        XCTAssertEqual(model.draggedTo, 40, "the frame delivered the hand's move to the handler")
        XCTAssertEqual(places, [[30, 140]], "one presentation of both places")
    }

    /// A PRESS AND A SCROLL HEARD ON ONE FRAME are worked out before its change handler reads an engine that
    /// copies the offset on every frame.
    func testAPressAndAScrollShareTheEnginesResultWithTheChangeHandler() throws {
        let (runtime, model) = try mounted(.movesWithPress)
        let pad = try XCTUnwrap(runtime.tree.root?.first(id: .named("pad")))
        _ = pad.buttonPress.step(.began, over: true, waits: true, at: clock.time - 1000)
        runtime.framedHands.opened(pad)

        XCTAssertEqual(frame(runtime), 1)
        XCTAssertEqual(model.presses, 1)
        XCTAssertEqual(model.scrolled.y, 10)
        XCTAssertEqual(model.seen, [10], "the handler reads the mirror of this frame's scroll")
    }

    /// A TICK HEARD INSIDE ANOTHER LEAVES ROOM FOR THE TOOLKIT'S LAYOUT after that presentation. The next
    /// displayed frame closes the change's window.
    func testATickHeardInsideAFrameLeavesTheChangeItsLayoutWindow() throws {
        let (runtime, model) = try mounted(.entersLater)
        let change = try model.pad.presentationChange { model.opacity = 0.5 }
        runtime.pump.turn()
        XCTAssertEqual(change.answered.applied, .applied)
        XCTAssertNil(change.answered.settled)

        XCTAssertEqual(frame(runtime), 1)
        XCTAssertEqual(model.scrolled.y, 10)
        XCTAssertNil(change.answered.settled, "the first presentation still awaits its layout")
        XCTAssertEqual(frame(runtime), 1)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// AN ACT AN INPUT HANDLER AWAITS AFTER WRITING A VIEW'S STATE reads the presentation of that write.
    func testAnActRequestedWhileTheFrameHearsReadsTheHandlersChange() throws {
        let (runtime, model) = try mounted(.samplesAtRest)
        let pad = try XCTUnwrap(runtime.tree.root?.first(id: .named("pad")))
        (pad.native as? NoView)?.frame = [0, 0, 100, 40, 0, 0, 0, 0]
        var answered: [Double] = []
        toolkit.onAct = { call in
            guard call.act == .presentationSample, let completion = call.completion else { return }
            guard let sample = try? runtime.tree.element(for: call).presentationSample else {
                runtime.core.fail(completion, reason: "the pad stands nowhere")
                return
            }
            answered.append(sample.opacity)
            runtime.core.reply(completion, with: [sample.memberValue])
        }

        frame(runtime)
        XCTAssertEqual(model.scrolled.y, 10)
        XCTAssertEqual(model.opacity, 0.5)
        XCTAssertEqual(answered, [0.5], "the host answers the act on the changed view")
    }

    /// AN ACT ISSUED BETWEEN TWO FRAMES WAITS FOR NO TICK: what the frame before left for its next presentation
    /// is shown with the act's own turn, so the act is performed though the display never ticks again.
    func testAnActIssuedBetweenFramesWaitsForNoTick() throws {
        let (runtime, _) = try mounted(.samplesAtRest)
        let ask = try XCTUnwrap(runtime.tree.root?.first(id: .named("ask")))
        let pad = try XCTUnwrap(runtime.tree.root?.first(id: .named("pad")))
        (pad.native as? NoView)?.frame = [0, 0, 100, 40, 0, 0, 0, 0]
        var answered = 0
        toolkit.onAct = { call in
            guard call.act == .presentationSample, let completion = call.completion else { return }
            answered += 1
            if let sample = try? runtime.tree.element(for: call).presentationSample {
                runtime.core.reply(completion, with: [sample.memberValue])
            }
            // The toolkit lays out once more after the frame's walk: its reading belongs to the next presentation.
            runtime.displayCycle.readLayoutWhenShown()
        }

        frame(runtime)
        XCTAssertEqual(answered, 1, "the frame's own act")
        scroller = nil

        ask.send(.clicked, [], in: runtime)
        XCTAssertEqual(answered, 2, "the act waits for a display tick that may never come")
    }
}

/// A scroller the user moves ten points on every display frame, as its host's view says it.
@MainActor
private final class Scrolling: FramedScroller {
    enum Saying {
        case moves, movesAndRests, entersAgain, entersLater, movesWithPress, samplesAtRest, readsMotion, drags
    }

    weak var element: MountedElement?
    weak var runtime: HostRuntime?
    private let saying: Saying
    private var down = 0.0
    private var entered = false
    var wantsFrames = true

    init(_ element: MountedElement, in runtime: HostRuntime, saying: Saying) {
        self.element = element
        self.runtime = runtime
        self.saying = saying
    }

    func frame(now: Double) {
        guard let element, let runtime, !entered else { return }
        if saying == .entersAgain || saying == .entersLater {
            entered = true
            runtime.displayCycle.frame(now: saying == .entersLater ? now + 16 : now)
            entered = false
        }
        let from = Point(x: 0, y: down)
        down += 10
        element.reportScrolled(from: from, to: Point(x: 0, y: down), in: runtime)
        if saying == .movesAndRests || saying == .samplesAtRest { element.send(.scrollStopped, [], in: runtime) }
    }
}

@MainActor
private final class Model {
    var saying: Scrolling.Saying = .moves
    let pad = Control<Button>()
    @State var opacity = 1.0
    @State var scrolled = Point(x: 0, y: 0)
    @State var tick = 0.0
    @State var draggedTo = 0.0
    @State var progress = 0.0
    @State var target = 0.0
    var readProgress = 0.0
    var readWidth = 0.0
    var readAt: [Duration] = []
    var landings: [Double] = []

    /// How often the engine going on ran, how often the one the scroll made did, and where each rest found the
    /// offset.
    var going = 0
    var late = 0
    var rested: [Double] = []

    /// How often the pad was lit, the instant each engine's run was told, and what an engine made of the offset
    /// with what a change handler of the offset read of it.
    var presses = 0
    var instants: [Double] = []
    var mirror = 0.0
    var seen: [Double] = []
}

@MainActor private var held = Model()

private struct ScrolledApplication: Application {
    var body: some Scene { WindowGroup { ScrolledPage() } }
}

private struct ScrolledPage: View {
    var body: some View {
        let model = held

        VStack {
            if model.saying == .drags {
                let neighbor = 100 + model.draggedTo
                PlacementLayout([0, 1]) { _ in
                    Rectangle().interaction(.drag(.horizontal))
                } placements: { _ in
                    [0.0, neighbor].map { Placement(Rect(x: $0, y: 0, width: 40, height: 40)) }
                }
                .layoutBodies(.none)
                .onItemDragUpdated { drag in
                    if drag.phase == .changed { model.draggedTo = drag.at.x }
                }
            }
            if model.saying == .readsMotion {
                Rectangle().translationX(model.$progress)
                    .motionLaw(.eased(.milliseconds(40), curve: .linear), for: model.$progress)
                    .samples(\.translationX) { shown in
                    model.readProgress = shown
                    if let sample = model.$progress.channelSample { model.readAt.append(sample.time) }
                }
                Rectangle().translationX(model.$target)
                    .motionLaw(.eased(.milliseconds(10), curve: .linear), for: model.$target)
                    .width(100 + model.scrolled.y)
                    .samples(\.layoutFrame.width) { model.readWidth = $0 }
                    .id("measured")
                if model.scrolled.y > 0 { LandingSampler() }
            }
            let strip = ScrollView { Text("lines") }.scrollOffset(model.$scrolled)
            if model.saying == .samplesAtRest {
                strip.onScrollStopped(policy: .ignoreWhileRunning) {
                    model.opacity = 0.5
                    _ = try await model.pad.presentationSample()
                }.id("strip")
            } else {
                strip.onScrollStopped { model.rested.append(model.scrolled.y) }.id("strip")
            }
            Text("going").engine(tracking: model.$tick) { cycle in
                model.going += 1
                model.instants.append(cycle.nowSeconds)
                if model.saying == .movesWithPress { model.mirror = model.scrolled.y }
                return .again
            }
            if model.saying != .movesWithPress {
                Text("mirror").engine(following: model.$scrolled) { _ in model.mirror = model.scrolled.y }
            }
            Button("pad").onPressed { model.presses += 1 }
                .opacity(model.opacity).motionLaw(.none).control(model.pad).id("pad")
            Button("ask", policy: .ignoreWhileRunning) { _ = try await model.pad.presentationSample() }
                .id("ask")
            // A view the scroll makes as it crosses a line.
            if model.scrolled.y > 25 {
                Text("late").engine(following: model.$tick) { cycle in
                    model.late += 1
                    model.instants.append(cycle.nowSeconds)
                }
            }
        }
        .onChanged(model.scrolled.y) { model.seen.append(model.mirror) }
    }
}

private struct LandingSampler: View {
    var body: some View {
        let model = held
        Text("target").engine(sampling: model.$target) { _, target in
            model.landings.append(target.value)
            if target.destination == 0 { model.target = 1 }
            return .wait
        }
    }
}
