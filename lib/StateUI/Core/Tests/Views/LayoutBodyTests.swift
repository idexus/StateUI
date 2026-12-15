// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// How a view comes onto the place its layout gives it: no body, a body answering a change, a body following its
// place - said for every view of a layout, and by a view for itself, which wins.

import XCTest

@_spi(Host) @testable import StateUI

@MainActor
final class LayoutBodyTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    private let bench = LayoutBench()

    private let quick = Duration.milliseconds(160)

    /// A row of views a hundred points apart, moved a hundred points a unit of `phase` - every view the body
    /// `bodies`, but the first of `items`, which is `own` where one is given.
    private func row(
        _ items: State<[Int]>, phase: State<Double>, bodies: LayoutBody, own: LayoutBody? = nil
    ) -> Node {
        let shown = items.wrappedValue
        let first = shown.first
        return PlacementLayout(shown, parameters: phase.projectedValue) { item in
            if let own, item == first {
                Text("\(item)").layoutBody(own)
            } else {
                Text("\(item)")
            }
        } placements: { _, at in
            shown.indices.map { Placement(Rect(x: (Double($0) - at) * 100, y: 0, width: 10, height: 10)) }
        }
        .layoutBodies(bodies)
        .motionLaw(.none, for: phase.projectedValue)
        .node
    }

    // MARK: - The value

    /// THE THREE BODIES CROSS TO THE HOST AND BACK AS THEY ARE; numbers that are no body are none.
    func testABodyCrossesAsItIs() throws {
        for body in [LayoutBody.none, .onChange(), .onChange(response: quick), .followsLayout(damping: 0.6)] {
            XCTAssertEqual(try XCTUnwrap(LayoutBody(memberValue: body.memberValue)), body)
        }
        XCTAssertNotEqual(LayoutBody.onChange(response: quick), .followsLayout(response: quick), "which body it is, not its spring alone")
        XCTAssertNil(LayoutBody(memberValue: .numbers([3, 300, 1])))
        XCTAssertNil(LayoutBody(memberValue: .numbers([1, 300])))
        XCTAssertNil(LayoutBody(memberValue: .numbers([])))
    }

    /// NO BODY HAS NO SPRING AND FOLLOWS NOTHING; a body answering a change follows nothing either.
    func testWhichBodyFollows() {
        XCTAssertNil(LayoutBody.none.spring)
        XCTAssertFalse(LayoutBody.none.follows)
        XCTAssertFalse(LayoutBody.onChange().follows)
        XCTAssertTrue(LayoutBody.followsLayout().follows)
    }

    // MARK: - What the layout answers

    /// THE LAYOUT ANSWERS EACH VIEW THE BODY THE VIEW SAYS ITSELF, and none for a view that says nothing: its
    /// layout's bodies decide that one, on the host.
    func testTheLayoutAnswersEachViewsOwnBody() {
        let (items, phase) = (State(wrappedValue: [0, 1, 2]), State(wrappedValue: 0.0))
        let own = LayoutBody.followsLayout(response: .milliseconds(420), damping: 0.6)

        _ = bench.laid(Renders(), { self.row(items, phase: phase, bodies: .onChange(response: self.quick), own: own) })
        XCTAssertEqual(bench.answer.children.map(\.body), [own, nil, nil])

        _ = bench.laid(Renders(), { self.row(items, phase: phase, bodies: .onChange(response: self.quick), own: LayoutBody.none) })
        XCTAssertEqual(bench.answer.children.map(\.body), [LayoutBody.none, nil, nil], "a view saying none says so")
    }

    /// WHAT A LAYOUT SAYS FOR EVERY VIEW IS A MEMBER OF ITS CONTRACT, written on its element as any layout's.
    func testALayoutsBodiesAreWrittenOnItsElement() throws {
        let (items, phase) = (State(wrappedValue: [0, 1]), State(wrappedValue: 0.0))
        let renders = Renders()

        let said = renders.render(row(items, phase: phase, bodies: .onChange(response: quick)))
        let layout = try XCTUnwrap(said.first(.placementLayout))
        XCTAssertEqual(
            layout.properties[LayoutContract.layoutBodies.token].flatMap(LayoutBody.init(memberValue:)), .onChange(response: quick))

        let stack = renders.renderFromScratch(VStack { Text("row") }.layoutBodies(.none).node)
        XCTAssertEqual(
            stack.first(.stack)?.properties[LayoutContract.layoutBodies.token].flatMap(LayoutBody.init(memberValue:)),
            LayoutBody.none)
    }
}
