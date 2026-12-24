// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

/// Buttons opening their menus by a click, with their arrow and without, and a button with its context menu.
private struct MenuButtonsPage: View {
    var body: some View {
        VStack {
            Menu("Share") { Button("Mail") }
            Menu("More") { Button("Mail") }.showsMenuArrow(false)
            Button("Save") {}.contextMenu { Button("Save as") }
        }
    }
}

/// A page whose bar holds a button of each way to open a menu: split, its click with its arrow and without, held.
private struct MenuActionsPage: View {
    var body: some View {
        Text("Actions").pageTitle("Actions").toolbar {
            Button("Save") {}.menu { Button("Save a copy") }
            Menu("Sort") { Button("A to Z") }
            Menu("Share") { Button("Mail") }.showsMenuArrow(false)
            Button("Keep") {}.contextMenu { Button("Keep a copy") }
        }
    }
}

final class WinUIButtonMenuTests: XCTestCase {
    /// A button is WinUI's control for how it opens its menu: a DropDownButton showing its arrow, a Button opening
    /// its flyout with none, and a Button with its context menu, its click opening nothing.
    func testAButtonIsMadeAsItOpensItsMenu() {
        onUIThread {
            let host = WinUIRuntime.running { MenuButtonsPage() }
            let buttons = host.views(WinUIButtonView.self)

            XCTAssertEqual(buttons.map(\.menus), ["Mail", "Mail", "Save as"])
            XCTAssertEqual(buttons.map { Self.read($0, "showsMenuArrow") }, ["1", "0", "0"], "the arrow")
            XCTAssertEqual(buttons.map { Self.read($0, "opensFlyout") }, ["1", "1", "0"], "what the click opens")
        }
    }

    /// WinUI turns a checked item over as it is chosen: a setting of the menu bar whose turn the program takes back is shown
    /// as the tree says.
    func testASettingOfTheMenuBarTakenBackIsShownUnchecked() throws {
        try onUIThread {
            let ruler = State(wrappedValue: false)
            var heard: [Bool] = []
            let host = WinUIRuntime.running {
                Text("Page").menuBar {
                    Menu("View") {
                        Toggle("Ruler", isOn: ruler.projectedValue)
                            .onToggled { heard.append($0); ruler.wrappedValue = false }
                    }
                }
            }
            let window = try XCTUnwrap(host.window)
            host.settle { window.menuBarStands }
            let checked = { WinUIStrings.read { stateui_winui_menus_items(window.menuBar.handle, "checked", $0, $1) } }
            XCTAssertEqual(checked(), "0")

            for turn in 1...2 {
                stateui_winui_menus_choose(window.menuBar.handle, 0)
                host.settle { heard.count == turn }
                for _ in 0..<4 { host.step() }
                XCTAssertEqual(checked(), "0", "checked, though its state is off")
            }
            XCTAssertEqual(heard, [true, true])
        }
    }

    /// A bar's button is WinUI's control for how it opens its menu: a split one a SplitButton - its click its own,
    /// its arrow the menu's - one whose click opens it with its arrow a DropDownButton, beside WinUI's bar buttons
    /// for a click with none and for a held one.
    func testABarsButtonIsMadeAsItOpensItsMenu() throws {
        try onUIThread {
            let host = WinUIRuntime.running { MenuActionsPage() }
            let titleBar = try XCTUnwrap(host.window?.titleBar)
            let opens = (0..<4).map { place in
                WinUIStrings.read { stateui_winui_read(titleBar.handle, "action \(place) menuOpens", $0, $1) }
            }

            XCTAssertEqual(opens, ["split", "arrow", "click", "longPress"])
        }
    }

