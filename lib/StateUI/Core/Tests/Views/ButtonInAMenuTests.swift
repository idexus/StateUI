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
             Button(label: { Label("Save", icon: "save.png") }).accessibilityIdentifier("save")),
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

        // An extension's own command takes the same role, and a window's leaves the one it had.
        XCTAssertEqual(MenuItem("Delete").role(.destructive).node.properties[ActionElementContract.role.token],
                       ActionRole.destructive.memberValue)
        XCTAssertFalse(hasComplained(ActionElementContract.aWindowsRole))
        XCTAssertEqual(MenuItem("OK").role(.destructive).role(.primary).node.properties[ActionElementContract.role.token],
                       ActionRole.destructive.memberValue)
        XCTAssertTrue(hasComplained(ActionElementContract.aWindowsRole))
    }

    func testACommandWithBothMenusKeepsAllThreeActionsInTheirSemanticOrder() throws {
        for reversed in [false, true] {
            var heard: [String] = []
            let renders = Renders()
            let action = Button("Export") { heard.append("export") }.id("export")
            let button = reversed
                ? action.contextMenu { Button("Pin") { heard.append("pin") } }
                    .menu { Button("PDF") { heard.append("pdf") } }
                : action.menu { Button("PDF") { heard.append("pdf") } }
                    .contextMenu { Button("Pin") { heard.append("pin") } }
            let entry = try XCTUnwrap(try menu(renders) { MenuBuilder.buildExpression(button) }.children.first)
            XCTAssertEqual(entry.type, .menu)
            XCTAssertEqual(entry.id, .named("export"))
            XCTAssertEqual(entry.properties[.text], .string("Export"))
            XCTAssertEqual(entry.children.map(\.type), [.menuItem, .menuSeparator, .menuItem, .menuSeparator, .menuItem])
            for item in entry.children where item.type == .menuItem {
                XCTAssertTrue(renders.fire(try XCTUnwrap(item.events?[ClickElementContract.clicked.token])))
            }
            XCTAssertEqual(heard, ["export", "pdf", "pin"])
        }
    }

    func testEmptyAndHiddenGroupsLeaveNoStraySeparators() throws {
        let visible = State(wrappedValue: false)
        let renders = Renders()
        let root = try menu(renders) {
            MenuBuilder.buildExpression(Button("Save") {}
                .menu { Separator() }
                .contextMenu {
                    Separator()
                    Button("Pin") {}.isVisible(visible.projectedValue)
                    Separator()
                }.id("save"))
        }
        XCTAssertEqual(root.children.map(\.type), [.menuItem])
        visible.wrappedValue = true
        let expanded = renders.revisit(changed: Renderer.shared.pendingChanges)
        let entry = try XCTUnwrap(expanded.subtree.first { $0.id == .named("save") })
        XCTAssertEqual(entry.type, .menu)
        XCTAssertEqual(entry.children.map(\.type), [.menuItem, .menuSeparator, .menuItem])
        visible.wrappedValue = false
        let collapsed = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(collapsed.subtree.first { $0.id == .named("save") }?.type, .menuItem)
    }

    func testAMenuKeepsOnlyItsOwnEntriesEvenThroughAViewModifier() {
        func held(_ view: some View) -> some View {
            view.contextMenu { Button("Pin") {} }
        }
        let menu = Menu("Share") { Button("Mail") {} }
        let patch = Renders().render(Node.page(VStack { held(menu) }))
        XCTAssertFalse(patch.subtree.contains { $0.type == .contextMenu })
        XCTAssertTrue(patch.subtree.contains { $0.type == .buttonMenu })
    }

    func testACommandWithOnlyContextActionsKeepsItsLabelAndEnabledState() throws {
        let title = State(wrappedValue: "Print")
        let enabled = State(wrappedValue: false)
        let renders = Renders()
        let root = try menu(renders) {
            MenuBuilder.buildExpression(Button(title.projectedValue) {}
                .contextMenu { Button("Setup") {} }
                .isEnabled(enabled.projectedValue).id("print"))
        }
        let entry = try XCTUnwrap(root.children.first)
        XCTAssertEqual(entry.children.map(\.type), [.menuItem, .menuSeparator, .menuItem])
        XCTAssertEqual(entry.properties[.text], .string("Print"))
        XCTAssertEqual(entry.properties[EnabledElementContract.isEnabled.token], .bool(false))
        Renderer.shared.clearInvalidation()
        title.wrappedValue = "Print all"
        enabled.wrappedValue = true
        let changed = renders.revisit(changed: Renderer.shared.pendingChanges)
        let updated = try XCTUnwrap(changed.subtree.first { $0.id == .named("print") })
        XCTAssertEqual(updated.properties[.text], .string("Print all"))
        XCTAssertEqual(updated.properties[EnabledElementContract.isEnabled.token], .bool(true))
    }

    func testAButtonInAMenuKeepsNestedMenusAndTheCommandRole() throws {
        let root = Renders().render(Menu("File") {
            Button("Remove") {}
                .role(.destructive)
                .accessibilityIdentifier("remove")
                .menu {
                    Menu("From") {
                        Button("Folder") {}
                            .contextMenu { Button("Archive") {} }
                    }
                }
        }.node)
        let group = try XCTUnwrap(root.subtree.first { $0.type == .menu && $0.properties[.text] == .string("Remove") })
        XCTAssertEqual(group.children.map(\.type), [.menuItem, .menuSeparator, .menu])
        let action = try XCTUnwrap(group.children.first)
        XCTAssertEqual(action.properties[ActionElementContract.role.token], ActionRole.destructive.memberValue)
        XCTAssertEqual(action.properties[AutomationElementContract.accessibilityIdentifier.token], .string("remove"))
        let nested = try XCTUnwrap(group.children.last?.children.first)
        XCTAssertEqual(nested.type, .menu)
        XCTAssertEqual(nested.children.map(\.type), [.menuItem, .menuSeparator, .menuItem])
        XCTAssertEqual(nested.children.last?.properties[.text], .string("Archive"))
    }

    func testACommandLeavesOutTheButtonsLook() {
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
        XCTAssertTrue(Button.entry(of: Button().setValue(IconElementContract.icon, "save.png").node, on: Node(contract: MenuItemContract.self)).wordless)
        XCTAssertEqual(try menu { MenuBuilder.buildExpression(Button().setValue(IconElementContract.icon, "save.png")) }.children.count, 0)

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
