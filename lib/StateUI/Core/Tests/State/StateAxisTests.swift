// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// Which number of a carried state a binding of one number is: a field that is an axis of its owner is the owner's
/// lane, and everything else the binding's own state.
@MainActor
final class StateAxisTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A FIELD THAT IS AN AXIS OF ITS OWNER IS THE OWNER'S LANE: the owner's storage, the field's place among the
    /// axes, however many times the field is reached.
    func testAFieldThatIsAnAxisIsItsOwnersLane() {
        let orbit = State(wrappedValue: Orbit())
        let owner = ObjectIdentifier(orbit.projectedValue.storage)

        let (turn, zoom) = (orbit.projectedValue.turn.axis, orbit.projectedValue.zoom.axis)

        XCTAssertEqual([turn.state, zoom.state], [owner, owner])
        XCTAssertEqual([turn.lane, zoom.lane], [0, 1])
        XCTAssertTrue(zoom.keyPath == \Orbit.zoom)
        XCTAssertEqual(orbit.projectedValue.zoom.axis.lane, 1, "reached again, the same lane")
    }

    /// AN AXIS REACHED THROUGH A FIELD OF THE OWNER IS FOUND BY ITS WHOLE ROAD: `$rig.arm.length` is the axis
    /// `\.arm.length`, step by step or in one.
    func testAnAxisBehindAFieldIsFoundByItsWholeRoad() {
        let rig = State(wrappedValue: Rig())
        let owner = ObjectIdentifier(rig.projectedValue.storage)

        let stepped = rig.projectedValue.arm.length.axis
        let whole = rig.projectedValue[dynamicMember: \.arm.length].axis

        XCTAssertEqual([stepped.state, whole.state], [owner, owner])
        XCTAssertEqual([stepped.lane, whole.lane], [1, 1])
    }

    /// A STATE OF ONE NUMBER IS ITS OWN AXIS, its one lane.
    func testAStateOfOneNumberIsItsOwnAxis() {
        let level = State(wrappedValue: 0.5)

        let axis = level.projectedValue.axis

        XCTAssertEqual(axis.state, ObjectIdentifier(level.projectedValue.storage))
        XCTAssertEqual(axis.lane, 0)
    }

    /// WHAT IS NO FIELD OF A STATE OF SEVERAL NUMBERS KEEPS ITS OWN STATE: a field of a record the host walks no
    /// lanes of, a position, and a field of a conversion's result.
    func testWhatIsNoFieldOfAStateOfSeveralNumbersKeepsItsOwnState() {
        let draft = State(wrappedValue: Draft())
        let hops = State(wrappedValue: [0.1, 0.2])
        let level = State(wrappedValue: 0.5)
        let made = level.projectedValue.convert { Orbit(turn: $0, zoom: 1) }

        for (name, field) in [
            ("a field of a plain record", draft.projectedValue.progress),
            ("a position", hops.projectedValue[1]),
            ("a field of a conversion's result", made.zoom),
        ] {
            let axis = field.axis
            XCTAssertEqual(axis.state, ObjectIdentifier(field.storage), name)
            XCTAssertEqual(axis.lane, 0, name)
        }
    }

    /// A FIELD THE OWNER'S AXES DO NOT NAME IS THE OWNER'S STILL, ON NO LANE: nothing the host walks, which what
    /// moves a number refuses.
    func testAFieldTheAxesDoNotNameIsOnNoLane() {
        let orbit = State(wrappedValue: Orbit())

        let axis = orbit.projectedValue.weight.axis

        XCTAssertEqual(axis.state, ObjectIdentifier(orbit.projectedValue.storage))
        XCTAssertNil(axis.lane)
    }
}

/// A phase of two axes, and a number beside them the host walks no lane of.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0
    var weight = 3.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}

/// Parameters whose axes stand a field deep.
private struct Rig: LayoutParameters {
    struct Arm: Equatable, Sendable {
        var turn = 0.0
        var length = 1.0
    }

    var arm = Arm()

    static var axes: [WritableKeyPath<Rig, Double>] { [\.arm.turn, \.arm.length] }
}

/// A record the host walks no lanes of.
private struct Draft {
    var title = ""
    var progress = 0.2
}
