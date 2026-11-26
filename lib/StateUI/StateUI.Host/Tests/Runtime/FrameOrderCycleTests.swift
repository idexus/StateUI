// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// The order of one frame, through the real display cycle: the animator's sample, the engine that works a second
/// value out of it, the presentation carrying both, and then the readings of what was shown. The producer here is
/// the host's own animator and the observer an engine following the journey.
@MainActor
final class FrameOrderCycleTests: XCTestCase {
    private final class Presenting: HostPresenter {
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func focus(_ element: MountedElement) {}
    }

    private let clock = WoundClock()
    private let presenter = Presenting()
    private let hand = Hand()

    private func mounted(sampling: Bool = true, with extra: Extra? = nil) -> (runtime: HostRuntime, model: Model) {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let model = Model()
        model.sampling = sampling
        model.extra = extra
        held = model
        Renderer.shared.setApplication(OrderApplication())
        let hand = hand
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { element in
            SayingView(element, to: model, hand: hand)
        }, log: { _ in })
        runtime.presenter = presenter
        runtime.connectWindow()
        frame(runtime)
        turnBetweenFrames(runtime)
        return (runtime, model)
    }

    /// A display frame, 16 ms after the last, with the turn the loop takes before it.
    private func frame(_ runtime: HostRuntime) {
        turnBeforeFrame(runtime)
        runtime.displayCycle.frame(now: clock.time)
    }

    /// The turn the loop takes as a frame comes due: what a handler wrote since is worked out in it.
    private func turnBeforeFrame(_ runtime: HostRuntime) {
        clock.time += 13
        runtime.pump.turn()
    }

    /// The turn the platform's loop takes after a frame, before the display's next.
    private func turnBetweenFrames(_ runtime: HostRuntime) {
        clock.time += 3
        runtime.pump.turn()
    }

    /// ON EACH FRAME OF A MOVEMENT THE ENGINE RUNS ON THAT FRAME'S SAMPLE, ITS RESULT IS PRESENTED ONCE WITH THE
    /// VALUE IT WAS WORKED OUT OF, AND THE READINGS COME AFTER: the shade the frame shows is the shade of the level
    /// the same frame shows, never of the frame before. And the frame is the display's: what its channels answer
    /// the engine's write asks for no cycle, so a turn before the next frame works nothing out.
    func testAFramesEngineRunsBeforeItIsPresentedAndItsReadingsAfter() throws {
        // The engine handed its samples, and the one following the journey and reading the sample itself.
        for sampling in [true, false] { try frameOrder(sampling: sampling) }
    }

    private func frameOrder(sampling: Bool) throws {
        let (runtime, model) = mounted(sampling: sampling)
        model.said.removeAll()

        model.level = 1
        var (frames, shade) = (0, 1.0)
        for _ in 0..<14 {
            turnBeforeFrame(runtime)
            let before = model.said.count
            runtime.displayCycle.frame(now: clock.time)
            let said = Array(model.said[before...])
            XCTAssertFalse(HostBoundary.cyclesAsked, "the frame left a cycle asked for: \(said)")

            turnBetweenFrames(runtime)
            XCTAssertEqual(
                Array(model.said[before...]), said, "a turn between two frames worked a frame out")
            guard let ran = said.lastIndex(where: { $0.what == .engine }) else { continue }
            XCTAssertEqual(said.filter { $0.what == .engine }.count, 1, "the engine ran more than once: \(said)")

            frames += 1
            let level = said[ran].value
            let shows = said.indices.filter { $0 > ran && said[$0].what == .presentedLevel }
            XCTAssertEqual(shows.count, 1, "the level is presented once after the engine: \(said)")
            var shownAt = try XCTUnwrap(shows.first)
            XCTAssertEqual(said[shownAt].value, level, accuracy: 1e-12, "the engine ran on the sample this frame shows")

            // A shade that changed is presented on the frame its level is, after the engine worked it out.
            if abs(1 - level / 2 - shade) > 1e-12 {
                let shown = try XCTUnwrap(said.lastIndex { $0.what == .presentedShade }, "the shade was not presented: \(said)")
                XCTAssertEqual(said[shown].value, 1 - level / 2, accuracy: 1e-12, "its result is in the same frame")
                XCTAssertLessThan(ran, shown, "the engine ran before the frame was presented")
                shade = said[shown].value
                shownAt = max(shownAt, shown)
            }

            // The second engine samples what the first wrote, in the same frame, and its result is in the same
            // presentation.
            if let echoed = said.lastIndex(where: { $0.what == .engineEcho }) {
                XCTAssertGreaterThan(echoed, ran, "the sampler ran after what it samples was written")
                XCTAssertEqual(said[echoed].value, shade, accuracy: 1e-12, "on this frame's shade: \(said)")
                let shown = try XCTUnwrap(said.lastIndex { $0.what == .presentedEcho }, "the echo was not presented")
                XCTAssertEqual(said[shown].value, shade, accuracy: 1e-12)
                shownAt = max(shownAt, shown)
            }

            for reading in said.indices where said[reading].what == .readLevel || said[reading].what == .readShade {
                XCTAssertGreaterThan(reading, shownAt, "a reading came before its frame was shown: \(said)")
            }
            // A reading is told when what it reads changed, so one never told stands where the page began.
            XCTAssertEqual(model.said.last { $0.what == .readLevel }?.value ?? 0, level, accuracy: 1e-12)
            XCTAssertEqual(model.said.last { $0.what == .readShade }?.value ?? 1, shade, accuracy: 1e-12)
        }

        XCTAssertGreaterThan(frames, 5, "the frames of the way: \(frames)")
        XCTAssertEqual(model.said.last { $0.what == .readShade }?.value, 0.5, "the last reading is of the last frame")
    }

    /// A READING OF WHAT THE HAND SET IS AN INPUT OF ITS TURN: the toolkit shows the thumb already, so the reading
    /// is told as the hand is heard; the state it writes runs the engine following it in the same turn, the
    /// engine's result is presented, and the reading of that result comes last. Nothing is left for a frame.
    func testAReadingOfTheHandsChangeIsAnInputOfItsTurn() throws {
        let (runtime, model) = mounted()
        let own = try XCTUnwrap(runtime.tree.root?.first(id: .manual("own")))
        model.said.removeAll()

        hand.value = 0.7
        own.reportUserChange(.value, .valueChanged, .number(0.7), in: runtime)

        XCTAssertEqual(model.said, [
            Said(what: .readOwn, value: 0.7), Said(what: .engineHeard, value: 0.7),
            Said(what: .presentedTint, value: 0.35), Said(what: .readTint, value: 0.35),
        ])
        XCTAssertFalse(HostBoundary.cyclesAsked, "the turn left a cycle asked for")

        let said = model.said
        frame(runtime)
        turnBetweenFrames(runtime)
        XCTAssertEqual(model.said, said, "the display's next frame worked it out again")
    }
}

