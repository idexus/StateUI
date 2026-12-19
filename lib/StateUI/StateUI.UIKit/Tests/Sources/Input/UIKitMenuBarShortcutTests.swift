// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

@MainActor
final class UIKitMenuBarShortcutTests: XCTestCase {
    func testMenuBarDoesNotTakeAShortcutFromTheFocusedPanel() throws {
        let driver = UIKitDriver()
        defer { driver.close() }
        var chosen: [String] = []
        let tree = driver.start(clock: nil, reducesMotion: true) {
            HStack {
                VStack {
                    TextField("").id("editor")
                    Button("Save panel") { chosen.append("panel") }.keyboardShortcut("j").id("panel")
                }
                Text("Other")
            }
            .menuBar {
                Menu("File") { Button("Save document") { chosen.append("document") }.keyboardShortcut("j") }
            }
        }
        let host = try XCTUnwrap(driver.runtime)
        host.startTurns()
        host.settle { !host.menuBar.isEmpty }
        let field = try XCTUnwrap(tree.root?.first(id: .named("editor")))
        let native = try XCTUnwrap((field.native as? UIKitElement)?.view as? UITextField)
        XCTAssertTrue(native.becomeFirstResponder())
        let shortcut = KeyboardShortcut("j")
        let window = try XCTUnwrap(field.enclosing(type: .window))
        let panel = try XCTUnwrap(tree.root?.first(id: .named("panel")))
        XCTAssertIdentical(KeyboardShortcuts.target(of: shortcut, under: window, focused: field), panel)
        let menu = try XCTUnwrap(UIKitDriver.keyCommands(in: host.menuBar).first {
            UIKitShortcuts.shortcut(of: $0) == shortcut
        })
        try driver.perform(.pressKeys(shortcut), on: field)
        driver.turn()
        XCTAssertEqual(chosen, ["panel"])
        chosen.removeAll()
        let root = try XCTUnwrap(host.userWindow?.rootViewController as? UIKitRootViewController)
        root.chooseMenuEntry(menu)
        driver.turn()
        XCTAssertEqual(chosen, ["document"], "Choosing the menu explicitly still targets its own command")
    }
}
