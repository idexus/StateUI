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
            (MenuItem("Save").onClicked {}.id("save"), Button("Save").onClicked {}.id("save")),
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

    /// A choice runs each handler once, in the order written; a handler still running drops the next choice where it
    /// says so.
    func testAChoiceRunsTheHandlersOnceInOrder() throws {
        var ran: [String] = []
        let renders = Renders()
        let command = try XCTUnwrap(try menu(renders) {
            MenuBuilder.buildExpression(Button("Save").onClicked { ran.append("first") }.onClicked { ran.append("second") })
        }.children.first)
        XCTAssertTrue(renders.fire(command.events?[ClickElementContract.clicked.token] ?? -1))
        XCTAssertEqual(ran, ["first", "second"])
    }

    /// A role is translated case by case: destructive stays destructive, a window's role keeps the command out, and
    /// an unsaid one writes nothing.
    func testARoleIsTranslatedCaseByCase() {
        func made(_ button: Button) -> Projection { Button.entry(of: button.node, on: Node(contract: MenuItemContract.self)) }
        XCTAssertEqual(made(Button("Delete").role(.destructive)).made.properties[ActionElementContract.role.token],
                       ActionRole.destructive.memberValue)
        XCTAssertNil(made(Button("Save")).made.properties[ActionElementContract.role.token], "unsaid, none")
        XCTAssertEqual(made(Button("OK").role(.primary)).refusing, ["role"])
        XCTAssertEqual(made(Button("Cancel").role(.cancel)).refusing, ["role"])
    }

    /// A button with a menu of its own stands in no menu, and what is said names `Menu`; its look is left out by
    /// name and the command stays.
    func testAButtonsMenuKeepsItOutAndItsLookIsLeftOut() throws {
        let withMenu = Button("Share").menu { Button("Mail") }
        XCTAssertEqual(Button.entry(of: withMenu.node, on: Node(contract: MenuItemContract.self)).refusing, ["menu"])
        XCTAssertTrue(Button.refusedInAMenu(["menu"]).contains("`Menu`"))
        XCTAssertEqual(try menu { MenuBuilder.buildExpression(withMenu) }.children.count, 0)

        let wide = Button.entry(of: Button("Save").width(120).fontSize(20).node, on: Node(contract: MenuItemContract.self))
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

    /// Submenus from a list stand as written; one inserted before another keeps that one who it is.
    func testSubmenusFromAListKeepWhoTheyAre() throws {
        let renders = Renders()
        func tree(_ names: [String]) -> Node {
            Text("Row").contextMenu {
                names.map { name in Menu(name) { Button("Open").onClicked {} }.id(name) }
            }.node
        }
        let first = try XCTUnwrap(renders.render(tree(["Work"])).children.first { $0.type == "ContextMenu" })
        XCTAssertEqual(first.children.map(\.id), [.named("Work")])
        let second = try XCTUnwrap(renders.render(tree(["Home", "Work"])).children.first { $0.type == "ContextMenu" })
        XCTAssertEqual(second.children.map(\.id), [.named("Home"), .named("Work")], "Work stays Work")
    }
}