extension FrameOrderCycleTests {
    /// The frames of the level's way with `extra` on the page: what each display frame said, a turn taken
    /// between two frames having worked nothing out.
    private func framesOfTheWay(with extra: Extra) -> (model: Model, frames: [[Said]]) {
        let (runtime, model) = mounted(with: extra)
        model.said.removeAll()
        model.level = 1
        var frames: [[Said]] = []
        for _ in 0..<12 {
            turnBeforeFrame(runtime)
            let before = model.said.count
            runtime.displayCycle.frame(now: clock.time)
            frames.append(Array(model.said[before...]))
            turnBetweenFrames(runtime)
            XCTAssertEqual(model.said.count, before + frames.last!.count, "a turn between two frames worked a frame out")
        }
        return (model, frames)
    }

    /// AN ENGINE THE ONLY CONSUMER OF A STATE'S CHANNEL IS HANDED ITS SAMPLES: the host carries the channel for it
    /// alone, says its first word as the view stands - the engine runs once, where the state stands - and the
    /// engine follows the state when it is written.
    func testAnEngineAloneOnAChannelIsHandedItsSamples() {
        let (runtime, model) = mounted()
        XCTAssertEqual(
            model.said.filter { $0.what == .engineAlone }.map(\.value), [3], "once, where the state stands")

        model.said.removeAll()
        model.alone = 5
        for _ in 0..<40 {
            frame(runtime)
            turnBetweenFrames(runtime)
        }
        let read = model.said.filter { $0.what == .engineAlone }.map(\.value)
        XCTAssertEqual(read.last, 5, "it followed the state to where it was sent: \(read)")
        XCTAssertFalse(HostBoundary.cyclesAsked)
    }

