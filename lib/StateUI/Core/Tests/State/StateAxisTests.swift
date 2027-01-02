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

    /// A POINT, A RECTANGLE AND INSETS SAY WHICH FIELD IS WHICH LANE, in the order the host carries them: a number each,
    /// so a field named out of its place would move another.
    func testGeometrysAxesAreItsLanesInOrder() {
        func lanes<Value: LayoutParameters>(_ value: Value) -> [Double] { Value.axes.map { value[keyPath: $0] } }

        XCTAssertEqual(CarriedForm.lanes(lanes(Point(x: 1, y: 2))), Point(x: 1, y: 2).carried)
        let room = Rect(x: 1, y: 2, width: 3, height: 4), edges = Insets(start: 1, top: 2, end: 3, bottom: 4)
        XCTAssertEqual(CarriedForm.lanes(lanes(room)), room.carried)
        XCTAssertEqual(CarriedForm.lanes(lanes(edges)), edges.carried)
        XCTAssertEqual([Point().carried, Rect().carried, Insets().carried],
                       [.lanes([0, 0]), .lanes([0, 0, 0, 0]), .lanes([0, 0, 0, 0])])

        let place = State(wrappedValue: Point.zero)
        XCTAssertEqual(place.projectedValue.y.axis.lane, 1)
        XCTAssertEqual(place.projectedValue.y.axis.state, ObjectIdentifier(place.projectedValue.storage))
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

    /// WHAT IS NO FIELD OF A STATE OF SEVERAL NUMBERS KEEPS ITS OWN STATE: a field of a record the host animates no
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

    /// A FIELD THE OWNER'S AXES DO NOT NAME IS THE OWNER'S STILL, ON NO LANE: nothing the host animates, which what
    /// moves a number refuses.
    func testAFieldTheAxesDoNotNameIsOnNoLane() {
        let orbit = State(wrappedValue: Orbit())

        let axis = orbit.projectedValue.weight.axis

        XCTAssertEqual(axis.state, ObjectIdentifier(orbit.projectedValue.storage))
        XCTAssertNil(axis.lane)
    }
}

extension StateAxisTests {
    /// The binding the host is told ties `id`'s value in `patch`.
    private func tie(of id: String, in patch: HostPatch) -> HostStateAttachment? {
        if patch.id == .named(id) { return patch.driven?.attachments[.value] }

        return patch.children.lazy.compactMap { self.tie(of: id, in: $0) }.first
    }

    /// A CONTROL ON A FIELD THAT IS AN AXIS WEARS ITS OWNER'S LANE: the host is told the owner's state and the
    /// field's place on it, read as one number, and the field gets no source of its own - which would be a
    /// channel of its own.
    func testAControlOnAnAxisWearsItsOwnersLane() throws {
        let orbit = State(wrappedValue: Orbit(turn: 0, zoom: 2))
        let layout = Layout([1], parameters: orbit.projectedValue) { Text("\($0)") } placements: { _, _ in [] }
        let patch = Renders().render(stack([
            layout.id("layout").node, Slider(orbit.projectedValue.zoom).id("thumb").node,
        ], id: "page"))

        let whole = try XCTUnwrap(find("layout", in: patch)?.driven?.attachments[.parameters])
        let thumb = try XCTUnwrap(tie(of: "thumb", in: patch))
        XCTAssertEqual(thumb.state, whole.state, "the thumb was tied to a state of its own")
        XCTAssertEqual(thumb.lane, 1)
        XCTAssertNil(whole.lane, "the layout wears the state whole")
        XCTAssertEqual(thumb.laneKind, Double.laneKind)
        XCTAssertEqual(orbit.projectedValue.storage.madeParts?.count ?? 0, 0, "the field took a source of its own")
    }

    /// A CONTROL ALONE ON AN AXIS CARRIES ITS OWNER: nothing else shows the state, and the thumb's lane is still
    /// the owner's - one state of every axis, the field's number at its place.
    func testAControlAloneOnAnAxisCarriesItsOwner() throws {
        let orbit = State(wrappedValue: Orbit(turn: 0, zoom: 2))
        let patch = Renders().render(stack([Slider(orbit.projectedValue.zoom).id("thumb").node], id: "page"))

        let thumb = try XCTUnwrap(tie(of: "thumb", in: patch))
        XCTAssertEqual(thumb.lane, 1)
        XCTAssertEqual(orbit.projectedValue.storage.channelLanes?.destination, Orbit(turn: 0, zoom: 2))
        XCTAssertEqual(thumb.state, Renderer.shared.number(for: try XCTUnwrap(orbit.projectedValue.storage.image)))
    }

