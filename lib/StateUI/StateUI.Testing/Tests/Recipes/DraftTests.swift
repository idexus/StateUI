// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class DraftTests: XCTestCase {
    func testEmpty() async throws {
        let draft = State(wrappedValue: "")
        let saved = State(wrappedValue: "")
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                TextField(draft.projectedValue).accessibilityIdentifier("draft")
                Button("Save") { saved.wrappedValue = draft.wrappedValue }
                    .isEnabled(!draft.wrappedValue.isEmpty)
                    .accessibilityIdentifier("save")
            }
        }
        let save = try window.element("save")
        XCTAssertEqual(try save.value(EnabledElementContract.isEnabled), false)
        try await window.element("draft").perform(.type("Ada"))
        XCTAssertEqual(try save.value(EnabledElementContract.isEnabled), true)
        try await save.perform(.activate)
        XCTAssertEqual(saved.wrappedValue, "Ada")
        try await window.close()
    }
}
