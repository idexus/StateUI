// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class SelectionSourceTests: XCTestCase {
    func testUserRangeAndProgramSelectionHaveDifferentSources() async throws {
        let draft = State(wrappedValue: "A👩🏽‍💻B")
        let selection = State(wrappedValue: TextSelection(start: 0))
        var changes: [TextSelection] = []
        let window = try await TestWindow(motionLaw: .none) {
            TextEditor(draft.projectedValue)
                .selection(selection.projectedValue)
                .onSelectionChanged { range in changes.append(range) }
                .accessibilityIdentifier("editor")
        }
        let editor = try window.element("editor")
        let userRange = TextSelection(start: 1, count: 1)
        try await editor.perform(.selectText(userRange))
        XCTAssertEqual(selection.wrappedValue, userRange)
        XCTAssertEqual(changes, [userRange])
        let end = TextSelection(start: 3)
        selection.wrappedValue = end
        try await window.flush()
        try editor.expect(TextInputContract.selection, end)
        XCTAssertEqual(changes, [userRange])
        try await window.close()
    }
}
