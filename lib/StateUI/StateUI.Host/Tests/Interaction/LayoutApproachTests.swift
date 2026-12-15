// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// How a run let go comes onto the next target, as the host animates the movement it sends: never slower than the
/// layout's motion moves a unit - let go still, or by a hand slower than that, it approaches the target under the
/// motion's curve over as much of its length as the way left is of a unit.
@MainActor
final class LayoutApproachTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    private let bench = LayoutBench()

    /// What the arithmetic was handed, a class so the closure that writes it is not walked for state.
    private final class Handed {
        var phases: [Double] = []
    }

    /// One view moved a hundred points a unit, under a linear motion of 320 milliseconds: a unit a 320 ms, 0.05 a
    /// frame.
    private func tree(_ phase: State<Double>, _ handed: Handed, _ law: MotionLaw = .eased(.milliseconds(320), curve: .linear))
        -> Node
    {
        PlacementLayout([1], parameters: phase.projectedValue) { Text("\($0)") } placements: { _, at in
            handed.phases.append(at)
            return [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
        }
        .interaction(
            .value(phase.projectedValue, gesture: .translation(.horizontal, unit: .points(100))).reversed(true).range(0...2).snaps(.every(1))
                .release(.projected(.eased(.milliseconds(400)))))
        .motionLaw(law, for: phase.projectedValue)
        .node
    }

    /// Where the run is shown after each frame from the lift on.
    private func flight(_ handed: Handed) -> [Double] {
        (0..<40).map { _ in
            bench.cycle()
            return handed.phases.last ?? .nan
        }
    }

    /// A WHEEL'S DIAGONAL NOTCH SENDS EACH AXIS UNDER ITS OWN LAW, whichever is declared first: the one under `.none`
    /// is there at once, the other on its way.
    func testADiagonalNotchSendsEachAxisUnderItsOwnLaw() throws {
        for noneFirst in [true, false] {
            let spread = State(wrappedValue: Spread(x: 1, y: 1))
            let slow = MotionLaw.eased(.milliseconds(1000), curve: .linear)
            func built() -> Node {
                let layout = PlacementLayout([1], parameters: spread.projectedValue) { Text("\($0)") } placements: { _, _ in
                    [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
                }
                .interaction(.simultaneous([
                    .value(spread.projectedValue.x, gesture: .translation(.horizontal, unit: .points(100)))
                        .range(0...2).snaps(.every(1)),
                    .value(spread.projectedValue.y, gesture: .translation(.vertical, unit: .points(100)))
                        .range(0...2).snaps(.every(1)),
                ]))
                return noneFirst
                    ? layout.motionLaw(.none, for: spread.projectedValue.x).motionLaw(slow, for: spread.projectedValue.y).node
                    : layout.motionLaw(slow, for: spread.projectedValue.y).motionLaw(.none, for: spread.projectedValue.x).node
            }
            bench.laid(built)

            bench.step(Point(x: 1, y: 1))
            let standing = try XCTUnwrap(bench.standing)
            XCTAssertNotEqual(standing.destination[0], 1, "x was sent (\(noneFirst))")
            XCTAssertEqual(standing.value[0], standing.destination[0], "x there at once under .none (\(noneFirst))")
            XCTAssertNotEqual(standing.destination[1], 1, "y was sent (\(noneFirst))")
            XCTAssertNotEqual(standing.value[1], standing.destination[1], "y on its way under its own (\(noneFirst))")
        }
    }

    /// LET GO STILL SHORT OF THE NEXT TARGET, THE RUN APPROACHES IT A UNIT A MOTION'S LENGTH: 0.4 left of a linear
    /// 320 ms is 128 ms, 0.05 a frame - not the whole 320 ms for the short way.
    func testLetGoStillTheRunApproachesTheNextTargetAUnitAMotionsLength() {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        func built() -> Node { tree(phase, handed) }
        bench.laid(built)

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -60, y: 0))
        bench.hand(.ended)
        XCTAssertEqual(phase.wrappedValue, 1, "named at once")

        let flown = flight(handed)
        XCTAssertEqual(flown[0], 0.65, accuracy: 0.001, "a frame on from where the hand left it")
        XCTAssertEqual(flown[3], 0.8, accuracy: 0.001, "a unit in 320 ms")
        XCTAssertEqual(flown[7], 1, accuracy: 0.000_1, "there in 128 ms")
    }

    /// A LAW CHANGED WHILE A RUN GOES ON LEAVES THE RUN ITS OWN, and the next comes to rest under the new one: a
    /// write's run under 320 ms arrives in 320 ms though the law turns 640 on its way; let go still 0.4 past it, the
    /// run approaches a unit in 640 ms.
    func testALawChangedOnTheWayLeavesTheRunItsOwn() {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        var motion = MotionLaw.eased(.milliseconds(320), curve: .linear)
        func built() -> Node { tree(phase, handed, motion) }
        bench.laid(built)

        phase.wrappedValue = 1
        bench.frames(2)
        motion = .eased(.milliseconds(640), curve: .linear)
        bench.render()
        bench.frames(20)
        XCTAssertEqual(handed.phases.last ?? 0, 1, accuracy: 0.000_1, "arrived under the law it set out under")

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -40, y: 0))
        bench.hand(.ended)
        let flown = flight(handed)
        XCTAssertEqual(flown[3], 1.3, accuracy: 0.001, "a unit in 640 ms")
    }

    /// A MOVEMENT SENT IN THE TURN THE LAW CHANGES TRAVELS UNDER ITS OWN: sent under 160 ms as the page's law turns
    /// 640, it arrives in 160 ms.
    func testAMovementSentAsTheLawChangesKeepsItsOwn() throws {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        var motion = MotionLaw.eased(.milliseconds(320), curve: .linear)
        func built() -> Node { tree(phase, handed, motion) }
        bench.laid(built)

        let run = try XCTUnwrap(phase.projectedValue.motionChannel).move(to: 1, .eased(.milliseconds(160), curve: .linear))
        motion = .eased(.milliseconds(640), curve: .linear)
        bench.render()
        bench.frames(12)
        XCTAssertEqual(handed.phases.last ?? 0, 1, accuracy: 0.000_1, "arrived under its own 160 ms")
        XCTAssertEqual(run.resultSoFar, .reached(.animated))
    }

    /// A COMMAND'S OWN LAW IS THAT COMMAND'S ALONE: a hand let go still after a movement under `.none` approaches its
    /// rest under the law declared for the state, never the command's.
    func testAHandLetGoAfterACommandRestsUnderTheDeclaredLaw() throws {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        func built() -> Node { tree(phase, handed) }
        bench.laid(built)

        try XCTUnwrap(phase.projectedValue.motionChannel).move(to: 1, .none)
        bench.frames(4)
        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -40, y: 0))
        bench.hand(.ended)

        let flown = flight(handed)
        XCTAssertEqual(flown[3], 1.2, accuracy: 0.001, "a unit in 320 ms, not at once")
    }

    /// A RUN LET GO FAR PAST ITS AXIS - parameters written so by the application - approaches its target in a
    /// motion of numbers, however long the way: the run walks, and the target named stands on the axis.
    func testARunLetGoFarPastItsAxisApproachesInAMotionOfNumbers() {
        for far in [1e20, -1e300, Double.greatestFiniteMagnitude] {
            let phase = State(wrappedValue: far)
            let handed = Handed()
            func built() -> Node { tree(phase, handed) }
            bench.laid(built)

            bench.hand(.began)
            bench.hand(.ended)

            XCTAssertTrue((0...2).contains(phase.wrappedValue), "\(far): named \(phase.wrappedValue)")
            XCTAssertTrue(flight(handed).allSatisfy(\.isFinite), "\(far)")
        }
    }

    /// A HAND SLOWER THAN THAT approaches the next target alike: thrown at 0.6 units a second, it would crawl the
    /// 0.4 on the throw's curve; it goes a unit a motion's length.
    func testAHandSlowerThanTheMotionApproachesTheNextTargetAlike() {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        func built() -> Node { tree(phase, handed) }
        bench.laid(built)

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -60, y: 0))
        bench.hand(.ended, velocity: Point(x: -60, y: 0))
        XCTAssertEqual(phase.wrappedValue, 1)

        let flown = flight(handed)
        XCTAssertEqual(flown[3], 0.8, accuracy: 0.001, "a unit in 320 ms")
        XCTAssertEqual(flown[7], 1, accuracy: 0.000_1)
    }

    /// LET GO BACK SHORT OF HALFWAY, THE RUN APPROACHES WHERE IT CAME FROM ALIKE.
    func testLetGoShortOfHalfwayTheRunApproachesWhereItCameFrom() {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        func built() -> Node { tree(phase, handed) }
        bench.laid(built)

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -20, y: 0))
        bench.hand(.ended)
        XCTAssertEqual(phase.wrappedValue, 0)

        let flown = flight(handed)
        XCTAssertEqual(flown[1], 0.1, accuracy: 0.001, "a unit in 320 ms")
        XCTAssertEqual(flown[3], 0, accuracy: 0.000_1, "there in 64 ms")
    }

    /// A HAND FASTER THAN THAT IS A THROW, setting out at the hand's own speed.
    func testAHandFasterThanTheMotionIsAThrow() {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        func built() -> Node { tree(phase, handed) }
        bench.laid(built)

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -60, y: 0))
        // 12 units a second carries the run 1.6 on: past 1 and 2 to the end, 1.4 of throw.
        bench.hand(.ended, velocity: Point(x: -1_200, y: 0))
        XCTAssertEqual(phase.wrappedValue, 2)

        let flown = flight(handed)
        XCTAssertEqual((flown[1] - flown[0]) / 0.016, 12, accuracy: 2, "about the hand's speed")
        XCTAssertLessThanOrEqual((flown[1] - flown[0]) / 0.016, 12, "never faster")
    }

    /// WHILE A THROW GOES ON, ITS CHANNEL SAYS IT: the phase's channel sets out at the hand's speed and slows onto the
    /// target as the host animates it - what an engine sampling `$phase` reads of its velocity and its value.
    func testWhileAThrowGoesOnItsChannelSaysWhereAndHowFast() {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        func built() -> Node { tree(phase, handed) }
        bench.laid(built)

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -60, y: 0))
        bench.hand(.ended, velocity: Point(x: -1_200, y: 0))
        XCTAssertEqual(phase.projectedValue.channelSample?.velocity ?? 0, 12, accuracy: 0.000_1, "setting out at the hand's speed")
        XCTAssertEqual(phase.projectedValue.channelSample?.value ?? 0, 0.6, accuracy: 0.000_1, "from where it left it")

        bench.cycle()
        XCTAssertGreaterThan(phase.projectedValue.channelSample?.velocity ?? 0, 0, "going on")
        XCTAssertLessThan(phase.projectedValue.channelSample?.velocity ?? 12, 12, "slowing")
        XCTAssertEqual(phase.projectedValue.channelSample?.value ?? 0, handed.phases.last ?? 0, accuracy: 0.000_1, "where the run is shown")

        for _ in 0..<60 { bench.cycle() }
        XCTAssertEqual(phase.projectedValue.channelSample?.velocity, 0, "at rest")
        XCTAssertEqual(phase.projectedValue.channelSample?.value, 2, "on its target")
    }

    /// A SPRING'S APPROACH settles as the spring does, its response cut to the way left: there long before the
    /// whole response would bring it.
    func testASpringsApproachIsCutToTheWayLeft() {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        func built() -> Node { tree(phase, handed, .spring(response: .milliseconds(800))) }
        bench.laid(built)

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -90, y: 0))
        bench.hand(.ended)

        let flown = flight(handed)
        XCTAssertEqual(flown[16], 1, accuracy: 0.002, "0.1 of 800 ms settles within 256 ms")
    }

    /// A HAND TAKING THE RUN ON ITS WAY TAKES IT WHERE IT IS SHOWN, on a throw or an approach alike - never where it
    /// is going.
    func testAHandTakingTheRunOnItsWayTakesItWhereItIsShown() {
        let phase = State(wrappedValue: 0.0)
        let handed = Handed()
        func built() -> Node { tree(phase, handed) }
        bench.laid(built)

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -60, y: 0))
        bench.hand(.ended, velocity: Point(x: -1_200, y: 0))
        for _ in 0..<4 { bench.cycle() }
        let shown = handed.phases.last ?? 0

        bench.hand(.began)
        XCTAssertEqual(handed.phases.last ?? 0, shown, accuracy: 0.001)
    }
}

/// Two numbers a layout spreads its views by.
private struct Spread: LayoutParameters {
    var x = 0.0
    var y = 0.0

    static var axes: [WritableKeyPath<Spread, Double>] { [\.x, \.y] }
}
