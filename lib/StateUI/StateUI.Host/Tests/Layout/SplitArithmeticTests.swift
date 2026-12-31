// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost

@MainActor
final class SplitArithmeticTests: XCTestCase {
    func testLocalScrollCanReachBothEndsOfAChildThatOverflowsToTheLeft() {
        let pane = SplitPanePlacement(slot: Rect(x: 30, y: 40, width: 50, height: 60),
                                      child: Rect(x: 10, y: 45, width: 70, height: 70))
        XCTAssertEqual(pane.content, Rect(x: 0, y: 5, width: 70, height: 70))
        XCTAssertEqual(pane.extent, Size(width: 70, height: 75))
        XCTAssertEqual(pane.offset, Point(x: 20, y: 0))
    }

    /// A pane the user scrolled keeps its position as its aligned offset moves: scrolled to 40 while the offset
    /// moves from 100 to 110, it stands at 50; a pane aligned for the first time stands at its offset.
    func testAScrolledPaneMovesByTheChangeOfItsAlignedOffset() {
        let pane = SplitPanePlacement(slot: Rect(x: 110, y: 0, width: 50, height: 60), child: Rect(x: 0, y: 0, width: 160, height: 60))
        XCTAssertEqual(pane.offset, Point(x: 110, y: 0))
        XCTAssertEqual(pane.offset(following: Point(x: 40, y: 0), from: Point(x: 100, y: 0)), Point(x: 50, y: 0))
        XCTAssertEqual(pane.offset(following: Point(x: 40, y: 0), from: nil), Point(x: 110, y: 0))
    }

    func testPaneAndDividerFramesMirrorInsidePaddedBounds() {
        let items = [Child(ideal: Size(width: 5, height: 5)), Child(ideal: .zero, isShown: false),
                     Child(ideal: Size(width: 10, height: 6))]
        let ids = [ElementID.numbered(1), .numbered(2), .numbered(3)]
        let bounds = Rect(x: 40, y: 10, width: 120, height: 50)
        let padding = Insets(start: 7, top: 2, end: 11, bottom: 4)
        var sizing = SplitSizing()
        let rtl = SplitArithmetic.places(of: items, ids: ids, lengths: [.fixed(20), .fill, .fill],
            orientation: .horizontal, divider: 2, sizing: &sizing, padding: padding, in: bounds, direction: .rightToLeft)
        XCTAssertEqual(rtl.slots, [Rect(x: 133, y: 12, width: 20, height: 44), nil, Rect(x: 51, y: 12, width: 80, height: 44)])
        XCTAssertEqual(rtl.children, rtl.slots)
        XCTAssertEqual(rtl.dividers, [Rect(x: 131, y: 12, width: 2, height: 44)])
        XCTAssertEqual(rtl.allocation.logicalDelta(5, direction: .rightToLeft), -5)
    }

    func testNestedWordsAreMeasuredAtTheirAssignedWidth() {
        let label = Child(ideal: Size(width: 120, height: 10), wraps: true)
        let size = SplitArithmetic.size(of: [label, label], ids: [.named("left"), .named("right")],
            lengths: [.fixed(30), .fill], orientation: .horizontal, divider: 8, sizing: SplitSizing(),
            padding: Insets(0), width: 98)
        XCTAssertEqual(size, Size(width: 98, height: 40))
    }

    func testTheParentAndOnlyTheFixedSlotNeedingMoreRoomReportDifferentOverflow() {
        var first = Child(ideal: .zero)
        first.values.minimumWidth = 140
        first.values.minimumHeight = 80
        var second = Child(ideal: .zero)
        second.values.minimumWidth = 200
        var sizing = SplitSizing()
        let small = SplitArithmetic.places(of: [first, second], ids: [.numbered(1), .numbered(2)],
            lengths: [.fixed(100), .fill], orientation: .horizontal, divider: 8, sizing: &sizing,
            padding: Insets(0), in: Rect(x: 0, y: 0, width: 300, height: 60), direction: .leftToRight)
        XCTAssertEqual(small.extent, Size(width: 308, height: 80))
        XCTAssertEqual(small.slots[0], Rect(x: 0, y: 0, width: 100, height: 80))
        XCTAssertEqual(small.children[0], Rect(x: 0, y: 0, width: 140, height: 80))
        XCTAssertEqual(small.children[1], Rect(x: 108, y: 0, width: 200, height: 80))
    }

    func testVerticalSlotsHonorMarginsAndStatedSizesInsideTheirAllocatedRoom() {
        var first = Child(ideal: Size(width: 40, height: 12))
        first.values.margin = Insets(start: 2, top: 4, end: 3, bottom: 2)
        first.values.height = 12
        first.values.width = 10
        first.values.horizontal = 1
        let second = Child(ideal: Size(width: 2, height: 2))
        var sizing = SplitSizing()
        let placed = SplitArithmetic.places(of: [first, second], ids: [.numbered(1), .numbered(2)],
            lengths: [.automatic, .fill], orientation: .vertical, divider: 3, sizing: &sizing,
            padding: Insets(0), in: Rect(x: 0, y: 0, width: 25, height: 60), direction: .leftToRight)
        XCTAssertEqual(placed.slots, [Rect(x: 0, y: 0, width: 25, height: 18), Rect(x: 0, y: 21, width: 25, height: 39)])
        XCTAssertEqual(placed.children[0], Rect(x: 7, y: 4, width: 10, height: 12))
        XCTAssertEqual(placed.dividers, [Rect(x: 0, y: 18, width: 25, height: 3)])
        XCTAssertEqual(placed.allocation.logicalDelta(5, direction: .rightToLeft), 5)
    }
}

@MainActor
private struct Child: LayoutChild {
    let ideal: Size
    var isShown = true
    var wraps = false
    var values = LayoutValues()

    func size(offered width: Double?) -> Size {
        if wraps, let width, width > 0 {
            return values.sized(Size(width: min(ideal.width, width), height: ideal.height * (ideal.width / width).rounded(.up)))
        }
        return values.sized(ideal)
    }

    func firstBaseline(offered width: Double?) -> Double? { nil }
}
