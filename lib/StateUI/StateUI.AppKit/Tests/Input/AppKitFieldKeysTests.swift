// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A key reaches the field holding the keyboard while the field stands: one kept as it leaves takes none, and the
/// key goes on to whatever else would take it.
@MainActor
final class AppKitFieldKeysTests: XCTestCase {
    @MainActor private final class Heard {
        var field: [Key] = []
        var cancelled = 0
    }

    /// A field naming Escape leaves with an exit the standing clock keeps from ending: Escape is the way out's, as
    /// AppKit offers it - to the window's monitor, then its key equivalents.
    func testAFieldKeptAsItLeavesLeavesEscapeToTheWayOut() throws {
        let driver = AppKitDriver()
        defer { driver.close() }
        let heard = Heard()
        let shown = State(wrappedValue: true)
        let tree = driver.start(clock: DriverClock(), reducesMotion: false) {
            VStack {
                if shown.wrappedValue {
                    TextField("").onKeyPressed([.escape]) { press in heard.field.append(press.key) }
                        .transition(Transition(enter: .identity, exit: .opacity))
                        .motionLaw(.eased(.milliseconds(600), curve: .linear))
                        .id("field")
                }
                Button("Cancel") { heard.cancelled += 1 }.role(.cancel)
            }
        }
        let field = try XCTUnwrap(tree.root?.first(id: .named("field")))
        try driver.perform(.focus, on: field)
        let window = try XCTUnwrap(driver.windows.first)
        for _ in 0..<20 {
            guard !(window.firstResponder is NSTextView) else { break }
            driver.turn()
        }
        XCTAssertTrue(window.firstResponder is NSTextView, "the field holds the keyboard")
        let escape = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53))

        XCTAssertNil(AppKitWindow.offered(escape), "standing, the field takes Escape")
        driver.turn()
        XCTAssertEqual(heard.field, [.escape])

        shown.wrappedValue = false
        driver.turn()

        XCTAssertEqual(field.lifecycle, .exiting, "the clock stands: the field is kept as it leaves")
        XCTAssertTrue(window.firstResponder is NSTextView, "its editor still holds AppKit's focus")
        let offered = try XCTUnwrap(AppKitWindow.offered(escape), "the window's monitor leaves the key")
        XCTAssertTrue(window.performKeyEquivalent(with: offered), "Escape is the way out's")
        driver.turn()
        XCTAssertEqual(heard.field, [.escape], "the field that left hears nothing more")
        XCTAssertEqual(heard.cancelled, 1)
    }
}
#endif
