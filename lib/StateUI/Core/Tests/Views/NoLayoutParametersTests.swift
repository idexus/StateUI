// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A placement layout placed by no parameters: worked out of its room and its views alone, it wears no state, makes
/// no channel and follows nothing but its room and what its arithmetic names.
/// Design: docs/design/views/placement-layout.md#placed-by-no-parameters
@MainActor
final class NoLayoutParametersTests: XCTestCase {
    private let bench = LayoutBench()

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What the arithmetic was handed, each time it was asked.
    private final class Asked {
        var rooms: [Double] = []
    }

    /// Two views side by side while the room holds both, else one under the other.
    private func fields(_ asked: Asked, gap: Binding<Double>? = nil) -> PlacementLayout<[Int], Int, NoLayoutParameters> {
        let layout = PlacementLayout([0, 1]) { Text("\($0)") } placements: { context in
            asked.rooms.append(context.bounds.width)
            let stacked = context.bounds.width < 200
            return (0..<2).map { index in
                let step = Double(index) * (100 + (gap?.wrappedValue ?? 0))
                return Placement(Rect(x: stacked ? 0 : step, y: stacked ? step : 0, width: 100, height: 20))
            }
        }
        return gap.map { layout.following($0) } ?? layout
    }

    /// IT WEARS NO STATE AND MAKES NO CHANNEL: its element ties nothing to its parameters, follows no channel,
    /// and no state stands for it - and nothing is said of parameters that name no axes.
    func testItWearsNoStateAndMakesNoChannel() throws {
        let patch = Renders().render(fields(Asked()).node)
        let layout = try XCTUnwrap(patch.first(.placementLayout))

        XCTAssertNil(layout.driven?.attachments[.parameters], "no state is tied to its parameters")
        XCTAssertNil(layout.consumed, "and it consumes no channel")
        XCTAssertTrue(Renderer.shared.states.isEmpty, "no state the host carries stands for the layout")
        XCTAssertFalse(hasComplained("parameters name no axes"), "placed by none is no mistake")
    }

    /// ITS ARITHMETIC IS ASKED AGAIN WHEN ITS ROOM CHANGES, AND NOT WHILE NOTHING DOES: the views go one under
    /// the other in the narrower room.
    func testItsArithmeticIsAskedAgainWhenItsRoomChanges() {
        let asked = Asked()
        let renders = Renders()
        bench.takes(renders.render(fields(asked).node))
        bench.room(400, 100)
        bench.cycle()
        XCTAssertEqual(asked.rooms.last, 400)
        XCTAssertEqual(bench.placed.map(\.bounds.x), [0, 100], "side by side")

        let before = asked.rooms.count
        bench.cycle()
        bench.cycle()
        XCTAssertEqual(asked.rooms.count, before, "nothing changed: nothing is asked")

        bench.room(150, 100)
        bench.cycle()
        XCTAssertEqual(asked.rooms.last, 150)
        XCTAssertEqual(bench.placed.map(\.bounds.y), [0, 100], "one under the other")
        _ = renders
    }

    /// A STATE ITS ARITHMETIC FOLLOWS RUNS IT AGAIN, as it does a layout placed by parameters.
    func testAStateItFollowsRunsItAgain() {
        let (asked, gap) = (Asked(), State(wrappedValue: 0.0))
        let renders = Renders()
        bench.takes(renders.render(fields(asked, gap: gap.projectedValue).node))
        bench.room(400, 100)
        bench.cycle()
        XCTAssertEqual(bench.placed.map(\.bounds.x), [0, 100])

        gap.wrappedValue = 20
        bench.cycle()
        XCTAssertEqual(bench.placed.map(\.bounds.x), [0, 120], "placed again by the state it follows")
        _ = renders
    }

