// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import StateUIFoundation
import XCTest

/// Two fingers over a layout a hand moves too, as every host hears them: the hand and the fingers move at once.
@MainActor
final class FingersHearingTests: XCTestCase {
    /// THE HAND AND TWO FINGERS MOVE AT ONCE: the fingers spread their axis while the hand - carried by their middle
    /// - goes on moving the run; let go, each rests on its target.
    func testTheHandAndTwoFingersMoveAtOnce() throws {
        let (runtime, clock) = running()
        let dial = try XCTUnwrap(runtime.tree.root?.first(type: .placementLayout))
        XCTAssertTrue(dial.hearing.contains(.hand))
        XCTAssertTrue(dial.hearing.contains(.pinches))
        XCTAssertFalse(dial.hearing.contains(.rotations), "no rotation asked for")

        dial.hear(.hand(.began, moved: .zero, velocity: nil), in: runtime)
        dial.hear(.hand(.changed, moved: Point(x: -40, y: 0), velocity: nil), in: runtime)
        frames(runtime, clock, until: 32)
        XCTAssertEqual(handed.last?.turn ?? 0, 0.4, accuracy: 0.001, "the hand moves the run")

        dial.hear(.pinch(.began, scale: 1, at: Point(x: 0.5, y: 0.5)), in: runtime)
        dial.hear(.pinch(.changed, scale: 2, at: Point(x: 0.5, y: 0.5)), in: runtime)
        dial.hear(.hand(.changed, moved: Point(x: -60, y: 0), velocity: nil), in: runtime)
        frames(runtime, clock, until: 64)
        XCTAssertEqual(handed.last?.zoom ?? 0, 2, accuracy: 0.001, "the fingers spread their axis")
        XCTAssertEqual(handed.last?.turn ?? 0, 1, accuracy: 0.001, "while the hand goes on")

        dial.hear(.pinch(.ended, scale: 1, at: Point(x: 0.5, y: 0.5)), in: runtime)
        dial.hear(.hand(.ended, moved: .zero, velocity: .zero), in: runtime)
        frames(runtime, clock, until: 1_000)
        XCTAssertEqual(handed.last?.turn ?? 0, 1, accuracy: 0.001)
        XCTAssertEqual(handed.last?.zoom ?? 0, 2, accuracy: 0.001)
    }

    /// A WHEEL TURNED AS A PINCH spreads the layout's magnification, and the frames let it go once the wheel stands
    /// still: the axis comes onto its target with no lift told.
    func testAWheelTurnedAsAPinchSpreadsTheMagnification() throws {
        let (runtime, clock) = running()
        let dial = try XCTUnwrap(runtime.tree.root?.first(type: .placementLayout))

        for _ in 0..<8 { dial.hear(.wheelPinch(scale: WheelPinch.notch, at: Point(x: 0.5, y: 0.5)), in: runtime) }
        frames(runtime, clock, until: 48)
        let zoom = handed.last?.zoom ?? 0
        XCTAssertGreaterThan(zoom, 2, "eight notches a tenth each: 2.14, past the largest target")
        XCTAssertLessThan(zoom, pow(WheelPinch.notch, 8), "giving less and less past it")

        frames(runtime, clock, until: 1_000)
        XCTAssertFalse(dial.wheelPinch.isOpen, "let go once still")
        XCTAssertEqual(handed.last?.zoom ?? 0, 2, accuracy: 0.001, "and resting on its target")
    }

    /// ⌥/ALT AND A DRAG ARE TWO FINGERS: the press and its mirror about the view's middle - going away from the
    /// middle, they spread the magnification - and the hand stays where it was; let go, the axis rests.
    func testAnAltDragIsTwoFingersMirroredAboutTheMiddle() throws {
        let (runtime, clock) = running()
        let dial = try XCTUnwrap(runtime.tree.root?.first(type: .placementLayout))
        XCTAssertTrue(dial.hearsMirroredFingers)

        let middle = Point(x: 150, y: 100)
        dial.hear(.mirrored(.began, at: Point(x: 250, y: 100), middle: middle), in: runtime)
        dial.hear(.mirrored(.changed, at: Point(x: 300, y: 100), middle: middle), in: runtime)
        frames(runtime, clock, until: 48)
        XCTAssertEqual(handed.last?.zoom ?? 0, 1.5, accuracy: 0.001, "half as far again from the middle")
        XCTAssertEqual(handed.last?.turn ?? 0, 0, accuracy: 0.001, "the hand stays")

        dial.hear(.mirrored(.ended, at: Point(x: 300, y: 100), middle: middle), in: runtime)
        frames(runtime, clock, until: 1_000)
        XCTAssertEqual(handed.last?.zoom ?? 0, 2, accuracy: 0.001, "onto the end nearer by the logarithm")
    }

