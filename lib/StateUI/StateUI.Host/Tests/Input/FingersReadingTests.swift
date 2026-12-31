// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import StateUIFoundation
import XCTest

/// Two fingers over a layout, read alike on every host: a pinch and a rotation as one stream, and two pointers read
/// as both.
final class FingersReadingTests: XCTestCase {
    /// A PINCH AND A ROTATION ARE ONE STREAM: begun with the first, ended with the last, each move its own.
    func testAPinchAndARotationAreOneStream() {
        var reading = FingersReading()

        XCTAssertEqual(reading.pinch(.began, scale: 1, at: 0), [FingersReading.Report(.began)])
        XCTAssertEqual(reading.rotation(.began, degrees: 0, at: 0), [], "the second begins nothing")
        XCTAssertEqual(reading.pinch(.changed, scale: 2, at: 16).map(\.phase), [.changed])
        XCTAssertEqual(reading.pinch(.changed, scale: 2, at: 16).first?.scale ?? 0, 2, accuracy: 1e-9)
        XCTAssertEqual(reading.rotation(.changed, degrees: 30, at: 32), [FingersReading.Report(.changed, degrees: 30)])
        XCTAssertEqual(reading.pinch(.ended, scale: 1, at: 48), [], "one still under way")
        XCTAssertEqual(reading.rotation(.ended, degrees: 0, at: 48).map(\.phase), [.ended])
        XCTAssertFalse(reading.isOpen)
    }

    /// AS THEY LIFT, THE FINGERS' VELOCITY is read from their last tenth of a second: the scale's logarithm across, the
    /// degrees down, per second - nought where they stood still before lifting.
    func testTheVelocityAtTheLiftIsReadFromTheLastTenthOfASecond() {
        var reading = FingersReading()
        _ = reading.pinch(.began, scale: 1, at: 0)
        _ = reading.pinch(.changed, scale: exp(0.1), at: 0)
        _ = reading.rotation(.changed, degrees: 5, at: 50)
        _ = reading.pinch(.changed, scale: exp(0.1), at: 100)

        XCTAssertEqual(reading.pinch(.ended, scale: 1, at: 100), [], "the rotation still under way")
        let lift = reading.rotation(.ended, degrees: 0, at: 100)
        XCTAssertEqual(lift.first?.velocity.x ?? 0, 2, accuracy: 1e-9, "0.2 of the logarithm in 100 ms")
        XCTAssertEqual(lift.first?.velocity.y ?? 0, 50, accuracy: 1e-9, "5 degrees in 100 ms")

        _ = reading.pinch(.began, scale: 1, at: 1_000)
        _ = reading.pinch(.changed, scale: 1.5, at: 1_016)
        XCTAssertEqual(reading.pinch(.ended, scale: 1, at: 1_500).first?.velocity, .zero, "stood still, then lifted")
    }

    /// A MOVE WITH NO BEGINNING HEARD BEGINS THE FINGERS, and a cancel of the last gesture cancels them.
    func testAMoveWithNoBeginningBeginsAndACancelCancels() {
        var reading = FingersReading()

        XCTAssertEqual(reading.rotation(.changed, degrees: 10, at: 0).map(\.phase), [.began, .changed])
        XCTAssertEqual(reading.rotation(.cancelled, degrees: 0, at: 16), [FingersReading.Report(.cancelled)])
    }

    /// TWO POINTERS ARE A PINCH AND A ROTATION: how far apart they stand, and which way the line between them turns,
    /// clockwise in a view whose y grows down - the short way round.
    func testTwoPointersAreAPinchAndARotation() throws {
        var fingers = TwoFingers()

        XCTAssertNil(fingers.moved(Point(x: 0, y: 0), Point(x: 10, y: 0)), "first standing")
        let spread = try XCTUnwrap(fingers.moved(Point(x: 0, y: 0), Point(x: 20, y: 0)))
        XCTAssertEqual(spread.scale, 2, accuracy: 1e-9)
        XCTAssertEqual(spread.degrees, 0, accuracy: 1e-9)

        let turned = try XCTUnwrap(fingers.moved(Point(x: 0, y: 0), Point(x: 0, y: 20)))
        XCTAssertEqual(turned.degrees, 90, accuracy: 1e-9, "right to down is clockwise")

        _ = fingers.moved(Point(x: 0, y: 0), Point(x: -20, y: 1))
        let across = try XCTUnwrap(fingers.moved(Point(x: 0, y: 0), Point(x: -20, y: -1)))
        XCTAssertEqual(across.degrees, 2 * atan2(1, 20) * 180 / .pi, accuracy: 1e-9, "the short way past 180")

        fingers.lifted()
        XCTAssertNil(fingers.moved(Point(x: 0, y: 0), Point(x: 40, y: 0)), "afresh after a lift")
    }

