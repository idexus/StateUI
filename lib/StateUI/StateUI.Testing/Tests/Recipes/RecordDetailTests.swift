// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class RecordDetailTests: XCTestCase {
    func testBehavior() async throws {
        let window = try await TestWindow { RecordDetail() }
        try await window.element("record.10").perform(.activate)
        try window.element("detail").expect(TextElementContract.text, "Record 10")
        try await window.perform(KeyPress(.downArrow))
        try window.element("detail").expect(TextElementContract.text, "Record 10")
        try await window.perform(KeyPress(.return))
        try window.element("detail").expect(TextElementContract.text, "Record 20")
        try await window.element("remove").perform(.activate)
        try window.element("detail").expect(TextElementContract.text, "No selection")
        XCTAssertEqual(try window.count("record.20"), 0)
        XCTAssertEqual(try window.count("record.10"), 1)
        try await window.close()
    }

    func testRemoveDeletesTheOpenRecordWhenAnotherIsSelected() async throws {
        let window = try await TestWindow { RecordDetail() }
        try await window.element("record.10").perform(.activate)
        try await window.perform(KeyPress(.downArrow))
        try window.element("detail").expect(TextElementContract.text, "Record 10")
        try await window.element("remove").perform(.activate)
        XCTAssertEqual(try window.count("record.10"), 0)
        XCTAssertEqual(try window.count("record.20"), 1)
        try window.element("detail").expect(TextElementContract.text, "No selection")
        try await window.close()
    }
}
