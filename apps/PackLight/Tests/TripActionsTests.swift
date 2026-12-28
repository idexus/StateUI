// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import PackLightUI
import StateUI
import StateUITesting
import XCTest

@MainActor final class TripActionsTests: XCTestCase {
    private func open(_ replies: TestResponses? = nil) async throws -> TestWindow {
        let room = TestLayout(size: Size(width: 940, height: 1100))
        return try await TestWindow(configuration: .init(layout: room, responses: replies),
                                    motionLaw: .none, clock: TestClock()) { MainPage() }
    }

    func testCopyRemoveAndUndoPreserveTheOriginalTrip() async throws {
        var replies = TestResponses()
        replies.confirm { question in
            XCTAssertTrue(question.title?.contains("Dolomites weekend (copy)") == true)
            return true
        }
        let window = try await open(replies)
        try window.element("trip.duplicate").send(.activate)
        try await window.flush()
        try window.element("trip.cover").expect(VisualElementContract.accessibilityLabel, "Dolomites weekend (copy)")
        try window.element("trip.remove").send(.activate)
        try await window.flush()
        try window.element("trip.cover").expect(VisualElementContract.accessibilityLabel, "Dolomites weekend")
        try window.element("undo").send(.activate)
        try await window.flush()
        try window.element("trip.cover").expect(VisualElementContract.accessibilityLabel, "Dolomites weekend (copy)")
        try await window.close()
    }

    func testSaveSendsAPortableListAndCancelledSaveChangesNothing() async throws {
        var replies = TestResponses()
        replies.saveFile { request in
            XCTAssertEqual(request.name, "PackLight.txt")
            let document = try XCTUnwrap(PackingFile(bytes: request.contents))
            XCTAssertEqual(Array(document.text.utf8), request.contents)
            XCTAssertTrue(document.text.contains("- [x] 2 × 750 g | Food & water | Water bottle"))
            return nil
        }
        let window = try await open(replies)
        try window.element("plus.4").send(.activate)
        try await window.flush()
        try window.element("trip.export").send(.activate)
        try await window.flush()
        XCTAssertEqual(try window.count("notice"), 0)
        try window.element("quantity.4").expect(TextElementContract.text, "2")
        try await window.close()
    }

    func testAnExportNoticeDoesNotDescribeANewlySelectedTrip() async throws {
        var replies = TestResponses()
        replies.saveFile { _ in TestResponses.file(named: "List.txt") }
        replies.confirm { _ in true }
        let window = try await open(replies)
        try window.element("trip.export").send(.activate)
        try await window.flush()
        try window.element("notice").expect(TextElementContract.text, "Exported Dolomites weekend.")
        try window.element("trip.remove").send(.activate)
        try await window.flush()
        try window.element("trip.cover").expect(VisualElementContract.accessibilityLabel, "Coastal walk")
        XCTAssertEqual(try window.count("notice"), 0)
        try await window.close()
    }

    func testUnavailableShareLeavesTheMenuUsable() async throws {
        let window = try await open()
        try window.element("trip.share").send(.activate)
        try await window.flush()
        try window.element("notice").expect(TextElementContract.text, "Sharing is unavailable. Try Copy list or Save list.")
        try window.element("trip.duplicate").send(.activate)
        try await window.flush()
        try window.element("trip.cover").expect(VisualElementContract.accessibilityLabel, "Dolomites weekend (copy)")
        XCTAssertEqual(try window.count("notice"), 0)
        try await window.close()
    }

    func testLimitAndUnitChangesKeepTheSamePackingList() async throws {
        let window = try await open()
        try window.element("limit").send(.activate)
        try await window.flush()
        try window.element("draft.grams").send(.type("4950"))
        try await window.flush()
        try window.element("save").send(.activate)
        try await window.flush()
        try window.element("status").expect(TextElementContract.text, "At limit")
        try window.element("units").send(.activate)
        try await window.flush()
        try window.element("weight").expect(TextElementContract.text, "10.91 lb / 10.91 lb")
        try window.element("quantity.4").expect(TextElementContract.text, "1")
        try await window.close()
    }

    func testInlineNoteCanBeCancelledAndSaved() async throws {
        let window = try await open()
        try window.element("edit.3").send(.activate)
        try await window.flush()
        let row = try window.element("row.3")
        try row.element("draft.note").send(.type("Borrowed"))
        try await window.flush()
        try window.element("cancel").send(.activate)
        try await window.flush()
        try window.element("edit.3").send(.activate)
        try await window.flush()
        try row.element("draft.note").expect(TextElementContract.text, "")
        try row.element("draft.note").send(.type("Borrowed"))
        try await window.flush()
        try window.element("save").send(.activate)
        try await window.flush()
        try window.element("search").send(.type("borrowed"))
        try await window.flush()
        XCTAssertEqual(try window.count("row.3"), 1)
        XCTAssertEqual(try window.count("row.1"), 0)
        try await window.close()
    }
}