    /// AN ENGINE SAMPLING THE STATE IT WRITES IS NOT WOKEN BY ITS OWN WRITE: what the host answers that write is
    /// the sample it made itself, so it runs once for a sample another made and the frame is left asking nothing.
    func testAnEngineSamplingWhatItWritesIsNotWokenByItsOwnWrite() {
        let (runtime, model) = mounted(with: .ownWriter)
        let first = model.said.filter { $0.what == .ownWrite }.map(\.value)
        XCTAssertEqual(first, [0], "once, on the sample the channel opened with: \(first)")
        XCTAssertFalse(HostBoundary.cyclesAsked, "its own write left a cycle asked for")

        model.said.removeAll()
        for _ in 0..<3 {
            frame(runtime)
            turnBetweenFrames(runtime)
        }
        XCTAssertEqual(model.said.filter { $0.what == .ownWrite }.count, 0, "and nothing since: \(model.said)")
        XCTAssertEqual(model.loop, 1, "it wrote once")
    }

    /// A SCROLLER THE USER MOVES ON A DISPLAY FRAME COSTS THAT FRAME ONE CYCLE: an engine going on of its own
    /// runs once in the display's callback, the user's report worked out in the frame's own cycle.
    func testAUsersScrollOnAFrameRunsAnEngineGoingOnOnce() throws {
        let (runtime, model) = mounted(with: .scrolled)
        let strip = try XCTUnwrap(runtime.tree.root?.first(id: .manual("strip")))
        let scroller = MovingScroller(strip, in: runtime)
        defer { withExtendedLifetime(scroller) {} }
        runtime.frames.serve(scroller, order: 1)

        for _ in 0..<4 {
            turnBeforeFrame(runtime)
            let before = model.said.count
            runtime.displayCycle.frame(now: clock.time)
            let said = Array(model.said[before...])
            XCTAssertEqual(said.filter { $0.what == .going }.count, 1, "once in a display's callback: \(said)")
            turnBetweenFrames(runtime)
        }
        XCTAssertGreaterThan(model.scrolled.y, 0, "the state took the user's scroll")
    }

    /// AN ENGINE SAMPLING TWO STATES IS HANDED ONE PAIR A FRAME where one of them is what another engine works out
    /// of the other: it waits for the host's answer to that engine's write, and is handed both of the frame.
    func testAnEngineSamplingAnEnginesResultIsHandedOnePairAFrame() {
        let (model, frames) = framesOfTheWay(with: .pair)

        let moving = frames.filter { $0.contains { $0.what == .engine } }.dropFirst()
        XCTAssertGreaterThan(moving.count, 5)
        for said in moving {
            let pairs = said.filter { $0.what == .pairLevel }
            XCTAssertEqual(pairs.count, 1, "one pair a frame: \(said)")
            let level = said.last { $0.what == .pairLevel }?.value ?? .nan
            XCTAssertEqual(said.last { $0.what == .pairMirror }?.value ?? .nan, level * 10, accuracy: 1e-9, "of one frame")
        }
        XCTAssertEqual(model.mirror, 10)
    }

    /// AN ENGINE GOING ON OF ITS OWN RUNS ONCE A FRAME, whatever rounds the frame settled in beside it.
    func testAnEngineGoingOnRunsOnceAFrameBesideTheChain() {
        let (_, frames) = framesOfTheWay(with: .going)

        XCTAssertTrue(frames.contains { $0.contains { $0.what == .engineEcho } }, "the chain settled beside it")
        for said in frames {
            XCTAssertEqual(said.filter { $0.what == .going }.count, 1, "once a frame: \(said)")
        }
    }

    /// AN ANIMATOR AT REST WHOSE DESTINATION ANOTHER ENGINE WRITES ON A FRAME runs in that frame's round, once,
    /// told how long it has been: it sees this frame's destination, and nothing is left asking.
    func testAnAnimatorAtRestHandedADestinationByAnEngineRunsInThatFrame() {
        let (model, frames) = framesOfTheWay(with: .chased)

        let written = frames.filter { $0.contains { $0.what == .animatorElapsed } }
        XCTAssertGreaterThan(written.count, 5)
        for said in written {
            let runs = said.filter { $0.what == .animatorElapsed }.map(\.value)
            XCTAssertEqual(runs.count, 1, "once a frame: \(said)")
            XCTAssertGreaterThan(runs[0], 0, "told the time since it last ran")
            let level = said.last { $0.what == .engine }?.value
            XCTAssertEqual(said.last { $0.what == .animatorDestination }?.value, level, "this frame's destination")
        }
        XCTAssertFalse(HostBoundary.cyclesAsked)
        XCTAssertEqual(model.chased, 1)
    }

