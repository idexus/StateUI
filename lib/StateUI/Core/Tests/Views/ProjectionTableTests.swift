// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// What a context does with what is written on a view standing there, one table for every projection: it refuses only
/// what would silently break - a handler that never runs, a handle pointing nowhere, a sheet never shown; it leaves
/// out by name a facet it cannot draw, the command staying; and it carries what the made node has.
@MainActor
final class ProjectionTableTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What a context does with one thing written on a view.
    enum Verdict: Equatable {
        case carried
        case leftOut(String)
        case refused(String)
    }

    /// A row of the table: what is written, the context it stands in, the projection made, and the verdict owed.
    private struct Row {
        let written: String
        let context: String
        let made: Projection
        let verdict: Verdict
    }

    private static func inAMenu(_ button: Button) -> Projection {
        Button.entry(of: button.node, on: Node(contract: MenuItemContract.self))
    }

    private static func onABar(_ button: Button) -> Projection {
        Button.entry(of: button.node, on: Node(contract: ToolbarButtonContract.self))
    }

    private static func inAMenu(_ toggle: Toggle) -> Projection { toggle.entry(on: Node(contract: MenuToggleContract.self)) }

    private static func onABar(_ toggle: Toggle) -> Projection { toggle.entry(on: Node(contract: ToolbarToggleContract.self)) }

    private static func inAMenu(_ menu: Menu) -> Projection { Menu.entry(of: menu.node) }

    private static func onABar(_ text: Text) -> Projection { text.barWords(on: Node(contract: ToolbarLabelContract.self)) }

    private static func inAMenu(_ link: Link) -> Projection { Link.entry(of: link.node, on: Node(contract: MenuItemContract.self)) }

    private static func onABar(_ link: Link) -> Projection { Link.entry(of: link.node, on: Node(contract: ToolbarButtonContract.self)) }

    private var rows: [Row] {
        let on = State(wrappedValue: false)
        let shown = State(wrappedValue: false)
        return [
            // A window's role: no menu or bar has a default or a cancel action - the command stays.
            Row(written: "role", context: "Button in a menu", made: Self.inAMenu(Button("OK").role(.primary)),
                verdict: .leftOut("role")),
            Row(written: "role", context: "Button on a bar", made: Self.onABar(Button("Cancel").role(.cancel)),
                verdict: .leftOut("role")),
            // A button's own menu: a menu's entry opens none - the command stays; a bar's action opens it.
            Row(written: "menu", context: "Button in a menu", made: Self.inAMenu(Button("Share") {}.menu { Button("Mail") {} }),
                verdict: .leftOut("menu")),
            Row(written: "menu", context: "Button on a bar", made: Self.onABar(Button("Share") {}.menu { Button("Mail") {} }),
                verdict: .carried),
            // A context menu: a bar's button opens it on a held press; anywhere else there is no press to hold.
            Row(written: "contextMenu", context: "Button in a menu",
                made: Self.inAMenu(Button("Save") {}.contextMenu { Button("Copy") {} }), verdict: .leftOut("contextMenu")),
            Row(written: "contextMenu", context: "Button on a bar",
                made: Self.onABar(Button("Save") {}.contextMenu { Button("Copy") {} }), verdict: .carried),
            Row(written: "contextMenu", context: "Toggle in a menu",
                made: Self.inAMenu(Toggle("Ruler", isOn: on.projectedValue).contextMenu { Button("Copy") {} }),
                verdict: .leftOut("contextMenu")),
            Row(written: "contextMenu", context: "Toggle on a bar",
                made: Self.onABar(Toggle("Ruler", isOn: on.projectedValue).contextMenu { Button("Copy") {} }),
                verdict: .leftOut("contextMenu")),
            Row(written: "contextMenu", context: "Menu in a menu",
                made: Self.inAMenu(Menu("Sort") { Button("By name") {} }.contextMenu { Button("Reset") {} }),
                verdict: .leftOut("contextMenu")),
            Row(written: "contextMenu", context: "Text on a bar", made: Self.onABar(Text("Ready").contextMenu { Button("Copy") {} }),
                verdict: .leftOut("contextMenu")),
            // Being enabled: words on a bar are acted on by nobody - the rest stay.
            Row(written: "isEnabled", context: "Text on a bar", made: Self.onABar(Text("Ready").isEnabled(false)),
                verdict: .leftOut("isEnabled")),
            Row(written: "isEnabled", context: "Button in a menu", made: Self.inAMenu(Button("Save") {}.isEnabled(false)),
                verdict: .carried),
            // The name automation finds it by: every bar's item and menu's entry has one, the bar's words too.
            Row(written: "accessibilityIdentifier", context: "Text on a bar",
                made: Self.onABar(Text("Ready").accessibilityIdentifier("status")), verdict: .carried),
            Row(written: "accessibilityIdentifier", context: "Button in a menu",
                made: Self.inAMenu(Button("Save") {}.accessibilityIdentifier("save")), verdict: .carried),
            // Being shown from a state: the made node takes it, and its holder reads it as it is described.
            Row(written: "isVisible", context: "Button in a menu", made: Self.inAMenu(Button("Save") {}.isVisible(shown.projectedValue)),
                verdict: .carried),
            Row(written: "isVisible", context: "Toggle on a bar",
                made: Self.onABar(Toggle("Ruler", isOn: on.projectedValue).isVisible(shown.projectedValue)), verdict: .carried),
            Row(written: "isVisible", context: "Menu in a menu",
                made: Self.inAMenu(Menu("Sort") { Button("By name") {} }.isVisible(shown.projectedValue)), verdict: .carried),
            Row(written: "isVisible", context: "Text on a bar", made: Self.onABar(Text("Ready").isVisible(shown.projectedValue)),
                verdict: .carried),
            // What the core runs for any node in the tree runs for the made node: it is one.
            Row(written: "onCreated", context: "Button in a menu", made: Self.inAMenu(Button("Save") {}.onCreated {}),
                verdict: .carried),
            Row(written: "onChanged", context: "Text on a bar", made: Self.onABar(Text("Ready").onChanged(1) {}),
                verdict: .carried),
            Row(written: "onDestroying", context: "Toggle in a menu",
                made: Self.inAMenu(Toggle("Ruler", isOn: on.projectedValue).onDestroying {}), verdict: .carried),
            // The states a bar's action is in are heard there; a menu's entry is in none.
            Row(written: "onControlStateChanged", context: "Button on a bar",
                made: Self.onABar(Button("Save") {}.onControlStateChanged([.hovered]) { _ in }), verdict: .carried),
            Row(written: "onControlStateChanged", context: "Button in a menu",
                made: Self.inAMenu(Button("Save") {}.onControlStateChanged { _ in }), verdict: .refused("onControlStateChanged")),
            // A sheet presented by a state would never show: it keeps the view out.
            Row(written: "Sheet", context: "Button in a menu",
                made: Self.inAMenu(Button("Save") {}.sheet(isPresented: shown.projectedValue) { Text("S") }),
                verdict: .refused("Sheet")),
            Row(written: "Sheet", context: "Text on a bar",
                made: Self.onABar(Text("Ready").sheet(isPresented: shown.projectedValue) { Text("S") }),
                verdict: .refused("Sheet")),
            // A handle would point nowhere; a handler of another event would never run.
            Row(written: "control", context: "Button in a menu", made: Self.inAMenu(Button("Save") {}.control(Control<Button>())),
                verdict: .refused("control")),
            Row(written: "panUpdated", context: "Menu in a menu",
                made: Self.inAMenu(Menu("Tab") { Button("Close") {} }.onPanUpdated { _ in }), verdict: .refused("panUpdated")),
            // A link is the context's command opening its address: what a button's command is, it is.
            Row(written: "isEnabled", context: "Link in a menu", made: Self.inAMenu(Link("Swift", address: "a:").isEnabled(false)),
                verdict: .carried),
            Row(written: "isVisible", context: "Link on a bar",
                made: Self.onABar(Link("Swift", address: "a:").isVisible(shown.projectedValue)), verdict: .carried),
            Row(written: "accessibilityIdentifier", context: "Link on a bar",
                made: Self.onABar(Link("Swift", address: "a:").accessibilityIdentifier("swift")), verdict: .carried),
            Row(written: "contextMenu", context: "Link in a menu",
                made: Self.inAMenu(Link("Swift", address: "a:").contextMenu { Button("Copy") {} }), verdict: .leftOut("contextMenu")),
            Row(written: "contextMenu", context: "Link on a bar",
                made: Self.onABar(Link("Swift", address: "a:").contextMenu { Button("Copy") {} }), verdict: .carried),
            Row(written: "onControlStateChanged", context: "Link on a bar",
                made: Self.onABar(Link("Swift", address: "a:").onControlStateChanged([.hovered]) { _ in }), verdict: .carried),
            Row(written: "control", context: "Link on a bar",
                made: Self.onABar(Link("Swift", address: "a:").control(Control<Link>())), verdict: .refused("control")),
        ]
    }

    func testEachContextRefusesLeavesOutOrCarriesWhatIsWritten() {
        for row in rows {
            let label = "\(row.written), \(row.context)"
            switch row.verdict {
            case .carried:
                XCTAssertFalse(row.made.refused, label)
                XCTAssertFalse(row.made.leftOut.contains(row.written), label)
            case .leftOut(let name):
                XCTAssertEqual(row.made.refusing, [], "\(label): the command stays")
                XCTAssertFalse(row.made.refused, label)
                XCTAssertTrue(row.made.leftOut.contains(name), "\(label): left out by name, \(row.made.leftOut)")
            case .refused(let name):
                XCTAssertTrue(row.made.refusing.contains(name), "\(label): refused by name, \(row.made.refusing)")
            }
        }
    }
}