    /// A bar's button behind "more" whose menu holds nothing is WinUI's bar button acting alone, no flyout on it; one
    /// whose menu holds an entry opens its flyout there.
    func testABarsButtonWhoseMenuHoldsNothingActsAloneBehindMore() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Text("Actions").pageTitle("Actions").toolbar {
                    Button("Save") {}.menu {}.placement(at: .overflow)
                    Button("Share") {}.menu { Button("Mail") {} }.placement(at: .overflow)
                }
            }
            let titleBar = try XCTUnwrap(host.window?.titleBar)
            let opens = (0..<2).map { place in
                WinUIStrings.read { stateui_winui_read(titleBar.handle, "action \(place) menuOpens", $0, $1) }
            }

            XCTAssertEqual(opens, ["", "click"], "Save acts alone; Share opens its flyout")
        }
    }

    func testAHeldButtonAndToggleKeepTheirOwnActionsAcrossAnInsertion() throws {
        try onUIThread {
            let before = State(wrappedValue: false)
            let option = State(wrappedValue: false)
            let heard = Received<String>()
            let host = WinUIRuntime.running {
                VStack {
                    Button("Save") {}
                        .menu {
                            if before.wrappedValue {
                                Button("New") { heard.values.append("new") }.id("new")
                            }
                            Button("Keep") { heard.values.append("keep") }.id("keep")
                        }
                        .contextMenu { Toggle("Pinned", isOn: option.projectedValue).id("pinned") }
                }
            }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            let keep = try XCTUnwrap(stateui_winui_menus_item(button.handle, 0))
            let toggle = try XCTUnwrap(stateui_winui_menus_item(button.handle, 1))
            defer { stateui_winui_release(keep); stateui_winui_release(toggle) }
            before.wrappedValue = true
            host.settle { button.menus.contains("New") }
            XCTAssertTrue(button.menus.contains("New"))
            stateui_winui_menus_choose_item(keep)
            host.settle { !heard.values.isEmpty }
            XCTAssertEqual(heard.values, ["keep"])
            stateui_winui_menus_choose_item(toggle)
            host.settle { option.wrappedValue || heard.values.count > 1 }
            XCTAssertTrue(option.wrappedValue)
            stateui_winui_menus_choose(button.handle, 0)
            host.settle { heard.values.last == "new" }
            XCTAssertEqual(heard.values, ["keep", "new"])
        }
    }

    func testReplacingAnEntryWithTheSameTitleDoesNotRetargetAnOldClick() throws {
        try onUIThread {
            let replaced = State(wrappedValue: false)
            let heard = Received<String>()
            let host = WinUIRuntime.running {
                Text(replaced.wrappedValue ? "Second" : "First")
                    .menuBar {
                        Menu("File") {
                            if replaced.wrappedValue {
                                Button("Open") { heard.values.append("new") }.id("new")
                            } else {
                                Button("Open") { heard.values.append("old") }.id("old")
                            }
                        }
                    }
            }
            let window = try XCTUnwrap(host.window)
            host.settle { window.menuBarStands }
            let bar = window.menuBar
            let old = try XCTUnwrap(stateui_winui_menus_item(bar.handle, 0))
            defer { stateui_winui_release(old) }
            replaced.wrappedValue = true
            host.settle { host.views(WinUITextView.self).contains { $0.text == "Second" } }
            XCTAssertTrue(host.views(WinUITextView.self).contains { $0.text == "Second" })
            stateui_winui_menus_choose_item(old)
            stateui_winui_menus_choose(bar.handle, 0)
            host.settle { !heard.values.isEmpty }
            XCTAssertEqual(heard.values, ["new"])
        }
    }

    /// A split button's context menu stands beside its flyout, each item running its own action.
    func testASplitButtonsMenuAndItsContextMenuRunTheirOwnItems() throws {
        try onUIThread {
            let heard = Received<String>()
            let host = WinUIRuntime.running {
                Button("Save") {}
                    .menu { Button("Save as") { heard.values.append("save as") } }
                    .contextMenu { Button("Copy") { heard.values.append("copy") } }
            }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)

            stateui_winui_menus_choose(button.handle, 0)
            host.settle { heard.values.count == 1 }
            stateui_winui_menus_choose(button.handle, 1)
            host.settle { heard.values.count == 2 }
            XCTAssertEqual(heard.values, ["save as", "copy"], "the flyout's item, then the context menu's")
        }
    }

    @MainActor private static func read(_ view: WinUIView, _ what: String) -> String {
        WinUIStrings.read { stateui_winui_read(view.handle, what, $0, $1) }
    }
}