    /// A FIELD THE AXES DO NOT NAME KEEPS A STATE OF ITS OWN: the control wears the field's own source whole.
    func testAControlOnAFieldNoAxisNamesWearsTheFieldsOwnState() throws {
        let orbit = State(wrappedValue: Orbit())
        let layout = Layout([1], parameters: orbit.projectedValue) { Text("\($0)") } placements: { _, _ in [] }
        let patch = Renders().render(stack([
            layout.id("layout").node, Slider(orbit.projectedValue.weight).id("thumb").node,
        ], id: "page"))

        let whole = try XCTUnwrap(find("layout", in: patch)?.driven?.attachments[.parameters])
        let thumb = try XCTUnwrap(tie(of: "thumb", in: patch))
        XCTAssertNotEqual(thumb.state, whole.state)
        XCTAssertNil(thumb.lane)
        XCTAssertEqual(orbit.projectedValue.storage.madeParts?.count, 1, "the field's own source")
    }

    /// A CONTROL BOUND AGAIN TO ANOTHER AXIS OF THE SAME STATE IS TOLD AGAIN: the state's number is the same, the
    /// lane is not, and the host hears the tie.
    func testAControlBoundAgainToAnotherAxisIsToldAgain() throws {
        let orbit = State(wrappedValue: Orbit(turn: 0, zoom: 2))
        let renders = Renders()
        func page(_ field: Binding<Double>) -> Node { stack([Slider(field).id("thumb").node], id: "page") }

        let first = try XCTUnwrap(tie(of: "thumb", in: renders.render(page(orbit.projectedValue.zoom))))
        let second = try XCTUnwrap(
            tie(of: "thumb", in: renders.render(page(orbit.projectedValue.turn))), "the tie was not said again")

        XCTAssertEqual(second.state, first.state)
        XCTAssertEqual([first.lane, second.lane], [1, 0])
    }

    /// A COMPOSED VIEW BOUND AGAIN TO ANOTHER AXIS IS TOLD AGAIN: its inputs the same, the tie its parent wrote moved
    /// to the turn's lane, so it is not carried.
    func testAComposedViewBoundAgainToAnotherAxisIsToldAgain() throws {
        let orbit = State(wrappedValue: Orbit(turn: 0, zoom: 2))
        let renders = Renders()
        func page(_ field: Binding<Double>) -> Node { stack([Bar().width(field).node], id: "page") }
        func width(in patch: HostPatch) -> HostStateAttachment? {
            if let tie = patch.driven?.attachments[VisualElementContract.width.token] { return tie }
            return patch.children.lazy.compactMap(width).first
        }

        let first = try XCTUnwrap(width(in: renders.render(page(orbit.projectedValue.zoom))))
        let second = try XCTUnwrap(width(in: renders.render(page(orbit.projectedValue.turn))), "the tie was not said again")

        XCTAssertEqual([first.lane, second.lane], [1, 0])
    }

    /// EVERY FIELD OF A TIE IS WEIGHED BY A CARRY OR FOLLOWS FROM WHAT IS: a field none names fails here, so a new
    /// one is placed before a carried view keeps it stale.
    func testEveryFieldOfATieIsWeighedOrFollows() throws {
        let orbit = State(wrappedValue: Orbit())
        let built = try XCTUnwrap(VStack { Bar().width(orbit.projectedValue.zoom) }.node.built.children.first)
        let tie = try XCTUnwrap(built.driven[VisualElementContract.width.token])

        let weighed: Set = ["state", "lane", "direction", "door", "laneKind", "values", "conversion"]
        let follows: Set = ["current", "write", "driving"]
        XCTAssertEqual(Set(Mirror(reflecting: tie).children.compactMap(\.label)), weighed.union(follows))
    }

    /// The element `id` anywhere in a patch.
    private func find(_ id: String, in patch: HostPatch) -> HostPatch? {
        if patch.id == .named(id) { return patch }

        return patch.children.lazy.compactMap { self.find(id, in: $0) }.first
    }
}

/// A phase of two axes, and a number worked out of one, which the host animates no lane of.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    var weight: Double {
        get { zoom * 3 }
        set { zoom = newValue / 3 }
    }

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

/// A record the host animates no lanes of.
private struct Draft {
    var title = ""
    var progress = 0.2
}

/// A bar of its own height whose width its parent says.
private struct Bar: View {
    var body: some View { Rectangle().height(10) }
}
