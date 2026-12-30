// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class NoteSearchTests: XCTestCase {
    func testSearchAndClearKeepArchivedNotesHidden() async throws {
        let window = try await TestWindow { NoteSearch() }
        let query = try window.element("query")
        try await query.perform(.type("mi"))
        try window.element("note.1").expect(TextElementContract.text, "Milk")
        for id in 2...5 {
            XCTAssertEqual(try window.count("note.\(id)"), 0)
        }
        try await query.perform(.type("powder"))
        try window.element("empty").expect(TextElementContract.text, "No notes with those words")
        try await query.perform(.type(""))
        XCTAssertEqual(try window.count("empty"), 0)
        try window.element("note.4").expect(TextElementContract.text, "Bread")
        XCTAssertEqual(try window.count("note.5"), 0)
        try await window.close()
    }

    func testSortingOnlyReordersTheMatches() async throws {
        var layout = TestLayout(size: Size(width: 320, height: 480))
        for id in ["query", "sort", "note.1", "note.2", "note.3", "note.4", "note.5"] {
            layout.measure(id) { _ in TestMeasure(size: Size(width: 160, height: 32)) }
        }
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) { NoteSearch() }
        let query = try window.element("query")
        let sort = try window.element("sort")
        let milk = try window.element("note.1")
        let almonds = try window.element("note.2")
        let lime = try window.element("note.3")
        try await query.perform(.type("l"))
        XCTAssertLessThan(try milk.frame().y, try almonds.frame().y)
        try await sort.perform(.toggle)
        XCTAssertLessThan(try almonds.frame().y, try lime.frame().y)
        XCTAssertLessThan(try lime.frame().y, try milk.frame().y)
        XCTAssertEqual(try window.count("note.4"), 0)
        XCTAssertEqual(try window.count("note.5"), 0)
        try await query.perform(.type(""))
        let bread = try window.element("note.4")
        XCTAssertLessThan(try almonds.frame().y, try bread.frame().y)
        XCTAssertLessThan(try bread.frame().y, try lime.frame().y)
        XCTAssertEqual(try window.count("note.5"), 0)
        try await sort.perform(.toggle)
        XCTAssertLessThan(try milk.frame().y, try almonds.frame().y)
        XCTAssertLessThan(try almonds.frame().y, try lime.frame().y)
        XCTAssertLessThan(try lime.frame().y, try bread.frame().y)
        try await window.close()
    }

    func testSpacesAloneShowAllActiveNotes() async throws {
        let window = try await TestWindow { NoteSearch() }
        try await window.element("query").perform(.type("  "))
        for id in 1...4 {
            XCTAssertEqual(try window.count("note.\(id)"), 1)
        }
        XCTAssertEqual(try window.count("note.5"), 0)
        try await window.close()
    }
}
