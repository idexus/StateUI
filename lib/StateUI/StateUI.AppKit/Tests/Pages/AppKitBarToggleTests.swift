// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A setting on the window's bar as AppKit holds it: a toolbar's item holds no state of its own, so its look says it.
@MainActor
final class AppKitBarToggleTests: XCTestCase {
    /// ONE PICTURE STANDS OUT WHILE ON, TWO SAY IT THEMSELVES: a setting with one picture both ways is prominent while
    /// on and plain while off; one with an `off:` picture is plain both ways, its picture changing with it.
    func testOnePictureStandsOutWhileOnAndTwoSayItThemselves() throws {
        let one = State(wrappedValue: true)
        let two = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar {
                        ToolbarToggle("Ruler", isOn: one.projectedValue).icon("test_dot.png")
                        ToolbarToggle("Grid", isOn: two.projectedValue).icon(on: "test_wide.png", off: "test_dot.png")
                    }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let toolbar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting.toolbar
        func style(_ label: String) -> NSToolbarItem.Style? { toolbar.items.first { $0.label == label }?.style }

        XCTAssertEqual(style("Ruler"), .prominent, "one picture, on")
        XCTAssertEqual(style("Grid"), .plain, "two pictures, on")

        one.wrappedValue = false
        two.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertEqual(style("Ruler"), .plain, "one picture, off")
        XCTAssertEqual(style("Grid"), .plain, "two pictures, off")
    }
}
