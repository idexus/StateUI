// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A key the user presses while an input method composes words in a field is the input method's: the window's key
/// monitor leaves it, though the field names it.
@MainActor
final class AppKitKeyCompositionTests: XCTestCase {
    @MainActor private final class Heard {
        var keys: [Key] = []
    }

    func testAKeyWhileWordsAreComposedIsTheInputMethods() throws {
        let driver = AppKitDriver()
        defer { driver.close() }
        let heard = Heard()
        let tree = driver.start(clock: nil, reducesMotion: true) {
            TextField("").onKeyPressed([.downArrow]) { press in heard.keys.append(press.key) }.id("field")
        }
        let field = try XCTUnwrap(tree.root?.first(id: .named("field")))
        try driver.perform(.focus, on: field)
        let window = try XCTUnwrap(driver.windows.first)
        for _ in 0..<20 {
            guard !(window.firstResponder is NSTextView) else { break }
            driver.turn()
        }
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView, "the field holds the keyboard")
        let down = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, characters: "\u{F701}", charactersIgnoringModifiers: "\u{F701}", isARepeat: false,
            keyCode: 125))

        editor.setMarkedText(
            "か", selectedRange: NSRange(location: 1, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
        XCTAssertTrue(editor.hasMarkedText(), "an input method composes")
        XCTAssertNotNil(AppKitWindow.offered(down), "the window leaves the key to the input method")
        XCTAssertEqual(heard.keys, [], "the field hears nothing while the words are composed")

        editor.unmarkText()
        XCTAssertNil(AppKitWindow.offered(down), "the words committed, the field takes the key")
        driver.turn()
        XCTAssertEqual(heard.keys, [.downArrow])
    }

    /// A key no field names, pressed while words are composed, is the input method's too: a button's bare Escape
    /// presses nothing - offered as AppKit offers it, to the window's monitor and then its key equivalents.
    func testAShortcutWhileWordsAreComposedIsTheInputMethods() throws {
        let driver = AppKitDriver()
        defer { driver.close() }
        let heard = Heard()
        let tree = driver.start(clock: nil, reducesMotion: true) {
            VStack {
                TextField("").id("field")
                Button("Cancel") { heard.keys.append(.escape) }.role(.cancel)
            }
        }
        let field = try XCTUnwrap(tree.root?.first(id: .named("field")))
        try driver.perform(.focus, on: field)
        let window = try XCTUnwrap(driver.windows.first)
        for _ in 0..<20 {
            guard !(window.firstResponder is NSTextView) else { break }
            driver.turn()
        }
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView, "the field holds the keyboard")
        let escape = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53))
        let pressed = { (event: NSEvent) -> Bool in
            guard let offered = AppKitWindow.offered(event) else { return true }
            return window.performKeyEquivalent(with: offered)
        }

        editor.setMarkedText(
            "か", selectedRange: NSRange(location: 1, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
        XCTAssertFalse(pressed(escape), "the window leaves Escape to the input method")
        driver.turn()
        XCTAssertEqual(heard.keys, [], "the cancel button stays as it was")

        editor.unmarkText()
        XCTAssertTrue(pressed(escape), "the words committed, Escape is the button's")
        driver.turn()
        XCTAssertEqual(heard.keys, [.escape])
    }
}
#endif
