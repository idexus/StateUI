// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A RUN OF PLACEMENTS: where every view of a layout goes, as the layout's program hands it to the host - what the
// tree says of a placement layout, and how a run ranks its views.
//
// The types are in Types/Layout, Placements.swift and Placement.swift; the program is
// Core/Boundary/HostLayoutProgram.swift.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class PlacedRunTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    // MARK: - The tree

    /// A PLACEMENT LAYOUT DESCRIBES NO PLACEMENT AT ALL: it runs a layout program
    /// the host reads the run from, no state carries a place, and not one of
    /// the twelve properties is on any child - every view wrapped.
    func testAPlacementLayoutDescribesNothingAboutWhereItsViewsGo() {
        let renders = Renders()

        let patch = renders.render(
            PlacementLayout([1, 2], parameters: State(wrappedValue: 0.0).projectedValue) { Text("\($0)") } placements: { _, _ in [] }
                .id("run")
                .node)

        guard let placed = Self.layout(patch) else { return XCTFail("no layout was described") }

        XCTAssertNotNil(placed.program, "the layout runs a program")
        XCTAssertNil(placed.driven?[.area], "no state carries the run")
        XCTAssertNil(placed.driven?[.layoutFrame], "nor the room")
        XCTAssertEqual(placed.children.count, 2, "two views")

        for wrapper in placed.children.prefix(2) {
            XCTAssertEqual(wrapper.type, .grid, "every face is wrapped, shaded or not")

            for named in [PropertyKey.area, .opacity, .zIndex, .rotation, .scale] {
                XCTAssertNil(wrapper.properties[named], "\(named.name) is the number's to say")
            }
        }
    }

    /// A SHADED RUN WRAPS TWO, and the shade is the second - which is the
    /// whole of how the host finds one, both children being the library's.
    func testAShadedLayoutPutsTheShadeSecond() {
        let renders = Renders()

        let patch = renders.render(
            PlacementLayout([1], parameters: State(wrappedValue: 0.0).projectedValue) { Text("\($0)") } placements: { _, _ in [] }
                .shade {
                    Rectangle()
                        .fill(.black)
                }
                .id("run")
                .node)

        guard let wrapper = Self.layout(patch)?.children.first else {
            return XCTFail("no wrapper was described")
        }

        XCTAssertEqual(wrapper.children.count, 2)
        XCTAssertEqual(wrapper.children[1].type, .rectangle)
        XCTAssertNil(wrapper.children[1].properties[.opacity], "the shade's own fade is the number's")
    }

    /// The placement layout's element in a message.
    private static func layout(_ patch: HostPatch) -> HostPatch? {
        if patch.type == .placementLayout { return patch }

        for child in patch.children {
            if let found = layout(child) { return found }
        }

        return nil
    }

    /// A FEED IS THE HOST'S TO WRITE: what an element's own host measures is registered into the state one way,
    /// this side reading it.
    func testAFeedIsRegisteredAsTheHostsToWrite() {
        let room = State(wrappedValue: Rect(x: 0, y: 0, width: 0, height: 0))
        let renders = Renders()

        let patch = renders.render(Caliper().measured(into: room.projectedValue).id("caliper").node)

        XCTAssertEqual(
            patch.driven?[CaliperContract.measured.token],
            HostStateAttachment(state: room.number, direction: .in, door: .feed, laneKind: .number))
    }

    /// A DRAWING ORDER IS WRITTEN AS AN ORDER, never as the number the
    /// arithmetic answered: a run ranks its placements as it is built, so a z
    /// worked out from a value the user is MOVING - which answers something
    /// new on every frame, while the order it expresses changes only when two
    /// views actually swap - is carried as the same run until the picture
    /// really changes. Measured on a fifteen-card run as 720 writes becoming
    /// 305, for the same picture.
    func testARunCarriesTheRankRatherThanTheNumber() {
        func run(_ at: Double) -> [Int] {
            Placements((0..<3).map { index in
                Placement(
                    Rect(x: 0, y: 0, width: 40, height: 40),
                    zIndex: 1000 - Int(abs(Double(index) - at) * 100))
            })
            .places.map(\.zIndex)
        }

        XCTAssertEqual(run(0), [2, 1, 0], """
            the nearest view is drawn last, and what is carried is that \
            position rather than the thousand the arithmetic said
            """)

        XCTAssertEqual(
            run(0), run(0.2),
            "a value that moved without changing the order says the same run")

        XCTAssertNotEqual(
            run(0), run(1.2),
            "and one that swapped two views says a different one")
    }
}
