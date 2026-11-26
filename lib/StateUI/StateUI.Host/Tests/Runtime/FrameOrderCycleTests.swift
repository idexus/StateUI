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

    private func mounted() -> (runtime: HostRuntime, model: Model) {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let model = Model()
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
        clock.time += 13
        runtime.pump.turn()
        runtime.displayCycle.frame(now: clock.time)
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
        let (runtime, model) = mounted()
        model.said.removeAll()

        model.level = 1
        var (frames, shade) = (0, 1.0)
        for _ in 0..<14 {
            let before = model.said.count
            frame(runtime)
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
            Rectangle()
                .opacity(model.$shade)
                .motionLaw(.none, for: model.$shade)
                // The shade is worked out of where the level has got to on this frame, and stands at once.
                .engine(following: model.$level.journey, priority: OrderPage.observerPriority) { _ in
                    guard let sample = model.$level.journey.sample else { return }
                    model.said.append(Said(what: .engine, value: sample.value))
                    let next = 1 - sample.value / 2
                    if model.shade != next { model.shade = next }
                }
                .samples(\.opacity) { model.said.append(Said(what: .readShade, value: $0)) }
                .id("shade")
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
