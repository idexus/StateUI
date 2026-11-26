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
    private final class Presenting: HostPresenter {
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func focus(_ element: MountedElement) {}
    }

    private let clock = WoundClock()
    private let presenter = Presenting()

    /// The scroller under the user's hand, kept as its host's view keeps it: the frames know it weakly.
    private var scroller: Scrolling?

    /// The page mounted, its scroller moved ten points on every display frame as `scroller` says it.
    private func mounted(_ saying: Scrolling.Saying) throws -> (runtime: HostRuntime, model: Model) {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let model = Model()
        held = model
        Renderer.shared.setApplication(ScrolledApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.presenter = presenter
        runtime.connectWindow()
        frame(runtime)
        let strip = try XCTUnwrap(runtime.tree.root?.first(id: .manual("strip")))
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

    /// A PRESS LIT AS THE FRAME PACES THE HAND TURNS THE PUMP INSIDE THE FRAME: the cycle that turn runs is the
    /// frame's own, and the frame's drain after it a round.
    func testAPressLitInsideAFrameCostsItNoSecondCycle() throws {
        let (runtime, model) = try mounted(.moves)
        let pad = try XCTUnwrap(runtime.tree.root?.first(id: .manual("pad")))

        frame(runtime)
        _ = pad.buttonPress.step(.began, over: true, waits: true, at: clock.time - 1000)
        runtime.handPace.opened(pad)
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

/// A scroller the user moves ten points on every display frame, as its host's view says it.
@MainActor
private final class Scrolling: FramedScroller {
    enum Saying {
        case moves, movesAndRests, entersAgain, entersLater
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
        if saying == .movesAndRests { element.send(.scrollStopped, [], in: runtime) }
    }
}

@MainActor
private final class Model {
    @State var scrolled = Point(x: 0, y: 0)
    @State var tick = 0.0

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
            ScrollView { Text("lines") }
                .scrollOffset(model.$scrolled)
                .onScrollStopped { model.rested.append(model.scrolled.y) }
                .id("strip")
            Text("going").engine(tracking: model.$tick) { cycle in
                model.going += 1
                model.instants.append(cycle.nowSeconds)
                return .again
            }
            Text("mirror").engine(following: model.$scrolled) { _ in model.mirror = model.scrolled.y }
            Button("pad").onPressed { model.presses += 1 }.id("pad")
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
