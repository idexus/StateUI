// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A layout space handed to a child: its rectangles and its reserved regions in the child's own coordinates.
@MainActor
final class LayoutSpaceTests: XCTestCase {
    /// A room 800 by 600, its bars over the top 40, a hinge 20 wide down its middle.
    private let space = LayoutSpace(
        whole: Rect(x: 0, y: 0, width: 800, height: 600), safe: Rect(x: 0, y: 40, width: 800, height: 560),
        ground: Rect(x: 0, y: 0, width: 800, height: 600),
        regions: [ReservedRegion(kind: .occlusion, frame: Rect(x: 390, y: 0, width: 20, height: 600))])

    /// A CHILD CLEAR OF A REGION HOLDS NONE OF IT, its rectangles cut to it in its own coordinates.
    func testAChildClearOfARegionHoldsNone() {
        let left = space.localized(to: Rect(x: 0, y: 0, width: 390, height: 600))
        XCTAssertTrue(left.regions.isEmpty)
        XCTAssertEqual(left.safe, Rect(x: 0, y: 40, width: 390, height: 560))
        XCTAssertTrue(space.localized(to: Rect(x: 410, y: 0, width: 390, height: 600)).regions.isEmpty, "beyond it")
    }

    /// A CHILD ACROSS A REGION HOLDS THE PART OF IT MEETING THE CHILD, in the child's coordinates.
    func testAChildAcrossARegionHoldsItsPart() {
        let across = space.localized(to: Rect(x: 350, y: 100, width: 100, height: 200))
        XCTAssertEqual(across.regions, [ReservedRegion(kind: .occlusion, frame: Rect(x: 40, y: 0, width: 20, height: 200))])
        XCTAssertEqual(across.whole, Rect(x: 0, y: 0, width: 100, height: 200))
    }

    /// A CHILD WHOLLY UNDER THE BARS HOLDS WHAT IS SAFE AS AN EDGE BELOW IT: the safe area, which it does not meet,
    /// stands at its foot, nothing of it on any other side; one beside the room's right holds it at its left.
    func testAChildWhollyUnderTheBarsHoldsWhatIsSafeAsAnEdgeBelowIt() {
        XCTAssertEqual(space.localized(to: Rect(x: 100, y: 0, width: 200, height: 30)).safe,
                       Rect(x: 0, y: 30, width: 200, height: 0))
        XCTAssertEqual(space.localized(to: Rect(x: 820, y: 100, width: 50, height: 50)).safe,
                       Rect(x: 0, y: 0, width: 0, height: 50))
    }

    /// A REGION MOVED WITHOUT THE ROOM RESIZING IS ANOTHER SPACE: what was placed in the old one is placed again.
    func testARegionMovedIsAnotherSpace() {
        var moved = space
        moved.regions = [ReservedRegion(kind: .occlusion, frame: Rect(x: 300, y: 0, width: 20, height: 600))]
        XCTAssertNotEqual(moved, space)
        XCTAssertEqual(moved.whole, space.whole)
    }
}
