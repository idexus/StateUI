// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
import StateUI
import StateUITesting

@MainActor
final class FocusWithinTests: XCTestCase {
    func testValidationMovesTheKeyboardWithoutHelpFromTheTest() async throws {
        let field = Control<TextField>()
        let enabled = State(wrappedValue: true)
        var took = false
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                TextField("").control(field).isEnabled(enabled.projectedValue)
                Button("Save", policy: .ignoreWhileRunning) { took = try await field.focus() }
                    .accessibilityIdentifier("save")
                Button("Done", policy: .ignoreWhileRunning) { try await field.unfocus() }
                    .accessibilityIdentifier("done")
            }
        }
        let email = try window.element(field)
        let save = try window.element("save")
        XCTAssertFalse(try email.hasFocus())
        try await save.perform(.activate)
        XCTAssertTrue(took)
        XCTAssertTrue(try email.hasFocus())
        try await window.element("done").perform(.activate)
        XCTAssertFalse(try email.hasFocus())
        try await email.perform(.focus)
        enabled.wrappedValue = false
        try await window.flush()
        try await save.perform(.activate)
        XCTAssertFalse(took)
        XCTAssertFalse(try email.hasFocus())
        try await window.close()
    }

    func testMovingInsideAPanelReportsOnlyItsEntryAndExit() async throws {
        var changed: [Bool] = []
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                Grid {
                    TextField("First").accessibilityIdentifier("first")
                    TextField("Second").accessibilityIdentifier("second")
                }
                .onFocusWithinChanged { changed.append($0) }
                TextField("Outside").accessibilityIdentifier("outside")
            }
        }
        try await window.element("first").perform(.focus)
        try await window.element("second").perform(.focus)
        try await window.element("outside").perform(.focus)
        XCTAssertEqual(changed, [true, false])
        try await window.close()
    }
}
