// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class ReviewTests: XCTestCase {
    func testSelection() async throws {
        let window = try await TestWindow(motionLaw: .none) { ReviewDesk() }
        let note = try window.element("note")
        let status = try window.element("status")
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 0, changes 0")

        try await note.perform(.selectText(TextSelection(start: 1, count: 1)))
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 1, changes 1")

        try await window.element("end").perform(.activate)
        XCTAssertEqual(try note.value(TextInputContract.selection), TextSelection(start: 3))
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 0, changes 1")

        try await note.perform(.selectText(TextSelection(start: 0, count: 2)))
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 2, changes 2")
        try await window.element("end").perform(.activate)
        XCTAssertEqual(try status.value(TextElementContract.text), "Selected 0, changes 2")
        try await window.close()
    }
}