    /// TWO FINGERS TURNING A MIRRORED LAYOUT TURN IT THE OTHER WAY: laid out right to left, the run's turn is drawn
    /// the other way round, so the fingers' turn reaches the arithmetic the other way too, and the views turn under
    /// them.
    func testTwoFingersTurningAMirroredLayoutTurnItTheOtherWay() throws {
        XCTAssertEqual(try turned(mirrors: true), -0.5, accuracy: 0.001)
    }

    /// Two fingers turning a layout that places as written turn it as they turn, whatever the direction.
    func testTwoFingersTurningALayoutAsWrittenTurnItAsTheyTurn() throws {
        XCTAssertEqual(try turned(mirrors: false), 0.5, accuracy: 0.001)
    }

    /// How far two fingers turning 45 degrees clockwise move a layout laid out right to left from where it stood.
    private func turned(mirrors: Bool) throws -> Double {
        let (runtime, clock) = running(TurnedApplication(mirrors: mirrors))
        let dial = try XCTUnwrap(runtime.tree.root?.first(type: .placementLayout))
        XCTAssertTrue(dial.hearing.contains(.rotations))
        XCTAssertEqual(dial.placementDirection, mirrors ? .rightToLeft : .leftToRight)

        dial.hear(.rotation(.began, degrees: 0), in: runtime)
        dial.hear(.rotation(.changed, degrees: 45), in: runtime)
        frames(runtime, clock, until: 48)
        return (handed.last?.zoom ?? 0) - Dial().zoom
    }

    /// Display frames until `end`, sixteen milliseconds apart, the clock standing at each.
    private func frames(_ runtime: HostRuntime, _ clock: FingersClock, until end: Double) {
        while clock.time < end {
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
        }
    }

    private func running(_ application: some Application = FingersApplication()) -> (HostRuntime, FingersClock) {
        handed = []
        Renderer.shared.setApplication(application)
        let clock = FingersClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        try? XCTUnwrap(runtime.tree.root?.first(type: .placementLayout))
            .reportFrame([0, 0, 300, 200, 0, 0, 0, 0], in: runtime)
        frames(runtime, clock, until: 16)
        return (runtime, clock)
    }
}

/// A phase a hand turns and two fingers spread.
private struct Dial: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Dial, Double>] { [\.turn, \.zoom] }
}

/// Where the run stood each time its arithmetic was handed the phase.
@MainActor private var handed: [Dial] = []

/// A clock the test winds.
@MainActor
private final class FingersClock: FrameClock {
    var time = 0.0
    lazy var now: () -> Double = { [unowned self] in time }
    var held = false
    var onFrame: ((Double) -> Void)?
}

private struct FingersPage: View {
    @State private var dial = Dial()

    var body: some View {
        PlacementLayout([0, 1, 2, 3, 4], parameters: $dial) { Text("\($0)") } placements: { _, dial in
            handed.append(dial)
            return (0..<5).map { _ in Placement(Rect(x: 0, y: 0, width: 10, height: 10)) }
        }
        .interaction(
            .simultaneous([
                Interaction.value($dial.turn, gesture: .translation(.horizontal, unit: .points(100))).reversed(true).range(0...4).snaps(.every(1)),
                Interaction.value($dial.zoom, gesture: .magnification).range(1...2).snaps(.endpoints),
            ])
                .release(.projected(.eased(.milliseconds(400)))))
        .motionLaw(.eased(.milliseconds(200), curve: .linear), for: $dial)
    }
}

private struct FingersApplication: Application {
    var body: some Scene { WindowGroup { FingersPage() } }
}

/// A layout two fingers turn, laid out right to left, mirrored or placed as written: its second axis turns a unit
/// for 90 degrees.
private struct TurnedPage: View {
    let mirrors: Bool
    @State private var dial = Dial()

    var body: some View {
        PlacementLayout([0, 1, 2, 3, 4], parameters: $dial) { Text("\($0)") } placements: { _, dial in
            handed.append(dial)
            return (0..<5).map { _ in Placement(Rect(x: 0, y: 0, width: 10, height: 10)) }
        }
        .interaction(
            .value($dial.zoom, gesture: .rotation(degreesPerUnit: 90)).range(-2...2)
                .release(.projected(.eased(.milliseconds(400)))))
        .mirrorsRightToLeft(mirrors)
        .layoutDirection(.rightToLeft)
    }
}

private struct TurnedApplication: Application {
    var mirrors = false

    var body: some Scene { WindowGroup { TurnedPage(mirrors: mirrors) } }
}
