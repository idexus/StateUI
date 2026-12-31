// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUIListReturnTests: XCTestCase {
    func testListReturnPrecedesEvenRepeatedWindowShortcuts() throws {
        try onUIThread {
            let driver = WinUIDriver()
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
            host.settle { !host.views(WinUITextView.self).isEmpty }
            try driver.perform(.focus, on: list)
            host.settle { (try? driver.focused(list)) == true }
            XCTAssertTrue(try driver.focused(list))
            let before = try XCTUnwrap(selected.wrappedValue)
            try driver.perform(.pressKeys(KeyboardShortcut(.return, modifiers: [])), on: list)
            host.settle { !actions.isEmpty }
            XCTAssertEqual(actions, ["row \(before)"], "The list takes Return before the window's shortcuts")
        }
    }
}
