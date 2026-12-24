// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class NoteReaderTests: XCTestCase {
    func testOpenAndReturn() async throws {
        let window = try await TestWindow(motionLaw: .none) { NoteReader() }
        XCTAssertEqual(try window.element("inbox").value(TextElementContract.text), "Inbox")

        try await window.element("read").perform(.activate)
        let note = try window.element("note")
        let noteID = try note.presentation().id
        XCTAssertEqual(try note.value(TextElementContract.text), "Note 7")
        XCTAssertEqual(try window.count("inbox", activeOnly: true), 0, "the heading is the root's, not the stack's")

        try await window.element("back").perform(.activate)
        XCTAssertNil(window.presentation(noteID))
        XCTAssertEqual(try window.element("inbox").value(TextElementContract.text), "Inbox")
        try await window.close()
    }
}
