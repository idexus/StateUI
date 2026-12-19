// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CGTKTesting
import CStateUIGTK
@_spi(Host) import StateUI
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

/// A key the user presses while an input method composes words in a field is the input method's: the window's
/// capturing key controller, which hears a key before the field's input method, leaves it.
final class GTKKeyCompositionTests: XCTestCase {
    @MainActor private final class Heard {
        var keys: [Key] = []
    }

    func testAKeyWhileWordsAreComposedIsTheInputMethods() throws {
        try onUIThread {
            let heard = Heard()
            let host = GTKRuntime.running { TextField("").onKeyPressed([.downArrow]) { heard.keys.append($0.key) } }
            defer { host.finish() }
            let window = try XCTUnwrap(host.windows.first)
            let entry = try XCTUnwrap(host.views(GTKTextFieldView.self).first).widget
            let words = try XCTUnwrap(gtk_editable_get_delegate(entry.opaque))
            gtk_widget_grab_focus(UnsafeMutablePointer(words))
            GTKTestHost.pump(0.2)
            let down = KeyboardShortcut(.downArrow, modifiers: [])

            stateui_test_preedit_changed(UnsafeMutableRawPointer(words), "か")
            XCTAssertFalse(window.keys.pressForTesting(down), "the window leaves the key to the input method")
            XCTAssertEqual(heard.keys, [], "the field hears nothing while the words are composed")

            stateui_test_preedit_changed(UnsafeMutableRawPointer(words), "")
            XCTAssertTrue(window.keys.pressForTesting(down), "the words committed, the field takes the key")
            GTKTestHost.pump(0.1)
            XCTAssertEqual(heard.keys, [.downArrow])
        }
    }
}
