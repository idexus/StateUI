// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

/// A test window given measures places a grid's cells and a wrapping stack's lines as every host does.
@MainActor final class PlacedLayoutTests: XCTestCase {
    func testACustomLayoutMeasuresItsChildrenBeforeTheFirstPlacement() async throws {
        var room = TestLayout(size: Size(width: 240, height: 320))
        room.measure("child") { _ in TestMeasure(size: Size(width: 80, height: 37)) }
        let window = try await TestWindow(configuration: .init(layout: room)) {
            VStack {
                Layout([0]) { _ in
                    Text("Child").accessibilityIdentifier("child")
                } placements: { context in
                    [Placement(context.bounds)]
                }
                .measure { context in context.subviews[0].sizeThatFits() }
                .accessibilityIdentifier("holder")
            }
        }
        XCTAssertEqual(try window.element("holder").frame().height, 37)
        XCTAssertEqual(try window.element("child").frame().height, 37)
        try await window.close()
    }

    func testAGridsCellsStandWhereItsRowsAndColumnsAre() async throws {
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 320, height: 200)))) {
            Grid {
                Rectangle().accessibilityIdentifier("name")
                Rectangle().gridColumn(1).accessibilityIdentifier("value")
                Rectangle().gridRow(1).gridColumnSpan(2).accessibilityIdentifier("foot")
            }
            .rows(.fixed(40), .fill)
            .columns(.fixed(100), .fill)
            .columnSpacing(20)
            .rowSpacing(10)
            .accessibilityIdentifier("grid")
        }

        XCTAssertEqual(try window.element("name").frame(), Rect(x: 0, y: 0, width: 100, height: 40))
        XCTAssertEqual(try window.element("value").frame(), Rect(x: 120, y: 0, width: 200, height: 40))
        XCTAssertEqual(try window.element("foot").frame(), Rect(x: 0, y: 50, width: 320, height: 150))
        try await window.close()
    }

    func testAWrappingStackBreaksItsLinesByTheRoomItHas() async throws {
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 250, height: 400)))) {
            VStack {
                HStack {
                    ForEach(0..<3) { index in
                        Rectangle().width(100).height(40).accessibilityIdentifier("card.\(index)")
                    }
                }
                .spacing(10)
                .wraps(true)
                Rectangle().height(20).accessibilityIdentifier("under")
            }
            .spacing(0)
        }

        XCTAssertEqual(try window.element("card.1").frame(), Rect(x: 110, y: 0, width: 100, height: 40))
        XCTAssertEqual(try window.element("card.2").frame(), Rect(x: 0, y: 50, width: 100, height: 40))
        XCTAssertEqual(try window.element("under").frame().y, 90, "the stack is as tall as its lines")

        try await window.resize(to: Size(width: 400, height: 400))
        XCTAssertEqual(try window.element("card.2").frame(), Rect(x: 220, y: 0, width: 100, height: 40))
        XCTAssertEqual(try window.element("under").frame().y, 40)
        try await window.close()
    }

    /// A cell in a scope of its own stands in the column it says.
    func testAnAnchoredCellKeepsItsGridColumn() async throws {
        let alternate = State(wrappedValue: false)
        let window = try await TestWindow(
            configuration: .init(
                layout: TestLayout(size: Size(width: 320, height: 200))),
            motionLaw: .none
        ) {
            Grid {
                Rectangle().accessibilityIdentifier("first")
                ViewScope {
                    if alternate.wrappedValue {
                        Text("Other")
                    } else {
                        Rectangle().gridColumn(1)
                            .accessibilityIdentifier("second")
                    }
                }
                .onCreated {}
            }
            .rows(.fill)
            .columns(.fixed(100), .fill)
            .columnSpacing(20)
        }

        let second = try window.element("second").frame()
        XCTAssertEqual(second.x, 120, "the grid placed the anchor in column zero")
        XCTAssertEqual(second.width, 200)
        try await window.close()
    }

    /// An overlay stands over the whole window, whichever view declares it.
    func testAnOverlayDeclaredInACellUsesTheWindowsRoom() async throws {
        let window = try await TestWindow(
            configuration: .init(
                layout: TestLayout(size: Size(width: 320, height: 200))),
            motionLaw: .none
        ) {
            Grid {
                Rectangle()
                Rectangle().gridColumn(1)
                    .overlays {
                        Rectangle().accessibilityIdentifier("cover")
                    }
            }
            .rows(.fill)
            .columns(.fixed(100), .fill)
            .columnSpacing(20)
        }

        let cover = try window.element("cover").frame()
        XCTAssertEqual(cover, Rect(x: 0, y: 0, width: 320, height: 200),
                       "the overlay filled its declaring cell")
        try await window.close()
    }

    /// A sheet stands over the window, whichever view presents it, and its overlays over the sheet.
    func testASheetPresentedByASmallViewHasTheWindowsRoom() async throws {
        let window = try await TestWindow(
            configuration: .init(layout: TestLayout(size: Size(width: 320, height: 200))), motionLaw: .none
        ) {
            VStack {
                Rectangle().width(40).height(20)
                    .sheet(isPresented: State(wrappedValue: true).projectedValue) {
                        Rectangle().accessibilityIdentifier("form")
                            .overlays { Rectangle().accessibilityIdentifier("cover") }
                    }
            }
        }
        let whole = Rect(x: 0, y: 0, width: 320, height: 200)
        XCTAssertEqual(try window.element("form").frame(), whole, "the sheet filled the view presenting it")
        XCTAssertEqual(try window.element("cover").frame(), whole)
        try await window.close()
    }

    /// One declared on a list stands too.
    func testAnOverlayDeclaredOnAListHasAFrame() async throws {
        let window = try await TestWindow(
            configuration: .init(
                layout: TestLayout(size: Size(width: 320, height: 200))),
            motionLaw: .none
        ) {
            ItemsView([1]) { Text("\($0)").height(40) }
                .overlays {
                    Rectangle().accessibilityIdentifier("cover")
                }
        }

        XCTAssertNoThrow(try window.element("cover").frame(),
                         "the list skipped its overlay")
        try await window.close()
    }

    /// An overlay declared on a list stands nowhere once its page is out of sight.
    func testAListsOverlayLosesItsFrameWithItsTab() async throws {
        let selected = State(wrappedValue: 0)
        let window = try await TestWindow(
            configuration: .init(layout: TestLayout(
                size: Size(width: 320, height: 200))),
            motionLaw: .none
        ) {
            TabView([0, 1]) { tab in
                if tab == 0 {
                    ItemsView([1]) { Text("\($0)").height(40) }
                        .overlays {
                            Rectangle().accessibilityIdentifier("cover")
                        }
                } else {
                    Text("Other")
                }
            }
            .selection(selected.projectedValue)
        }

        let cover = try window.element("cover")
        XCTAssertEqual(try cover.frame().width, 320)
        selected.wrappedValue = 1
        try await window.flush()
        XCTAssertEqual(try window.count("cover", activeOnly: true), 0)
        XCTAssertThrowsError(try cover.frame(),
                             "the hidden list's overlay kept the window's frame")

        selected.wrappedValue = 0
        try await window.flush()
        XCTAssertEqual(try cover.frame().width, 320)
        try await window.close()
    }

    /// A sheet a row presents stands over the window, measured or not as the row is.
    func testASheetHasAFrameAboveAnUnmeasuredRow() async throws {
        let shown = State(wrappedValue: false)
        let window = try await TestWindow(
            configuration: .init(layout: TestLayout(
                size: Size(width: 320, height: 200))),
            motionLaw: .none
        ) {
            ItemsView([1]) { _ in
                Text("Record").accessibilityIdentifier("row")
                    .sheet(isPresented: shown.projectedValue) {
                        Rectangle().accessibilityIdentifier("form")
                    }
            }
        }

        XCTAssertThrowsError(try window.element("row").frame())
        shown.wrappedValue = true
        try await window.flush()
        XCTAssertEqual(try window.element("form").frame(),
                       Rect(x: 0, y: 0, width: 320, height: 200))
        try await window.close()
    }
}
