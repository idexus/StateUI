// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import XCTest

/// The model the galleries' scene keeps for its windows' editors: an entry is the handle of the field standing in
/// a window now, and a field that left takes its own entry alone.
@MainActor
final class WindowEditorsTests: XCTestCase {
    /// What the model said of a window: that no field of it is known, or what the call through its handle threw.
    private func asked(_ editors: WindowEditors, in window: WindowSession) async -> String {
        do {
            return try await editors.focusEditor(in: window) ? "took" : "declined"
        } catch {
            return "\(error)"
        }
    }

    /// A window nobody attached a field for has no editor, and one whose field left has none again.
    func testAWindowWithNoFieldHasNoEditor() async {
        let editors = WindowEditors()
        let window = WindowSession()
        let field = Control<TextField>()

        var said = await asked(editors, in: window)
        XCTAssertEqual(said, "\(WindowEditors.Failure.noEditor)")

        editors.attach(field, to: window)
        said = await asked(editors, in: window)
        XCTAssertEqual(said, "\(StateUIError.controlOnNoView)", "the entry is there: the call went to its handle")

        editors.detach(field, from: window)
        said = await asked(editors, in: window)
        XCTAssertEqual(said, "\(WindowEditors.Failure.noEditor)")
    }

    /// A cleanup that comes late - the farewell of a field another has replaced since - takes nothing of the
    /// field standing there now, and a window's cleanup takes nothing of another window's.
    func testALateCleanupTakesNothingOfTheFieldThatReplacedIt() async {
        let editors = WindowEditors()
        let window = WindowSession()
        let other = WindowSession()
        let first = Control<TextField>()
        let second = Control<TextField>()

        editors.attach(first, to: window)
        editors.attach(second, to: window)
        editors.attach(first, to: other)
        editors.detach(first, from: window)

        var said = await asked(editors, in: window)
        XCTAssertEqual(said, "\(StateUIError.controlOnNoView)", "the second field's entry stands")
        said = await asked(editors, in: other)
        XCTAssertEqual(said, "\(StateUIError.controlOnNoView)", "and so does the other window's")
    }
}
