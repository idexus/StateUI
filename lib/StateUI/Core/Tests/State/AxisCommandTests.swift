// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A phase of two axes.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}

/// Parameters that keep a number no axis names.
private struct Weighted: LayoutParameters {
    var turn = 0.0
    var weight = 3.0

    static var axes: [WritableKeyPath<Weighted, Double>] { [\.turn] }
}

/// What a test holds as an element would: the sources a build made or found.
private final class Holding {
    var sources: [AnyObject] = []
}

/// A command through one axis of a state of several numbers is that number's alone: sent where it is going
/// already it begins that axis again and no other, and a stop of an axis at rest stops nothing.
/// Design: docs/design/core/state.md#a-field-that-is-an-axis
@MainActor
final class AxisCommandTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// AN AXIS SENT WHERE IT IS GOING ALREADY BEGINS AGAIN ALONE: the other axis's destination is not said again,
    /// so a hand holding it keeps it.
    func testAnEqualMoveOfOneAxisForcesThatAxisAlone() throws {
        let orbit = State(wrappedValue: Orbit(turn: 0, zoom: 1))
        let renders = Renders()
        renders.render(VStack { Slider(orbit.projectedValue.zoom).id("thumb") }.node)
        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        let number = Renderer.shared.number(for: try XCTUnwrap(orbit.projectedValue.storage.image))

        try orbit.projectedValue.zoom.motionChannel?.move(to: 1)
        let cycle = Renderer.shared.hostCycle(now: 16, reducesMotion: false)
        let change = try XCTUnwrap(cycle.changes.first { $0.state == number }, "the move crossed nothing")

        // Two axes: the values on lanes 0 and 1, the destinations on 2 and 3.
        XCTAssertEqual(change.changed & 0b0100, 0, "the turn's destination was forced with the zoom's")
        XCTAssertNotEqual(change.changed & 0b1000, 0, "the zoom's was")
        _ = renders
    }

    /// The orbit an engine animates, its turn shown at 4 on its way to 10 and its zoom at rest, with the source
    /// a reader of the turn holds.
    private func turning() throws -> (orbit: State<Orbit>, turn: State<Double>.Storage, held: [AnyObject]) {
        let orbit = State(wrappedValue: Orbit(), animatedBy: .engine)
        let held = Holding()
        let turn = DerivationScope.collect(into: &held.sources) { orbit.projectedValue.turn.storage }
        let renders = Renders()
        renders.render(Text("walked").engine(animating: orbit.projectedValue) { _, motion in
            motion.update(value: Orbit(turn: 4, zoom: 1), velocity: [1, 0])
            return .again
        }.node)
        _ = HostBoundary.cycle(now: 0, reducesMotion: false)
        orbit.wrappedValue.turn = 10
        _ = HostBoundary.cycle(now: 16, reducesMotion: false)
        _ = HostBoundary.cycle(now: 32, reducesMotion: false)
        XCTAssertEqual(turn.value, 10)

        return (orbit, turn, held.sources + [renders])
    }

    /// THE STOP OF AN AXIS AT REST STOPS NOTHING OF AN ENGINE'S MOVEMENT: the other axis goes on.
    func testStoppingAnAxisAtRestLeavesAnEnginesMovementGoing() throws {
        let (orbit, turn, held) = try turning()

        try XCTUnwrap(orbit.projectedValue.zoom.motionChannel).stop()

        XCTAssertEqual(orbit.wrappedValue.turn, 10, "the zoom at rest: its stop stopped the turn")
        XCTAssertEqual(turn.value, 10)
        _ = held
    }

    /// THE STOP OF AN AXIS AN ENGINE MOVES STOPS THE ENGINE'S MOVEMENT, AND ITS FIELDS FOLLOW: the owner stands
    /// where the engine showed it, and so does the field's own source.
    func testStoppingAnAxisAnEngineMovesIsFollowedByItsFields() throws {
        let (orbit, turn, held) = try turning()

        try XCTUnwrap(orbit.projectedValue.turn.motionChannel).stop()

        XCTAssertEqual(orbit.wrappedValue.turn, 4)
        XCTAssertEqual(turn.value, 4, "the field's source and its owner disagree")
        _ = held
    }

    /// PARAMETERS THAT KEEP A NUMBER NO AXIS NAMES ARE SAID AS THE HOST COMES TO CARRY THEM: the state is rebuilt
    /// of its axes, and the number is lost.
    func testParametersHoldingMoreThanTheirAxesAreSaid() {
        let weighted = State(wrappedValue: Weighted())
        weighted.wrappedValue.weight = 7
        XCTAssertFalse(hasComplained("holds something its lanes do not say"))

        let renders = Renders()
        renders.render(VStack { Slider(weighted.projectedValue.turn).id("thumb") }.node)

        XCTAssertTrue(hasComplained("holds something its lanes do not say"))
        _ = renders
    }
}