    /// ITS OWN SIZE IS WORKED OUT OF THE ROOM OFFERED AND ITS VIEWS.
    func testItMeasuresByTheRoomOffered() throws {
        let layout = fields(Asked()).measure { context in
            Size(width: context.proposal.width ?? 0, height: (context.proposal.width ?? 0) < 200 ? 120 : 20)
        }
        let program = try XCTUnwrap(bench.takes(Renders().render(layout.node)))
        let measure = try XCTUnwrap(program.measure, "a layout that says a size has a measure")

        XCTAssertEqual(measure(400, nil).height, 20)
        XCTAssertEqual(measure(150, nil).height, 120)
    }

    /// A HAND MEASURED BY THE VIEW IN FRONT ON A VALUE THAT IS NO AXIS OF THE LAYOUT IS SAID: the layout cannot
    /// say how far that view goes for it, and the hand would move nothing with no word.
    func testAHandMeasuredByTheFrontViewOnNoAxisIsSaid() {
        let pull = State(wrappedValue: 0.0)
        let patch = Renders().render(
            fields(Asked())
                .interaction(.value(pull.projectedValue, gesture: .translation(.horizontal, unit: .frontItem)))
                .node)

        XCTAssertTrue(hasComplained("the layout its view runs does not move its views by"))
        XCTAssertEqual(patch.first(.placementLayout)?.moved.count, 0, "and the host is handed no hand for it")
    }

    /// THE SAME WHERE THE HAND IS WRITTEN OVER THE LAYOUT, on a view that wraps it: what stands is weighed where
    /// the element's declarations are whole.
    func testAHandWrittenOverTheLayoutIsSaidToo() {
        let pull = State(wrappedValue: 0.0)
        let patch = Renders().render(
            AnyView(fields(Asked()))
                .interaction(.value(pull.projectedValue, gesture: .translation(.horizontal, unit: .frontItem)))
                .node)

        XCTAssertEqual(patch.first(.placementLayout)?.moved.count, 0, "the host was handed a hand nothing measures")
    }

    /// ANOTHER STATE'S VALUE IS NOT MEASURED BY THE LAYOUT'S AXIS ON ITS LANE: a layout placed by one number, mapped,
    /// hands the host its own number's hand and none for the other.
    func testAnotherStatesValueIsNotMeasuredByTheLayoutsLane() throws {
        let (turn, other) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        let patch = Renders().render(
            PlacementLayout([0], parameters: turn.projectedValue) { Text("\($0)") } placements: { _, _ in [] }
                .axis(range: 0...3)
                .interaction(.simultaneous([
                    .value(turn.projectedValue, gesture: .translation(.horizontal, unit: .frontItem)),
                    .value(other.projectedValue, gesture: .translation(.vertical, unit: .frontItem)),
                ]))
                .node)
        let layout = try XCTUnwrap(patch.first(.placementLayout))

        XCTAssertEqual(layout.moved.map(\.state), [try XCTUnwrap(layout.driven?[.parameters]?.state)])
    }

    /// A LAYOUT PLACED BY ONE NUMBER OF A STATE OF SEVERAL IS MOVED BY THAT NUMBER, MEASURED BY ITS VIEW IN FRONT:
    /// the number is the layout's own axis - mapped or not, whichever of its state's numbers it is - and the
    /// layout answers how far that view goes for it, asked by the state's lane.
    func testAHandOnTheNumberTheLayoutIsPlacedByStands() throws {
        for (field, lane) in [(\Pair.turn, 0), (\Pair.zoom, 1)] {
            let pair = State(wrappedValue: Pair())
            let binding = pair.projectedValue[dynamicMember: field]
            let patch = Renders().render(
                PlacementLayout([0], parameters: binding) { Text("\($0)") } placements: { context, number in
                    [Placement(Rect(x: number * 40, y: 0, width: 40, height: context.bounds.height))]
                }
                .interaction(.value(binding, gesture: .translation(.horizontal, unit: .frontItem)))
                .node)
            let layout = try XCTUnwrap(patch.first(.placementLayout))
            let program = try XCTUnwrap(bench.takes(patch))

            XCTAssertEqual(layout.moved.map(\.lane), [lane], "the layout's own number was refused")
            program.layOut(200, 100)
            XCTAssertEqual(
                program.frontItemUnit?(lane, 0, true, []) ?? .nan, 40, accuracy: 1e-6, "asked by the state's lane")
        }
    }

