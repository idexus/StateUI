// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

/// The Key presses sample's field takes the arrows and Escape while it holds the keyboard, and nothing takes them
/// while no field does.
@MainActor final class KeyPressSampleTests: XCTestCase {
    /// THE FIELD TAKES ITS KEYS: Down is taken, and Escape empties the field.
    func testTheFieldTakesTheArrowsAndEscape() async throws {
        let window = try await TestWindow(motionLaw: .none) { KeyPressSample() }
        let field = try window.element("keyPress.search")

        try await field.perform(.focus)
        try await field.perform(.type("bread"))
        // A key nothing takes fails the act: Down is the field's.
        try await window.perform(KeyPress(.downArrow))
        try await window.perform(KeyPress(.escape))
        XCTAssertEqual(try field.value(TextElementContract.text), "", "Escape empties the field")
        try await window.close()
    }

    /// WITH NO FIELD HOLDING THE KEYBOARD NOTHING TAKES A KEY: the sample's keys are the field's alone.
    func testNothingTakesAKeyWhileTheFieldHoldsNoKeyboard() async throws {
        let window = try await TestWindow(motionLaw: .none) { KeyPressSample() }

        do {
            try await window.perform(KeyPress(.downArrow))
            XCTFail("a view took the key")
        } catch {
            XCTAssertTrue("\(error)".contains("no active command or view took the key"), "\(error)")
        }
        try await window.close()
    }
}
