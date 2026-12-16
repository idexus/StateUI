// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class RecordDetailTests: XCTestCase {
    func testBehavior() async throws {
        let window = try await TestWindow { RecordDetail() }
        try await window.element("show.10").perform(.activate)
        try window.element("detail").expect(TextElementContract.text, "Record 10")
        try await window.element("remove").perform(.activate)
        try window.element("detail").expect(TextElementContract.text, "No selection")
        XCTAssertEqual(try window.count("show.20"), 1)
        try await window.close()
    }
}