    /// AN ANIMATOR GOING ON runs once a frame, on the frame's own time, though another engine writes its
    /// destination on every one: it reads that destination on its next frame, takes no step twice, and nothing
    /// is left asking.
    func testAnAnimatorGoingOnRunsOnceAFrameThoughItsDestinationIsWritten() {
        let (_, frames) = framesOfTheWay(with: .chasing)

        let moving = frames.filter { $0.contains { $0.what == .engine } }
        XCTAssertGreaterThan(moving.count, 5)
        for said in moving.dropFirst() {
            let runs = said.filter { $0.what == .animatorElapsed }.map(\.value)
            XCTAssertEqual(runs, [16], "one run, of the frame's sixteen milliseconds: \(said)")
        }
        XCTAssertFalse(HostBoundary.cyclesAsked)
    }

    /// A STATE PUT WHERE IT IS GOING AS IT SETS OUT HAS ITS LANDING SAID: the channel answers the place it was put
    /// at, so an engine sampling the state is handed where it stands and not where it stood.
    func testAStatePutWhereItIsGoingFromRestIsSampledThere() {
        let (runtime, model) = mounted(with: .snapped)
        XCTAssertEqual(model.said.filter { $0.what == .snapValue }.map(\.value), [0], "at rest, as mounted")
        model.said.removeAll()

        model.snap = 10
        for _ in 0..<3 {
            frame(runtime)
            turnBetweenFrames(runtime)
        }
        let read = model.said.filter { $0.what == .snapValue }.map(\.value)
        XCTAssertEqual(read.last, 10, "the sampler was left where the state stood before it was put: \(read)")
        XCTAssertEqual(model.snap, 10)
    }

    /// TWO ENGINES THAT WRITE EACH OTHER FOR EVER ARE HELD TO A FRAME'S ROUNDS: the frame ends, it is said, and
    /// the rest waits for the next cycle.
    func testTwoEnginesWritingEachOtherAreHeldToAFramesRounds() {
        let (runtime, model) = mounted(with: .rivals)
        model.said.removeAll()

        model.ping = 1
        turnBeforeFrame(runtime)
        let first = model.said.filter { $0.what == .rival }.count
        XCTAssertGreaterThan(first, 2, "they woke one another within the turn")
        XCTAssertLessThanOrEqual(first, 2 * 9, "and were held to its rounds: \(first)")
        XCTAssertTrue(HostBoundary.cyclesAsked, "the rest waits")

        runtime.displayCycle.frame(now: clock.time)
        XCTAssertLessThanOrEqual(model.said.filter { $0.what == .rival }.count, first + 2 * 9)
    }
}

/// What else a test puts on the page.
private enum Extra {
    case going, chased, chasing, rivals, ownWriter, scrolled, pair, snapped
}

/// A scroller the user moves ten points on every display frame, as its host's view says it.
@MainActor
private final class MovingScroller: FramedScroller {
    weak var element: MountedElement?
    weak var runtime: HostRuntime?
    private var down = 0.0
    var wantsFrames = true

    init(_ element: MountedElement, in runtime: HostRuntime) {
        self.element = element
        self.runtime = runtime
    }

    func frame(now: Double) {
        guard let element, let runtime else { return }
        let from = Point(x: 0, y: down)
        down += 10
        element.reportScrolled(from: from, to: Point(x: 0, y: down), in: runtime)
    }
}

/// Where the user's hand left the thumb no state carries; nil until it moved it.
@MainActor
private final class Hand {
    var value: Double?
}

/// What was said on a frame, in the order it was said.
private struct Said: Equatable {
    enum What {
        case engine, presentedLevel, presentedShade, readLevel, readShade
        case readOwn, engineHeard, presentedTint, readTint
        case engineEcho, presentedEcho, engineAlone
        case going, animatorElapsed, animatorDestination, rival, ownWrite, pairLevel, pairMirror, snapValue
    }
    let what: What
    let value: Double
}

