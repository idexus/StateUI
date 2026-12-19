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

    /// An editor's text view tells its composition as a field's text does.
    func testAKeyWhileWordsAreComposedInAnEditorIsTheInputMethods() throws {
        try onUIThread {
            let heard = Heard()
            let host = GTKRuntime.running { TextEditor("").onKeyPressed([.downArrow]) { heard.keys.append($0.key) } }
            defer { host.finish() }
            let window = try XCTUnwrap(host.windows.first)
            let editor = try XCTUnwrap(host.views(GTKTextEditorView.self).first).widget
            let text = try XCTUnwrap(Self.textView(in: editor), "the editor holds a text view")
            gtk_widget_grab_focus(text)
            GTKTestHost.pump(0.2)
            let down = KeyboardShortcut(.downArrow, modifiers: [])

            stateui_test_preedit_changed(UnsafeMutableRawPointer(text), "か")
            XCTAssertFalse(window.keys.pressForTesting(down), "the window leaves the key to the input method")
            XCTAssertEqual(heard.keys, [], "the editor hears nothing while the words are composed")

            stateui_test_preedit_changed(UnsafeMutableRawPointer(text), "")
            XCTAssertTrue(window.keys.pressForTesting(down), "the words committed, the editor takes the key")
            GTKTestHost.pump(0.1)
            XCTAssertEqual(heard.keys, [.downArrow])
        }
    }

    /// The text view at or under `widget`, first in the tree's order.
    @MainActor private static func textView(in widget: GTKWidget) -> GTKWidget? {
        if g_type_check_instance_is_a(widget.of(GTypeInstance.self), gtk_text_view_get_type()) != 0 { return widget }
        var child = gtk_widget_get_first_child(widget)
        while let each = child {
            if let found = textView(in: each) { return found }
            child = gtk_widget_get_next_sibling(each)
        }
        return nil
    }
}
