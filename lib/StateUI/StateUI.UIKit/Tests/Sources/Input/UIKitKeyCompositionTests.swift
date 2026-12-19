// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A key the user presses while an input method composes words in a field is the input method's: the window's root
/// offers none of the field's keys as its key commands, though the field names them.
@MainActor
final class UIKitKeyCompositionTests: XCTestCase {
    func testTheRootOffersNoFieldKeyWhileWordsAreComposed() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            TextField("").onKeyPressed([.downArrow]) { _ in }.id("field")
        }
        defer { host.finish() }
        host.startTurns()
        let field = try XCTUnwrap(
            (host.runtime.tree.root?.first(id: .named("field"))?.native as? UIKitElement)?.view as? UITextField)
        XCTAssertTrue(field.becomeFirstResponder())
        let root = try XCTUnwrap(host.userWindow?.rootViewController as? UIKitRootViewController)
        let down = KeyboardShortcut(.downArrow, modifiers: [])
        let offersDown = { root.keyCommands?.contains { UIKitShortcuts.shortcut(of: $0) == down } == true }
        XCTAssertTrue(offersDown(), "the field's key offered while words are typed")

        field.setMarkedText("か", selectedRange: NSRange(location: 1, length: 0))
        XCTAssertNotNil(field.markedTextRange, "an input method composes")
        XCTAssertFalse(offersDown(), "none offered while the words are composed")

        field.unmarkText()
        XCTAssertTrue(offersDown(), "the words committed, the field's key offered again")
    }
}
