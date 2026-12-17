// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class RowTests: XCTestCase {
    func testResizeKeepsIdentityAndExpectationNamesItsStep() async throws {
        var layout = TestLayout(size: Size(width: 320, height: 640))
        layout.measure("name") { _ in TestMeasure(size: Size(width: 112, height: 32)) }
        let window = try await TestWindow(configuration: .init(layout: layout)) {
            VStack { Text("Ada").accessibilityIdentifier("name") }.accessibilityIdentifier("card")
        }
        let name = try window.element("card").element("name")
        let generation = try name.presentation().generation
        try name.expect(TextElementContract.text, "Ada")
        XCTAssertThrowsError(try name.expect(TextElementContract.text, "Eva")) { error in
            for part in ["Step 2", "card", "name", "text", "Ada", "Eva"] {
                XCTAssertTrue(String(describing: error).contains(part))
            }
        }
        try await window.resize(to: Size(width: 640, height: 320))
        XCTAssertEqual(try name.presentation().generation, generation)
        XCTAssertEqual(try name.frame().height, 32)
        try await window.close()
    }

    func testScrollChangesTheSetOfMountedRows() async throws {
        let list = Control<ItemsView<Int>>()
        let window = try await TestWindow {
            VStack {
                ItemsView(Array(0..<50000)) { i in Text("Item \(i)").accessibilityIdentifier("item.\(i)") }
                    .height(120).control(list)
                Button("End", policy: .ignoreWhileRunning) { try await list.scroll(to: 49999) }.accessibilityIdentifier("end")
            }
        }
        XCTAssertEqual(try window.count("item.0"), 1)
        XCTAssertEqual(try window.count("item.49999"), 0)
        try await window.element("end").perform(.activate)
        XCTAssertEqual(try window.count("item.49999"), 1)
        XCTAssertEqual(try window.count("item.0"), 0)
        try await window.close()
    }

    /// A list with entries its parent gave no height says so once the page settles; an empty one does not, nor one
    /// its author folded to nought on purpose.
    func testAListItsParentGaveNoHeightReportsOnceAfterSettling() async throws {
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 321, height: 640)))) {
            VStack {
                VStack { ItemsView([1]) { _ in Text("One") } }.height(0)
                VStack { ItemsView([Int]()) { _ in Text("Empty") } }.height(0)
                ItemsView([2]) { _ in Text("Folded") }.height(0)
            }
        }
        try await window.flush()
        XCTAssertEqual(window.complaints.filter { $0.code == .emptyViewport }.count, 1)
        try await window.close()
    }

    func testTheLastFieldTakesFocusOnlyAfterItsRecordArrives() async throws {
        let list = Control<ItemsView<Int>>()
        let field = Control<TextField>()
        let word = State(wrappedValue: "")
        let ids = State(wrappedValue: Array(0..<50_000))
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                ItemsView(ids.wrappedValue) { id in
                    if id == 49_999 {
                        TextField(word.projectedValue).control(field).accessibilityIdentifier("email.49999")
                    } else { Text("Item \(id)") }
                }.height(120).control(list)
                Button("End", policy: .ignoreWhileRunning) { try await list.scroll(to: 49_999) }
                    .accessibilityIdentifier("end")
                Button("Focus", policy: .ignoreWhileRunning) { _ = try await field.focus() }
                    .accessibilityIdentifier("focus")
            }
        }
        XCTAssertEqual(try window.count("email.49999"), 0)
        try await window.element("end").perform(.activate)
        let email = try window.element("email.49999")
        try await window.element("focus").perform(.activate)
        XCTAssertTrue(try email.hasFocus())
        try await email.perform(.type("Ada"))
        XCTAssertEqual(word.wrappedValue, "Ada")
        ids.wrappedValue.removeLast()
        try await window.flush()
        XCTAssertThrowsError(try email.value(TextElementContract.text))
        try await window.close()
    }

    func testVisibleIDsExcludeBuffersAndAnchorSurvivesPrependingAndRemoval() async throws {
        let ids = State(wrappedValue: Array(50..<100))
        var reports: [[Int]] = []
        let layout = TestLayout(size: Size(width: 180, height: 88))
        let window = try await TestWindow(configuration: .init(layout: layout)) {
            ItemsView(ids.wrappedValue) { id in
                Text("Record \(id)").height(44)
            }.onVisibleItemsChanged { reports.append($0) }.preservesScrollPosition(true)
        }
        XCTAssertEqual(reports.last, [50, 51])
        let recorded = reports.count
        ids.wrappedValue = Array(0..<100)
        try await window.flush()
        XCTAssertEqual(reports.last, [50, 51])
        XCTAssertEqual(reports.count, recorded)
        ids.wrappedValue.remove(at: 50)
        try await window.flush()
        XCTAssertEqual(reports.last, [51, 52])
        ids.wrappedValue = []
        try await window.flush()
        XCTAssertEqual(reports.last, [])
        try await window.close()
    }

    func testVisibleRow() async throws {
        let done = State(wrappedValue: false)
        let window = try await TestWindow(motionLaw: .none) {
            ItemsView([1]) { id in
                Toggle("Done", isOn: done.projectedValue)
                    .accessibilityIdentifier("todo.\(id)")
            }
            .height(240)
            .accessibilityIdentifier("list")
        }
        _ = try window.element("list")
        try await window.element("todo.1").perform(.toggle)
        XCTAssertTrue(done.wrappedValue)
        try await window.close()
    }
}
