// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A state of two numbers, one of which a layout is placed by.
private struct Pair: LayoutParameters {
    var turn = 5.0
    var zoom = 2.0

    static var axes: [WritableKeyPath<Pair, Double>] { [\.turn, \.zoom] }
}

/// A layout placed by one number of a state of several, as the element running its program sees it: asked at that
/// number - the lane its parameters are registered on - whichever of the state's numbers it is.
/// Design: docs/design/host/layout.md#a-layout-program
@MainActor
final class ProgramFieldParametersTests: XCTestCase {
    private let bench = LayoutBench()

    /// IT IS ASKED AT ITS OWN NUMBER, NOT AT ITS STATE'S FIRST: the view stands where the number puts it, and the
    /// element's samples are that number alone.
    func testItIsAskedAtTheNumberItIsPlacedBy() throws {
        for (field, stands) in [(\Pair.turn, 5.0), (\Pair.zoom, 2.0)] {
            let pair = State(wrappedValue: Pair())
            let binding = pair.projectedValue[dynamicMember: field]
            let placed = bench.laid({
                PlacementLayout([0], parameters: binding) { Text("\($0)") } placements: { _, number in
                    [Placement(Rect(x: number * 10, y: 0, width: 10, height: 10))]
                }.node
            }, room: Rect(x: 0, y: 0, width: 400, height: 100))
            let layout = try XCTUnwrap(bench.element(.placementLayout))

            XCTAssertEqual(placed.map(\.bounds.x), [stands * 10], "placed by another number of its state")
            XCTAssertEqual(layout.programSamples, [stands], "its samples are its own number")
        }
    }
}