    /// A WHEEL TURNED AS A PINCH begins with its first turn, steps with each, and is let go once it has stood still
    /// as long as a wheel's pause - a wheel tells no lift.
    func testAWheelTurnedAsAPinchIsLetGoWhenItStandsStill() {
        var wheel = WheelPinch()
        let at = Point(x: 0.5, y: 0.5)

        XCTAssertEqual(wheel.turned(1.1, at: at, now: 0), [.pinch(.began, scale: 1, at: at), .pinch(.changed, scale: 1.1, at: at)])
        XCTAssertEqual(wheel.turned(1.1, at: at, now: 30), [.pinch(.changed, scale: 1.1, at: at)])
        XCTAssertEqual(wheel.paced(now: 30 + HandReading.pause - 1), [], "still turning, near enough")
        XCTAssertEqual(wheel.paced(now: 30 + HandReading.pause), [.pinch(.ended, scale: 1, at: at)])
        XCTAssertFalse(wheel.isOpen)
        XCTAssertEqual(wheel.turned(1 / 1.1, at: at, now: 400).first, .pinch(.began, scale: 1, at: at), "afresh")
    }

    /// THE FINGERS ARE ONE HAND AT THEIR MIDDLE: each finger's step over how many are down, nothing as one lands or
    /// lifts - two turning about their middle hold it still, two moving together carry it.
    func testTheFingersAreOneHandAtTheirMiddle() {
        var middle = FingersMiddle()
        middle.down(1, at: Point(x: 0, y: 0))
        XCTAssertEqual(middle.moved(1, to: Point(x: 10, y: 0)), Point(x: 10, y: 0), "one finger is the hand")

        middle.down(2, at: Point(x: 110, y: 0))
        XCTAssertEqual(middle.count, 2, "a finger landing moves nothing")
        XCTAssertEqual(middle.moved(1, to: Point(x: 10, y: -20)), Point(x: 0, y: -10))
        XCTAssertEqual(middle.moved(2, to: Point(x: 110, y: 20)), Point(x: 0, y: 10), "turned about their middle: still")
        XCTAssertEqual(middle.moved(1, to: Point(x: 30, y: -20)), Point(x: 10, y: 0))
        XCTAssertEqual(middle.moved(2, to: Point(x: 130, y: 20)), Point(x: 10, y: 0), "together: carried")

        middle.up(1)
        XCTAssertEqual(middle.moved(2, to: Point(x: 140, y: 20)), Point(x: 10, y: 0), "a finger lifted: the one left is the hand")
        XCTAssertEqual(middle.moved(1, to: Point(x: 0, y: 0)), .zero, "a finger not down moves nothing")
    }

    /// A ROTATION TOLD FROM WHERE IT BEGAN IS SAID AS ITS STEPS.
    func testARotationFromWhereItBeganIsSaidAsItsSteps() {
        var step = RotationSteps()

        XCTAssertEqual(step.step(.began, degrees: 0), 0)
        XCTAssertEqual(step.step(.changed, degrees: 10), 10)
        XCTAssertEqual(step.step(.changed, degrees: 25), 15)
        XCTAssertEqual(step.step(.ended, degrees: 25), 0)
        XCTAssertEqual(step.step(.changed, degrees: 5), 5, "a new rotation from nought")
    }

    /// THE MIRRORED FINGERS TURN AND SPREAD ABOUT THE MIDDLE: the press and its mirror - a quarter of a turn round the
    /// middle is 90 degrees clockwise, no spread; twice as far from it, twice the spread.
    func testMirroredFingersTurnAndSpreadAboutTheMiddle() {
        var fingers = MirroredFingers()
        let middle = Point(x: 100, y: 100)

        XCTAssertNil(fingers.moved(Point(x: 150, y: 100), about: middle), "as they first stand")
        let turned = fingers.moved(Point(x: 100, y: 150), about: middle)
        XCTAssertEqual(turned?.degrees ?? 0, 90, accuracy: 0.000_1)
        XCTAssertEqual(turned?.scale ?? 0, 1, accuracy: 0.000_1)

        let spread = fingers.moved(Point(x: 100, y: 200), about: middle)
        XCTAssertEqual(spread?.scale ?? 0, 2, accuracy: 0.000_1)
        XCTAssertEqual(spread?.degrees ?? 1, 0, accuracy: 0.000_1)
    }
}
