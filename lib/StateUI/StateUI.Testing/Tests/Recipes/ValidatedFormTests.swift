// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class ValidatedFormTests: XCTestCase {
    func testBehavior() async throws {
        let window = try await TestWindow { ValidatedForm() }
        try await window.element("save").perform(.activate)
        XCTAssertTrue(try window.element("name").hasFocus())
        try window.element("saved").expect(TextElementContract.text, "")
        try await window.element("name").perform(.type("Ada"))
        try await window.element("save").perform(.activate)
        try window.element("saved").expect(TextElementContract.text, "Ada")
        try await window.close()
    }

    func testARefusedSaveKeepsWhatWasSaved() async throws {
        let window = try await TestWindow { ValidatedForm() }
        let name = try window.element("name")
        try await name.perform(.type("Ada"))
        try await window.element("save").perform(.activate)
        try await name.perform(.type(""))
        try await window.element("save").perform(.activate)
        try window.element("saved").expect(TextElementContract.text, "Ada")
        try await window.close()
    }
}
