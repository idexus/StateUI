// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A layout placed by no parameters, as the element running its program sees it: placed from its room, asked again
/// when the room changes, with no state tied to its parameters and no channel.
/// Design: docs/design/host/layout.md#a-layout-program
@MainActor
final class ProgramNoLayoutParametersTests: XCTestCase {
    private let bench = LayoutBench()

    /// Two views side by side while the room holds both, else one under the other.
    private func tree() -> Node {
        PlacementLayout([0, 1]) { Text("\($0)") } placements: { context in
            let stacked = context.bounds.width < 200
            return (0..<2).map { index in
                let step = Double(index) * 100
                return Placement(Rect(x: stacked ? 0 : step, y: stacked ? step : 0, width: 100, height: 20))
            }
        }.node
    }

    /// PLACED FROM ITS ROOM AND AGAIN WHEN THE ROOM CHANGES, WITH NO STATE AND NO CHANNEL: the element ties
    /// nothing to its parameters, no channel moves it, and its views go one under the other in a narrower room.
    func testItIsPlacedFromItsRoomWithNoStateAndNoChannel() throws {
        let placed = bench.laid({ self.tree() }, room: Rect(x: 0, y: 0, width: 400, height: 100))
        let runtime = try XCTUnwrap(bench.runtime)
        let layout = try XCTUnwrap(bench.element(.placementLayout))

        XCTAssertEqual(placed.map(\.bounds.x), [0, 100], "side by side in the wider room")
        XCTAssertNil(layout.driven[.parameters], "no state is tied to its parameters")
        XCTAssertNil(bench.standing, "and no channel carries any")
        XCTAssertNil(layout.programSamples, "a layout no numbers move")

        layout.reportFrame([0, 0, 150, 100, 0, 0, 0, 0], in: runtime)
        bench.frames(2)
        XCTAssertEqual(bench.placed.map(\.bounds.y), [0, 100], "one under the other in the narrower room")
        XCTAssertFalse(HostBoundary.cyclesAsked, "nothing is left asking")
    }
}
