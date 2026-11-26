// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// How fast a walked value goes, as its type says it: signed amounts a second, which no value of the type need
/// hold - a channel of a color falling at two a second, a rectangle's width shrinking.
/// Design: docs/design/core/journeys.md#a-speed
@MainActor
final class WalkedVelocityTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What an engine animating `state` read as its speed on each of its runs, giving `speed` on every one, and
    /// the lanes of speed the host is handed after them.
    private func walked<Value: Walked>(
        _ state: State<Value>, to destination: Value, at speed: Value.Velocity
    ) throws -> (read: [Value.Velocity], handed: [Double]) {
        var read: [Value.Velocity] = []
        let renders = Renders()
        renders.render(Text("walked").engine(animating: state.projectedValue) { _, motion in
            read.append(motion.velocity)
            motion.update(value: motion.value, velocity: speed)
            return .again
        }.node)
        _ = HostBoundary.cycle(now: 0, reducesMotion: false)
        state.wrappedValue = destination
        _ = HostBoundary.cycle(now: 16, reducesMotion: false)
        _ = HostBoundary.cycle(now: 32, reducesMotion: false)

        let image = try XCTUnwrap(state.projectedValue.journeyImage?.number.flatMap(Renderer.shared.board.whole))
        let width = Value.lanes
        return withExtendedLifetime(renders) {
            (read, ((width * 2)..<(width * 3)).map { StateImage.lane($0, of: image) })
        }
    }

    /// A COLOR'S SPEED IS FOUR SIGNED NUMBERS: a channel rising at two a second and one falling at two are read
    /// back as they were given, and the host is handed them - no color holds either.
    func testAColorsSpeedKeepsNumbersNoColorHolds() throws {
        let tint = State(wrappedValue: Color(red: 128, green: 128, blue: 128), animatedBy: .engine)
        let (read, handed) = try walked(tint, to: .black, at: [2, -2, 0.5, 0])

        XCTAssertEqual(read.last, [2, -2, 0.5, 0], "the engine reads the speed it gave")
        XCTAssertEqual(handed, [2, -2, 0.5, 0], "and the host is handed it, lane by lane")
    }

    /// A RECTANGLE'S SPEED IS A RECTANGLE, AND INSETS' ARE INSETS, with a width shrinking and an edge going in.
    func testARectanglesAndInsetsSpeedKeepANegativeSize() throws {
        let room = State(wrappedValue: Rect(x: 0, y: 0, width: 200, height: 100), animatedBy: .engine)
        let shrinking = Rect(x: 3, y: -4, width: -30, height: -0.5)
        let rect = try walked(room, to: Rect(x: 0, y: 0, width: 100, height: 100), at: shrinking)
        XCTAssertEqual(rect.read.last, shrinking)
        XCTAssertEqual(rect.handed, [3, -4, -30, -0.5])

        let edges = State(wrappedValue: Insets(16), animatedBy: .engine)
        let closing = Insets(start: -5, top: 0, end: -7.5, bottom: 2)
        let insets = try walked(edges, to: Insets(0), at: closing)
        XCTAssertEqual(insets.read.last, closing)
        XCTAssertEqual(insets.handed, [-5, 0, -7.5, 2])
    }

    /// A NUMBER'S SPEED IS A NUMBER AND A POINT'S A POINT.
    func testANumbersAndAPointsSpeedAreTheirOwnType() throws {
        let level = State(wrappedValue: 0.0, animatedBy: .engine)
        let number = try walked(level, to: 1, at: -12.5)
        XCTAssertEqual(number.read.last, -12.5)
        XCTAssertEqual(number.handed, [-12.5])

        let place = State(wrappedValue: Point(x: 0, y: 0), animatedBy: .engine)
        let thrown = Point(x: -900, y: 40)
        let point = try walked(place, to: Point(x: 10, y: 10), at: thrown)
        XCTAssertEqual(point.read.last, thrown)
        XCTAssertEqual(point.handed, [-900, 40])
    }

    /// A TYPE OF THE APPLICATION'S SAYS ITS SPEED AS NUMBERS unless it names another type: one a lane, in its
    /// lanes' order.
    func testATypeOfTheApplicationsSaysItsSpeedAsNumbers() throws {
        let warmth = State(wrappedValue: Warmth(kelvin: 3000, tint: 0), animatedBy: .engine)
        let (read, handed) = try walked(warmth, to: Warmth(kelvin: 6500, tint: 1), at: [-400, 0.25])

        XCTAssertEqual(read.last, [-400, 0.25])
        XCTAssertEqual(handed, [-400, 0.25])
    }

    /// A SPEED OF ANOTHER COUNT THAN THE VALUE'S LANES, OR OF A NUMBER THAT IS NONE, IS REFUSED AND SAID: the
    /// frame writes nothing.
    func testASpeedOfTheWrongCountOrNotFiniteIsRefusedAndSaid() throws {
        let short = State(wrappedValue: Color(red: 128, green: 128, blue: 128), animatedBy: .engine)
        let two = try walked(short, to: .black, at: [1, 2])
        XCTAssertEqual(two.read.last, [0, 0, 0, 0], "nothing was written")
        XCTAssertEqual(two.handed, [0, 0, 0, 0])
        XCTAssertTrue(hasComplained("a speed of 2 numbers"), "it is said")

        let none = State(wrappedValue: Color(red: 128, green: 128, blue: 128), animatedBy: .engine)
        let endless = try walked(none, to: .black, at: [.infinity, 0, 0, 0])
        XCTAssertEqual(endless.handed, [0, 0, 0, 0])
        XCTAssertTrue(hasComplained("a speed that is no number"))
    }

    /// A VALUE THAT IS NO NUMBER IS REFUSED AND SAID, as a speed is: the frame writes nothing.
    func testAValueThatIsNoNumberIsRefusedAndSaid() throws {
        let level = State(wrappedValue: 0.5, animatedBy: .engine)
        let renders = Renders()
        renders.render(Text("walked").engine(animating: level.projectedValue) { _, motion in
            motion.update(value: .nan, velocity: 0)
            return .wait
        }.node)
        _ = HostBoundary.cycle(now: 0, reducesMotion: false)
        level.wrappedValue = 1
        _ = HostBoundary.cycle(now: 16, reducesMotion: false)

        let image = try XCTUnwrap(level.projectedValue.journeyImage?.number.flatMap(Renderer.shared.board.whole))
        XCTAssertEqual(StateImage.lane(0, of: image), 0.5, "nothing was written")
        XCTAssertTrue(hasComplained("a value that is no number"))
        _ = renders
    }

    /// WHERE A THROW REACHES IS WORKED OUT OF THE SPEED AS THE HOST SAID IT: a color's channel falling faster than
    /// a color can say still falls.
    func testAReachUsesTheSpeedTheHostSaid() throws {
        let tint = State(wrappedValue: Color(red: 204, green: 128, blue: 128))
        let renders = Renders()
        renders.render(Rectangle().fill(tint.projectedValue).node)
        _ = HostBoundary.cycle(now: 0, reducesMotion: false)

        let (binding, standing) = try XCTUnwrap(HostAnimatorReport.standing(tint.number))
        let frame = HostJourney(
            value: standing.value, destination: standing.destination, velocity: [-2, 0, 0, 0],
            motion: standing.motion, completion: standing.completion, stopped: standing.stopped)
        XCTAssertTrue(HostBoundary.report(frame, updating: .frame, through: binding, at: 16))

        let law = MotionLaw.eased(.milliseconds(300), curve: .linear)
        let reached = try XCTUnwrap(tint.projectedValue.journey.reach(law))
        guard case .lanes(let lanes) = reached.carried else { return XCTFail("a color lies as lanes") }
        XCTAssertLessThan(lanes[0], standing.value[0] - 0.1, "the red went on falling")
        XCTAssertEqual(lanes[1], standing.value[1], accuracy: 0.01, "the green stood")
        _ = renders
    }
}

/// A value of the application's own, of two lanes, which names no speed of its own.
private struct Warmth: Walked {
    var kelvin: Double
    var tint: Double

    var carried: StateCarried { .lanes([kelvin, tint]) }

    init(kelvin: Double, tint: Double) {
        self.kelvin = kelvin
        self.tint = tint
    }

    init?(carried: StateCarried) {
        guard case .lanes(let lanes) = carried, lanes.count == 2 else { return nil }
        self.init(kelvin: lanes[0], tint: lanes[1])
    }

    static var lanes: Int { 2 }
}
