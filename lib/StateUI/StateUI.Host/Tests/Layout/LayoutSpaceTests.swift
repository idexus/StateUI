// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A layout space handed to a child: its rectangles in the child's own coordinates.
@MainActor
final class LayoutSpaceTests: XCTestCase {
    /// A room 800 by 600, its bars over the top 40.
    private let space = LayoutSpace(
        whole: Rect(x: 0, y: 0, width: 800, height: 600), safe: Rect(x: 0, y: 40, width: 800, height: 560),
        ground: Rect(x: 0, y: 0, width: 800, height: 600))

    /// A CHILD HOLDS THE ROOM AS IT MEETS IT: its rectangles cut to it, in its own coordinates.
    func testAChildHoldsTheRoomAsItMeetsIt() {
        XCTAssertEqual(space.localized(to: Rect(x: 0, y: 0, width: 390, height: 600)).safe,
                       Rect(x: 0, y: 40, width: 390, height: 560))
        let across = space.localized(to: Rect(x: 350, y: 100, width: 100, height: 200))
        XCTAssertEqual(across.whole, Rect(x: 0, y: 0, width: 100, height: 200))
        XCTAssertEqual(across.safe, across.whole, "below the bars nothing stands over it")
    }

    /// A CHILD WHOLLY UNDER THE BARS HOLDS WHAT IS SAFE AS AN EDGE BELOW IT: the safe area, which it does not meet,
    /// stands at its foot, nothing of it on any other side; one beside the room's right holds it at its left.
    func testAChildWhollyUnderTheBarsHoldsWhatIsSafeAsAnEdgeBelowIt() {
        XCTAssertEqual(space.localized(to: Rect(x: 100, y: 0, width: 200, height: 30)).safe,
                       Rect(x: 0, y: 30, width: 200, height: 0))
        XCTAssertEqual(space.localized(to: Rect(x: 820, y: 100, width: 50, height: 50)).safe,
                       Rect(x: 0, y: 0, width: 0, height: 50))
    }
}