/// A native half that says what a frame presents of the two values.
@MainActor
private final class SayingView: NativeElement {
    weak var element: MountedElement?
    weak var model: Model?
    let hand: Hand
    let presentsView = true

    init(_ element: MountedElement, to model: Model, hand: Hand) {
        self.element = element
        self.model = model
        self.hand = hand
    }

    func measured(width: Double?, height: Double?) -> HostChildMeasured { HostChildMeasured(size: .zero, firstBaseline: nil) }
    func standingValue(_ property: Prop) -> HostValue? {
        guard property == .value, element?.id == .manual("own"), let moved = hand.value else { return nil }
        return .number(moved)
    }
    func animates(_ property: Prop) -> Bool { false }
    func applied(changed: Set<Prop>, wasDescribed: Bool) {}
    func deactivate() {}
    func arrangeChildren() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func configureLayoutMotion() {}

    func presentFrame(_ changed: Set<Prop>) {
        guard let element, let model else { return }
        if element.id == .manual("thumb"), changed.contains(.value), let level = element.number(.value) {
            model.said.append(Said(what: .presentedLevel, value: level))
        }
        if element.id == .manual("shade"), changed.contains(.opacity), let shade = element.number(.opacity) {
            model.said.append(Said(what: .presentedShade, value: shade))
        }
        if element.id == .manual("tint"), changed.contains(.opacity), let tint = element.number(.opacity) {
            model.said.append(Said(what: .presentedTint, value: tint))
        }
        if element.id == .manual("echo"), changed.contains(.opacity), let echo = element.number(.opacity) {
            model.said.append(Said(what: .presentedEcho, value: echo))
        }
    }
}

/// The level a slider shows, the shade an engine works out of where the level has got to, what a reading heard of a
/// thumb the hand moved with the tint an engine works out of it, and what was said.
@MainActor
private final class Model {
    @State var level = 0.0
    @State var shade = 1.0
    @State var heard = 0.4
    @State var tint = 0.2
    @State var echo = 1.0
    @State var alone = 3.0

    @State(animatedBy: .engine) var chased = 0.0
    @State var ping = 0.0
    @State var pong = 0.0
    @State var tick = 0.0
    @State var loop = 0.0
    @State var mirror = 0.0
    @State var scrolled = Point(x: 0, y: 0)
    @State var snap = 0.0

    /// Whether the engine observing the level is handed its sample, or follows the journey and reads it.
    var sampling = true

    /// What else the page holds.
    var extra: Extra?
    var said: [Said] = []
}

@MainActor private var held = Model()

private struct OrderApplication: Application {
    var body: some Scene { WindowGroup { OrderPage() } }
}

private struct OrderPage: View {
    /// Where the engine that observes the level comes in a cycle's order.
    static let observerPriority = 0.0

