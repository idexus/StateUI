// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A `Button` written in a menu is the menu's command - the same patch the hosts are handed for a `MenuItem` - its
/// handlers carried with their gates; what a menu cannot show is left out by name, and what it cannot honor keeps the
/// command out.
@MainActor
final class ButtonInAMenuTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// The context menu a row holding `entries` is handed, as a patch, and the renders it was made by.
    private func menu(_ renders: Renders = Renders(), _ entries: @escaping () -> MenuEntries) throws -> HostPatch {
        try XCTUnwrap(renders.render(Text("Row").contextMenu(entries).node).children.first { $0.type == "ContextMenu" })
    }

    /// What two patches hold alike: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    /// The spellings a menu's command is written with, as a `MenuItem` and as a `Button`.
    private var spellings: [(MenuItem, Button)] {
        [
            (MenuItem("Save"), Button("Save")),
            (MenuItem("Save").onClicked {}.id("save"), Button("Save") {}.id("save")),
            (MenuItem("Save").isEnabled(false), Button("Save").isEnabled(false)),
            (MenuItem("Delete").role(.destructive), Button("Delete").role(.destructive)),
            (MenuItem("Save").keyboardShortcut("s"), Button("Save").keyboardShortcut("s")),
            (MenuItem("Save").icon("save.png").accessibilityIdentifier("save"),
             Button("Save").icon("save.png").accessibilityIdentifier("save")),
        ]
    }

    func testAButtonInAMenuIsTheSameCommandAsAMenuItem() throws {
        for (item, button) in spellings {
            XCTAssertEqual(shape(try menu { MenuBuilder.buildExpression(button) }),
                           shape(try menu { MenuBuilder.buildExpression(item) }))
        }
    }

    /// Every spelling in use leaves nothing out and nothing refusing.
    func testEverySpellingInUseIsQuiet() {
        let title = State(wrappedValue: "Save")
        for button in spellings.map(\.1) + [Button(title.projectedValue), Button("Save").role(.normal)] {
            let made = Button.entry(of: button.node, on: Node(contract: MenuItemContract.self))
            XCTAssertEqual(made.leftOut, [], "\(button.node)")
            XCTAssertEqual(made.refusing, [], "\(button.node)")
        }
    }

    /// A choice runs the button's action once; its gate is `GateTests`'.
    func testAChoiceRunsTheActionOnce() throws {
        var ran: [String] = []
        let renders = Renders()
        let command = try XCTUnwrap(try menu(renders) {
            MenuBuilder.buildExpression(Button("Save") { ran.append("saved") })
        }.children.first)
        XCTAssertTrue(renders.fire(command.events?[ClickElementContract.clicked.token] ?? -1))
        XCTAssertEqual(ran, ["saved"])
    }

    /// A role is translated case by case: destructive stays destructive, a window's role keeps the command out, and
    /// an unsaid one writes nothing.
    func testARoleIsTranslatedCaseByCase() {
        func made(_ button: Button) -> Projection { Button.entry(of: button.node, on: Node(contract: MenuItemContract.self)) }
        XCTAssertEqual(made(Button("Delete").role(.destructive)).made.properties[ActionElementContract.role.token],
                       ActionRole.destructive.memberValue)
        XCTAssertNil(made(Button("Save")).made.properties[ActionElementContract.role.token], "unsaid, none")
        XCTAssertEqual(made(Button("OK").role(.primary)).leftOut, ["role"], "a window's role left out, the command kept")
        XCTAssertEqual(made(Button("Cancel").role(.cancel)).leftOut, ["role"])
        XCTAssertFalse(made(Button("Cancel").role(.cancel)).refused)
    }

    /// A button's own menu is left out of a menu by name, what is said naming `Menu`, and the command stays; its look
    /// is left out by name too.
    func testAButtonsMenuAndItsLookAreLeftOut() throws {
        let withMenu = Button("Share").menu { Button("Mail") }
        let made = Button.entry(of: withMenu.node, on: Node(contract: MenuItemContract.self))
        XCTAssertEqual(made.leftOut, ["menu"])
        XCTAssertFalse(made.refused)
        XCTAssertTrue(Button.leftOutOfAMenu(["menu"]).contains("`Menu`"))
        let entries = try menu { MenuBuilder.buildExpression(withMenu) }.children
        XCTAssertEqual(entries.map(\.type), [MenuItemContract.nodeType], "the command stays")
        XCTAssertEqual(entries.first?.children.count, 0, "opening no menu of its own")

        let wide = Button.entry(of: Button("Save").width(120).font(.size(20)).node, on: Node(contract: MenuItemContract.self))
        XCTAssertEqual(wide.leftOut, ["fontSize", "width"])
        XCTAssertFalse(wide.refused)
    }

    /// A title from a state is read as the command is described: a write describes it alone again.
    func testATitleFromAStateIsReadAsTheCommandIsDescribed() throws {
        let title = State(wrappedValue: "Save")
        let renders = Renders()
        let first = try XCTUnwrap(try menu(renders) { MenuBuilder.buildExpression(Button(title.projectedValue).id("save")) }
            .children.first)
        XCTAssertEqual(first.properties[TextElementContract.text.token], .string("Save"))

        Renderer.shared.clearInvalidation()
        title.wrappedValue = "Save All"
        let again = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(again.subtree.first { $0.id == .named("save") }?.properties[TextElementContract.text.token],
                       .string("Save All"))
    }

    /// Being enabled by a state is read as the command is described - the host is handed a value, never a state a
    /// menu's entry cannot follow - and a write describes it alone again.
    func testEnabledFromAStateIsReadAsTheCommandIsDescribed() throws {
        let enabled = State(wrappedValue: true)
        let isEnabled = EnabledElementContract.isEnabled.token
        let renders = Renders()
        let first = try XCTUnwrap(try menu(renders) {
            MenuBuilder.buildExpression(Button("Save").isEnabled(enabled.projectedValue).id("save"))
        }.children.first)
        XCTAssertEqual(first.properties[isEnabled], .bool(true))
        XCTAssertNil(first.driven?.attachments[isEnabled], "no state handed on")

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        let again = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(again.subtree.first { $0.id == .named("save") }?.properties[isEnabled], .bool(false))
    }

    /// The later of two ways to say whether a command is enabled wins, a value or a state, in either order.
    func testTheLaterWayOfBeingEnabledWins() throws {
        let enabled = State(wrappedValue: true)
        let isEnabled = EnabledElementContract.isEnabled.token
        func entry(_ button: Button) throws -> HostPatch {
            try XCTUnwrap(try menu { MenuBuilder.buildExpression(button) }.children.first)
        }
        XCTAssertEqual(try entry(Button("Save").isEnabled(enabled.projectedValue).isEnabled(false)).properties[isEnabled],
                       .bool(false), "the value said later")
        XCTAssertEqual(try entry(Button("Save").isEnabled(false).isEnabled(enabled.projectedValue)).properties[isEnabled],
                       .bool(true), "the state said later")
    }

    /// A command with no words - none written, or words from a state a menu cannot read - stands in no menu.
    func testACommandWithNoWordsStandsInNoMenu() throws {
        XCTAssertTrue(Button.entry(of: Button().icon("save.png").node, on: Node(contract: MenuItemContract.self)).wordless)
        XCTAssertEqual(try menu { MenuBuilder.buildExpression(Button().icon("save.png")) }.children.count, 0)

        var unread = Button(State(wrappedValue: "Save").projectedValue).node
        unread.driven[TextElementContract.text.token]?.current = nil
        let made = Button.entry(of: unread, on: Node(contract: MenuItemContract.self))
        XCTAssertTrue(made.wordless)
        XCTAssertTrue(made.refused)
        XCTAssertFalse(Button.entry(of: Button("Save").node, on: Node(contract: MenuItemContract.self)).wordless)
    }

    /// A handle on a button a menu keeps out reaches no view: nothing is pinned for it.
    func testAHandleOnAButtonKeptOutReachesNothing() throws {
        let handle = Control<Button>()
        XCTAssertEqual(try menu { MenuBuilder.buildExpression(Button("Save").control(handle)) }.children.count, 0)
        XCTAssertThrowsError(try handle.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnNoView) }
    }

    /// A panel's tool stands in its group's `…` as a button written in a menu does: its words from a state, its
    /// being enabled by one and its click; its look is left out with nothing said, what names the tool - its id,
    /// its shortcut, its name for automation - stays the tool's alone, and a tool with no words stays out.
    func testAToolInItsGroupsMenuIsTheButtonsCommand() throws {
        let title = State(wrappedValue: "Pin")
        let enabled = State(wrappedValue: false)
        var clicks = 0
        let tool = Button(title.projectedValue) { clicks += 1 }.isEnabled(enabled.projectedValue).shows(.iconOnly).style(.panelMenu)
            .keyboardShortcut("p").accessibilityIdentifier("pin").id("pin")
        let renders = Renders()
        let mirrored = try XCTUnwrap(MenuItem(mirroring: tool.node))
        let entry = try XCTUnwrap(try menu(renders) { MenuBuilder.buildExpression(mirrored) }.children.first)
        XCTAssertNotEqual(entry.id, .named("pin"), "the id stays the tool's")
        XCTAssertNil(entry.properties[ShortcutElementContract.keyboardShortcut.token], "and its shortcut")
        XCTAssertNil(entry.properties[AutomationElementContract.accessibilityIdentifier.token], "and its name")
        XCTAssertEqual(entry.properties[TextElementContract.text.token], .string("Pin"))
        XCTAssertEqual(entry.properties[EnabledElementContract.isEnabled.token], .bool(false))
        XCTAssertTrue(renders.fire(entry.events?[ClickElementContract.clicked.token] ?? -1))
        XCTAssertEqual(clicks, 1)

        XCTAssertNil(MenuItem(mirroring: Button().icon("pin.png").node), "no words, no entry")
        XCTAssertNil(MenuItem(mirroring: Text("Pin").node), "a tool that is no button")
    }

    /// Submenus from a list stand as written; one inserted before another keeps that one who it is.
    func testSubmenusFromAListKeepWhoTheyAre() throws {
        let renders = Renders()
        func tree(_ names: [String]) -> Node {
            Text("Row").contextMenu {
                names.map { name in Menu(name) { Button("Open") {} }.id(name) }
            }.node
        }
        let first = try XCTUnwrap(renders.render(tree(["Work"])).children.first { $0.type == "ContextMenu" })
        XCTAssertEqual(first.children.map(\.id), [.named("Work")])
        let second = try XCTUnwrap(renders.render(tree(["Home", "Work"])).children.first { $0.type == "ContextMenu" })
        XCTAssertEqual(second.children.map(\.id), [.named("Home"), .named("Work")], "Work stays Work")
    }
}