    /// A SIBLING OF THE NUMBER THE LAYOUT IS PLACED BY IS NOT THE LAYOUT'S: though the layout numbers its one axis
    /// nought and the sibling lies on its state's lane nought, the view in front measures nothing of it.
    func testASiblingOfTheLayoutsNumberIsNotMeasuredByIt() throws {
        let pair = State(wrappedValue: Pair())
        let patch = Renders().render(
            PlacementLayout([0], parameters: pair.projectedValue.zoom) { Text("\($0)") } placements: { _, _ in [] }
                .axis(range: 0...3)
                .interaction(.value(pair.projectedValue.turn, gesture: .translation(.horizontal, unit: .frontItem)))
                .node)

        XCTAssertEqual(patch.first(.placementLayout)?.moved.count, 0, "a sibling took the layout's hand")
    }

    /// A LAYOUT PLACED BY A COMPUTED FIELD gives the host a hand on either owner lane without claiming it as a layout axis.
    func testAHandOnAnOwnerLaneIsIndependentOfALayoutPlacedByAComputedField() throws {
        let pair = State(wrappedValue: Pair())
        for (lane, hand) in [pair.projectedValue.turn, pair.projectedValue.zoom].enumerated() {
            let patch = Renders().render(
                PlacementLayout([0], parameters: pair.projectedValue.sum) { Text("\($0)") } placements: { _, sum in
                    [Placement(Rect(x: sum, y: 0, width: 20, height: 20))]
                }
                .interaction(.value(hand, gesture: .translation(.horizontal, unit: .points(40))))
                .node)
            let layout = try XCTUnwrap(patch.first(.placementLayout))
            let program = try XCTUnwrap(layout.program)

            XCTAssertEqual(layout.moved.map(\.lane), [lane])
            XCTAssertTrue(program.axes.isEmpty, "the owner's lane became a layout axis")
        }
    }

    /// A HAND ON A WRAPPED LAYOUT measures its mapped field along the direction of the drag.
    func testAHandOnAWrappedLayoutMeasuresTheFrontViewInItsDirection() throws {
        let pair = State(wrappedValue: Pair())
        let zoom = pair.projectedValue.zoom
        let layout = PlacementLayout([0], parameters: zoom) { Text("\($0)") } placements: { _, zoom in
            [Placement(Rect(x: 0, y: zoom * 40, width: 20, height: 20))]
        }
        .axis(range: 0...3, segments: .every(1))
        let patch = Renders().render(
            AnyView(layout).interaction(.value(zoom, gesture: .translation(.vertical, unit: .frontItem))).node)
        let described = try XCTUnwrap(patch.first(.placementLayout))
        let program = try XCTUnwrap(described.program)

        XCTAssertEqual(described.moved.map(\.lane), [1])
        program.layOut(200, 100)
        XCTAssertEqual(program.frontItemUnit?(1, 1, false, nil) ?? .nan, 40, accuracy: 1e-6)
    }

    /// PARAMETERS HANDED IN A STATE THAT NAME NO AXIS ARE STILL SAID: a type of the application's with no axes
    /// moves nothing, which is a mistake where a state was made for it.
    func testParametersThatNameNoAxisAreStillSaid() {
        let still = State(wrappedValue: Axisless())
        _ = Renders().render(
            PlacementLayout([0], parameters: still.projectedValue) { Text("\($0)") } placements: { _, _ in [] }.node)

        XCTAssertTrue(hasComplained("parameters name no axes"))
    }
}

/// A state of two numbers, one of which a layout is placed by.
private struct Pair: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0
    var sum: Double {
        get { turn + zoom }
        set { turn = newValue - zoom }
    }

    static var axes: [WritableKeyPath<Pair, Double>] { [\.turn, \.zoom] }
}

/// An application's parameters that name no axis.
private struct Axisless: LayoutParameters {
    static var axes: [WritableKeyPath<Axisless, Double>] { [] }
}
