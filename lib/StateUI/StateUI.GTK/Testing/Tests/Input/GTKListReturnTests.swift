// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

final class GTKListReturnTests: XCTestCase {
    func testListReturnPrecedesEvenRepeatedWindowShortcuts() throws {
        try onUIThread {
            let driver = GTKDriver()
            defer { driver.close() }
            let selected = State<Int?>(wrappedValue: 1)
            var actions: [String] = []
            let tree = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    ItemsView(0..<4) { Text("Row \($0)").height(44) }
                        .selection(selected.projectedValue)
                        .onItemActivated { actions.append("row \($0)") }.width(300).height(200).id("list")
                    Button("Save") { actions.append("save") }.role(.primary)
                    Button("Other") { actions.append("other") }.keyboardShortcut(.return, modifiers: [])
                }
            }
            let list = try XCTUnwrap(tree.root?.first(id: .named("list")))
            let host = try XCTUnwrap(driver.runtime)
            host.settle { !host.views(GTKTextView.self).isEmpty }
            try driver.perform(.focus, on: list)
            host.settle { (try? driver.focused(list)) == true }
            XCTAssertTrue(try driver.focused(list))
            let before = try XCTUnwrap(selected.wrappedValue)
            try driver.perform(.pressKeys(KeyboardShortcut(.return, modifiers: [])), on: list)
            host.settle { !actions.isEmpty }
            XCTAssertEqual(actions, ["row \(before)"], "The list takes Return before the window's shortcuts")
        }
    }

    /// A control shown after its window opened takes its shortcut at once, the window's bars untouched.
    func testAToggleShownLaterTakesItsShortcutAtOnce() throws {
        try onUIThread {
            let shown = State(wrappedValue: false)
            let on = State(wrappedValue: false)
            let driver = GTKDriver()
            defer { driver.close() }
            let tree = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    Text("Document")
                    Toggle("Ruler", isOn: on.projectedValue)
                        .keyboardShortcut("r")
                        .isVisible(shown.projectedValue)
                        .id("ruler")
                }
            }
            let host = try XCTUnwrap(driver.runtime)
            let ruler = try XCTUnwrap(tree.root?.first(id: .named("ruler")))
            let window = try XCTUnwrap(tree.root?.first(type: .window))
            let key = KeyboardShortcut("r")

            // The window come active shows its chrome again, which is no part of what a control shown later changes.
            host.settle { host.windows.first?.window.isActive == true }
            for _ in 0..<3 { host.step() }
            XCTAssertNil(KeyboardShortcuts.target(of: key, under: window))
            shown.wrappedValue = true
            host.settle { ruler.standsInSight }
            XCTAssertTrue(KeyboardShortcuts.target(of: key, under: window) === ruler)

            try driver.perform(.pressKeys(key), on: ruler)
            driver.turn()
            XCTAssertTrue(on.wrappedValue,
                          "the new shortcut waits for an unrelated chrome change")
        }
    }
}