    var body: some View {
        let model = held

        VStack {
            Slider(model.$level)
                .motionLaw(.eased(.milliseconds(160), curve: .linear), for: model.$level)
                .samples(\.value) { model.said.append(Said(what: .readLevel, value: $0)) }
                .id("thumb")
            // The shade is worked out of where the level has got to on this frame, and stands at once.
            let shade = Rectangle().opacity(model.$shade).motionLaw(.none, for: model.$shade)
            let work: (Double) -> Void = { level in
                model.said.append(Said(what: .engine, value: level))
                let next = 1 - level / 2
                if model.shade != next { model.shade = next }
                if model.extra == .chased || model.extra == .chasing, model.chased != level { model.chased = level }
            }
            (model.sampling
                ? shade.engine(sampling: model.$level, priority: OrderPage.observerPriority) { _, level in
                    work(level.value)
                    return .wait
                }
                : shade.engine(following: model.$level.journey, priority: OrderPage.observerPriority) { _ in
                    if let sample = model.$level.journey.sample { work(sample.value) }
                })
                .samples(\.opacity) { model.said.append(Said(what: .readShade, value: $0)) }
                .id("shade")
            // A second engine, sampling what the first wrote.
            Rectangle()
                .opacity(model.$echo)
                .motionLaw(.none, for: model.$echo)
                .engine(sampling: model.$shade, priority: OrderPage.observerPriority + 1) { _, shade in
                    model.said.append(Said(what: .engineEcho, value: shade.value))
                    if model.echo != shade.value { model.echo = shade.value }
                    return .wait
                }
                .id("echo")
            // An engine the only consumer of its state's channel: no view shows the state.
            Text("alone").engine(sampling: model.$alone) { _, alone in
                model.said.append(Said(what: .engineAlone, value: alone.value))
                return .wait
            }
            if model.extra == .pair {
                // One engine works a second number out of the level; another samples both.
                Text("producer").motionLaw(.none, for: model.$mirror)
                    .engine(sampling: model.$level, priority: OrderPage.observerPriority) { _, level in
                        if model.mirror != level.value * 10 { model.mirror = level.value * 10 }
                        return .wait
                    }
                Text("observer")
                    .engine(sampling: model.$level, model.$mirror, priority: OrderPage.observerPriority + 1) { _, level, mirror in
                        model.said.append(Said(what: .pairLevel, value: level.value))
                        model.said.append(Said(what: .pairMirror, value: mirror.value))
                        return .wait
                    }
            }
            if model.extra == .ownWriter {
                // An engine that samples a state and writes that state, once.
                Text("loop").motionLaw(.none, for: model.$loop).engine(sampling: model.$loop) { _, loop in
                    model.said.append(Said(what: .ownWrite, value: loop.value))
                    if loop.value < 1 { model.loop = loop.value + 1 }
                    return .wait
                }
            }
            if model.extra == .scrolled {
                ScrollView { Text("lines") }.scrollOffset(model.$scrolled).id("strip")
            }
            if model.extra == .snapped {
                // One engine puts a state where it is going as the host says it set out, from rest; another
                // samples the state.
                Rectangle().translationX(model.$snap)
                    .motionLaw(.spring(response: .milliseconds(300), damping: 1), for: model.$snap)
                    .engine(sampling: model.$snap, priority: OrderPage.observerPriority) { _, snap in
                        if snap.destination == 10, snap.value == 0 { model.$snap.journey.snap(to: 10) }
                        return .wait
                    }
                Text("watch").engine(sampling: model.$snap, priority: OrderPage.observerPriority + 1) { _, snap in
                    model.said.append(Said(what: .snapValue, value: snap.value))
                    return .wait
                }
            }
            if model.extra == .going || model.extra == .scrolled {
                Text("going").engine(tracking: model.$tick) { _ in
                    model.said.append(Said(what: .going, value: 0))
                    return .again
                }
            }
            if model.extra == .chased || model.extra == .chasing {
                // An animator saying how long it was told has passed: it lands at once and waits, or goes half
                // the way and goes on.
                Rectangle().translationX(model.$chased).engine(animating: model.$chased) { cycle, motion in
                    model.said.append(Said(what: .animatorElapsed, value: cycle.elapsed))
                    model.said.append(Said(what: .animatorDestination, value: motion.destination))
                    guard model.extra == .chasing else {
                        motion.update(value: motion.destination, velocity: 0)
                        return .wait
                    }
                    motion.update(value: motion.value + (motion.destination - motion.value) / 2, velocity: 0)
                    return .again
                }
            }
            if model.extra == .rivals {
                Text("ping").engine(following: model.$ping) { _ in
                    model.said.append(Said(what: .rival, value: model.ping))
                    model.pong += 1
                }
                Text("pong").engine(following: model.$pong) { _ in
                    model.said.append(Said(what: .rival, value: model.pong))
                    model.ping += 1
                }
            }
            // A thumb no state carries: the reading of it writes the state the second engine follows.
            Slider(0.4)
                .samples(\.value) {
                    model.said.append(Said(what: .readOwn, value: $0))
                    if model.heard != $0 { model.heard = $0 }
                }
                .id("own")
            Rectangle()
                .opacity(model.$tint)
                .motionLaw(.none, for: model.$tint)
                .engine(following: model.$heard, priority: OrderPage.observerPriority) { _ in
                    model.said.append(Said(what: .engineHeard, value: model.heard))
                    let next = model.heard / 2
                    if model.tint != next { model.tint = next }
                }
                .samples(\.opacity) { model.said.append(Said(what: .readTint, value: $0)) }
                .id("tint")
        }
    }
}
