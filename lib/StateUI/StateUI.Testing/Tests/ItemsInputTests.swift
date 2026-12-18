// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class ItemsInputTests: XCTestCase {
    func testAnExplicitKeyHandlerPrecedesTheListAndTheMainButton() async throws {
        let selection = State<Int?>(wrappedValue: 1)
        var actions: [String] = []
        let window = try await TestWindow {
            VStack {
                ItemsView([1, 2]) { id in Text("Item \(id)") }
                    .selection(selection.projectedValue)
                    .onItemActivated { _ in actions.append("opened") }
                    .height(120).accessibilityIdentifier("list")
                    .onKeyPressed([.return]) { _ in actions.append("key") }
                Button("Save") { actions.append("saved") }.role(.primary)
            }
        }
        try await window.element("list").perform(.focus)
        try await window.perform(KeyPress(.return))
        XCTAssertEqual(actions, ["key"])
        try await window.close()
    }

    func testOnlyAnItemOpensAndACancelledPressDoesNot() async throws {
        var opened: [Int] = []
        let window = try await TestWindow {
            ItemsView([10, 20]) { id in Text("Row").accessibilityIdentifier("row.\(id)") }
                .header { Text("Header").accessibilityIdentifier("heading") }
                .onItemActivated { opened.append($0) }.height(180).accessibilityIdentifier("list")
        }
        try await window.element("heading").perform(.activate)
        XCTAssertFalse(try window.element("list").hasFocus())
        XCTAssertEqual(opened, [])
        let item = try window.element("row.10")
        try await item.perform(.pressDown(at: Point(x: 2, y: 3)))
        try await item.perform(.cancelPress)
        XCTAssertEqual(opened, [])
        try await item.perform(.pressDown(at: Point(x: 2, y: 3)))
        try await item.perform(.drag(to: Point(x: 2, y: 300)))
        try await item.perform(.lift)
        XCTAssertEqual(opened, [])
        try await item.perform(.pressDown(at: Point(x: 2, y: 3)))
        try await item.perform(.lift)
        XCTAssertEqual(opened, [10])
        try await window.close()
    }

    func testOpeningARowLeavesItsButtonAndTheWindowsMainActionAlone() async throws {
        let selection = State<Int?>(wrappedValue: nil)
        var opened: [Int] = []
        var clicks = 0
        let window = try await TestWindow {
            VStack {
                ItemsView([10, 20]) { value in
                    HStack {
                        Text("Item").accessibilityIdentifier("item.\(value)")
                        Button("More") { clicks += 1 }.accessibilityIdentifier("more.\(value)")
                    }
                }
                .selection(selection.projectedValue)
                .onItemActivated { opened.append($0) }
                .height(160).accessibilityIdentifier("list")
                Button("Save") { clicks += 100 }.role(.primary)
            }
        }
        try await window.element("more.10").perform(.activate)
        XCTAssertEqual(clicks, 1)
        XCTAssertNil(selection.wrappedValue)
        XCTAssertEqual(opened, [])
        try await window.element("item.20").perform(.tap(count: 2))
        XCTAssertTrue(try window.element("list").hasFocus())
        XCTAssertEqual(selection.wrappedValue, 20)
        XCTAssertEqual(opened, [20])
        try await window.perform(KeyPress(.upArrow))
        XCTAssertEqual(selection.wrappedValue, 10)
        XCTAssertEqual(opened, [20])
        try await window.perform(KeyPress(.return))
        XCTAssertEqual(opened, [20, 10])
        XCTAssertEqual(clicks, 1)
        try await window.close()
    }

    func testAFocusedListSelectsPastItsVisibleRowsBeforeReturnOpensOne() async throws {
        let selection = State<Int?>(wrappedValue: nil)
        var opened: [Int] = []
        let window = try await TestWindow {
            ItemsView(0..<100) { id in Text("Row").height(40).accessibilityIdentifier("row.\(id)") }
                .selection(selection.projectedValue).onItemActivated { opened.append($0) }
                .height(120).accessibilityIdentifier("list")
        }
        try await window.element("list").perform(.focus)
        try await window.perform(KeyPress(.return))
        XCTAssertEqual(opened, [])
        try await window.perform(KeyPress(.upArrow))
        XCTAssertEqual(selection.wrappedValue, 99)
        XCTAssertEqual(try window.count("row.99"), 1)
        try await window.perform(KeyPress(.return))
        XCTAssertEqual(opened, [99])
        try await window.close()
    }

    func testAListSelectingManyTogglesOnlyOnceAndReturnOpensNothing() async throws {
        let many = State<Set<Int>>(wrappedValue: [])
        var opened: [Int] = []
        let window = try await TestWindow {
            ItemsView([10, 20]) { id in Text("Row").accessibilityIdentifier("row.\(id)") }
                .selection(many.projectedValue).onItemActivated { opened.append($0) }.height(120)
        }
        try await window.element("row.10").perform(.tap(count: 2))
        XCTAssertEqual(many.wrappedValue, [10])
        try await window.perform(KeyPress(.return))
        XCTAssertEqual(opened, [])
        try await window.element("row.10").perform(.activate)
        XCTAssertTrue(many.wrappedValue.isEmpty)
        try await window.close()
    }
}
