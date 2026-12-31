// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

/// The Keyboard shortcut sample's button menu's entry takes its shortcut while its menu stays closed, with a field
/// typed into or none.
@MainActor final class ShortcutSampleTests: XCTestCase {
    /// A BUTTON MENU'S ENTRY TAKES ITS SHORTCUT: Command or Control with Shift and D chooses Duplicate, the menu
    /// closed, and again while the field is typed into.
    func testAButtonMenusEntryTakesItsShortcut() async throws {
        let window = try await TestWindow(motionLaw: .none) { ShortcutKeys() }
        let last = try window.element("shortcut.last")
        let note = try window.element("shortcut.note")

        try await window.perform(KeyPress("d", modifiers: [.primary, .shift]))
        XCTAssertEqual(try last.value(TextElementContract.text), "Pressed 1 time, last: Duplicate")

        try await note.perform(.focus)
        try await note.perform(.type("draft"))
        try await window.perform(KeyPress("d", modifiers: [.primary, .shift]))
        XCTAssertEqual(
            try last.value(TextElementContract.text), "Pressed 2 times, last: Duplicate", "the field typed into keeps it")
        try await window.close()
    }
}
