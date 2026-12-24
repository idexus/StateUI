// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

/// A test window given measures places a grid's cells and a wrapping stack's lines as every host does.
@MainActor final class PlacedLayoutTests: XCTestCase {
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
}
