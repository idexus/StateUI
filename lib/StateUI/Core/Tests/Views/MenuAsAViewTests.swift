// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization
import XCTest
@_spi(Host) @testable import StateUI

/// A `Menu` in a page's content and on its bar is the button opening it - the patch of a button holding the menu, no
/// action of its own, saying its click opens it - whichever way content reaches it; in another menu it is the
/// submenu, every member written on it given one fate there.
@MainActor
final class MenuAsAViewTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What a patch holds: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    /// The stack holding `view`, as the host is handed it.
    private func content(_ view: some View) -> String {
        shape(Renders().render(VStack { view }.node))
    }

    /// The bar's groups a page holding `items` at the top is handed.
    private func bar(_ items: @escaping () -> ToolbarContent) -> [String] {
        Renders().render(VStack { Text("Page").toolbar(.top, items) }.node)
            .subtree.filter { $0.type == ToolbarGroupContract.nodeType }.map(shape)
    }

    /// A button with no action holding `items`, saying its click opens them.
    private static func opening(_ button: Button, @MenuBuilder _ items: () -> MenuEntries) -> Button {
        button.menu(items).setValue(ButtonMenuElementContract.menuOpening, .click)
    }

    /// The spellings a menu's button is written with, as a `Menu` and as a button holding a menu, no action, and the
    /// opening by its click.
    private var spellings: [(Menu, Button)] {
        let key = StyleKey<Button>("panelMenu")
        return [
            (Menu("Sort") { Button("By name") }, Self.opening(Button("Sort")) { Button("By name") }),
            (Menu { Button("Mail") } label: { Label("More", icon: "more.png") }.shows(.iconOnly).style(key).showsMenuArrow(false)
                .accessibilityLabel("Panel menu").id("more"),
             Self.opening(Button(label: { Label("More", icon: "more.png") }).shows(.iconOnly).style(key).showsMenuArrow(false)
                .accessibilityLabel("Panel menu").id("more")) { Button("Mail") }),
            (Menu("Tab") { Button("Close") }.onPanUpdated { _ in }.isEnabled(false),
             Self.opening(Button("Tab").onPanUpdated { _ in }.isEnabled(false)) { Button("Close") }),
        ]
    }

    func testInContentAMenuIsTheButtonOpeningIt() {
        for (menu, button) in spellings {
            XCTAssertEqual(content(menu), content(button), "\(button.node)")
        }
    }

    /// Its label says of a menu what it says of a button: words, their look, the picture and where it stands, written or from
    /// states - and `icon: nil` keeps a style from giving it one.
    func testItsLabelSaysWhatAButtonsDoes() {
        let words = State(wrappedValue: "More"), side = State(wrappedValue: IconSide.top), square = State(wrappedValue: 20.0)
        for label in [
            { Label("More", icon: .more).iconSide(.end).iconSize(18).iconSpacing(6).font(.size(20)).textColor(.red) },
            { Label(words.projectedValue, icon: .more).iconSide(side.projectedValue).iconSize(square.projectedValue) },
            { Label("More", icon: nil) },
        ] {
            XCTAssertEqual(content(Menu { Button("Mail") } label: { label() }),
                           content(Self.opening(Button(label: label)) { Button("Mail") }))
        }
    }

    /// The states a menu's label says cross as states, words, side and square alike, and `icon: nil` keeps out the picture a
    /// style would give.
    func testAMenuCarriesItsLabelsStatesAndSaysNoPictureOverAStyle() throws {
        let words = State(wrappedValue: "More")
        let side = State(wrappedValue: IconSide.top)
        let size = State(wrappedValue: 20.0)
        let menu = Menu {
            Button("Mail") {}
        } label: {
            Label(words.projectedValue, icon: .more)
                .iconSide(side.projectedValue)
                .iconSize(size.projectedValue)
        }
        let patch = Renders().render(VStack { menu }.node)
        let button = try XCTUnwrap(patch.subtree.first { $0.type == .button })
        let carried = button.driven?.attachments ?? [:]
        for key in [TextElementContract.text.token,
                    IconPlacementElementContract.iconSide.token,
                    IconPlacementElementContract.iconSize.token] {
            XCTAssertNotNil(carried[key], "the menu lost \(key.name)")
        }

        let sheet = StyleSheet { Style<Button>().icon(.star) }
        let plain = Menu {
            Button("Mail") {}
        } label: {
            Label("More", icon: nil)
        }
        let styled = Renders().settled(VStack { plain }.node, styles: sheet)
        let opening = try XCTUnwrap(styled.subtree.first { $0.type == .button })
        XCTAssertNil(opening.properties[.icon],
                     "the style supplied a picture the label excluded")
    }

    /// Every way content reaches a view gives the button: a list, a choice, an erased view, a view's body.
    func testEveryWayIntoContentGivesTheButton() {
        let button = content(Self.opening(Button("Sort")) { Button("By name") })
        XCTAssertEqual(content(AnyView(Menu("Sort") { Button("By name") })), button, "erased")
        XCTAssertEqual(content(SortMenu()), content(SortButton()), "a view's body")
        let shown = true
        XCTAssertEqual(shape(Renders().render(VStack { if shown { Menu("Sort") { Button("By name") } } }.node)),
                       shape(Renders().render(VStack { if shown { Self.opening(Button("Sort")) { Button("By name") } } }.node)),
                       "a choice")
        XCTAssertEqual(
            shape(Renders().render(VStack { ForEach(["Sort"], id: \.self) { Menu($0) { Button("By name") } } }.node)),
            shape(Renders().render(VStack { ForEach(["Sort"], id: \.self) { Self.opening(Button($0)) { Button("By name") } } }
                .node)), "a list")
    }

    /// On a bar a menu is the bar's button opening it, placed as a button is.
    func testOnABarAMenuIsTheBarsButtonOpeningIt() {
        let click = ButtonMenuElementContract.menuOpening
        XCTAssertEqual(bar { ToolbarBuilder.buildExpression(Menu("Sort") { Button("By name") }.showsMenuArrow(false)) },
                       bar { ToolbarBuilder.buildExpression(ToolbarButton("Sort").showsMenuArrow(false).menu {
                           Button("By name") }.setValue(click, .click)) })
        XCTAssertEqual(bar { ToolbarBuilder.buildExpression(Menu("Export") { Button("As text") }.placement(at: .overflow)) },
                       bar { ToolbarBuilder.buildExpression(ToolbarButton("Export").placement(at: .overflow).menu {
                           Button("As text") }.setValue(click, .click)) })
        XCTAssertEqual(bar { ToolbarBuilder.buildExpression(ToolbarGroup { Menu("Sort") { Button("By name") } }) },
                       bar { ToolbarBuilder.buildExpression(ToolbarGroup { ToolbarButton("Sort").menu {
                           Button("By name") }.setValue(click, .click) }) })
    }

    /// On a bar a menu's click opens it, as in content: the bar's button carries the opening its menu says, beside a
    /// group's and behind the overflow too.
    func testOnABarAMenusClickOpensIt() throws {
        let opening = MenuOpening.click.memberValue
        for items in [{ ToolbarBuilder.buildExpression(Menu("Sort") { Button("By name") {} }) },
                      { ToolbarBuilder.buildExpression(Menu("Export") { Button("As text") {} }.placement(at: .overflow)) },
                      { ToolbarBuilder.buildExpression(ToolbarGroup { Menu("Sort") { Button("By name") {} } }) }] {
            let patch = Renders().render(VStack { Text("Page").toolbar(.top, items) }.node)
            let item = try XCTUnwrap(patch.subtree.first { $0.type == ToolbarButtonContract.nodeType })
            XCTAssertEqual(item.properties[ButtonMenuElementContract.menuOpening.token], opening, "\(item.id)")
        }
    }

    /// What a bar does not show of a menu is said of the menu written there, never of a button the author did not
    /// write.
    func testOnABarWhatIsLeftOutIsSaidOfTheMenu() {
        let heard = Mutex<[String]>([])
        Complaints.route { complaint in heard.withLock { $0.append(complaint.message) } }
        defer { Complaints.route(to: nil) }
        _ = Menu("Sort") { Button("By name") }.width(120).barItem
        let said = heard.withLock { $0 }
        XCTAssertEqual(said.count, 1, "\(said)")
        XCTAssertTrue(said.first?.hasPrefix("A Menu on a bar") == true, "\(said)")
    }

    /// Every member a menu writes is the submenu's, left out or keeping it out - one of the three; its words are its
    /// own, its opening a submenu's by being one, being shown as a value is honored, and where its picture stands on a
    /// page is passed by in silence.
    func testEveryMemberAMenuWritesHasOneFateInAMenu() {
        let own: Set<PropertyKey> = [TextElementContract.text.token, ButtonMenuElementContract.menuOpening.token]
        for contract in ButtonContract.worn {
            for case let member as any PropertyMember in contract.members {
                let key = PropertyKey("\(contract.name).\(member.name)")
                guard !own.contains(key), key != VisualElementContract.isVisible.token else { continue }
                var menu = Menu("Share") { Button("Mail") }
                menu.node.properties[key] = .bool(true)
                let made = Menu.entry(of: menu.node)
                let fates = [made.made.properties[key] != nil, made.leftOut.contains(member.name),
                             made.refusing.contains(member.name)].filter { $0 }.count
                XCTAssertEqual(fates, ProjectionRules.pageLook.contains(key) ? 0 : 1, "\(contract.name).\(member.name)")
            }
        }
    }

    /// Every spelling of a submenu in use - being enabled and its words from a state and its picture among them -
    /// leaves nothing out and nothing keeping it out.
    func testEverySubmenuSpellingInUseIsQuiet() {
        for menu in [Menu("Recent") { Button("a.txt") }, Menu("Edit") { Button("Undo") }.isEnabled(false),
                     Menu("File") { Button("Open") }.id("file"), Menu("Plik") { Button("Nowy") }.joins(.file)] {
            let made = Menu.entry(of: menu.node)
            XCTAssertEqual(made.leftOut, [], "\(menu.node)")
            XCTAssertEqual(made.refusing, [], "\(menu.node)")
        }
        let enabled = State(wrappedValue: true)
        let words = State(wrappedValue: "Recent")
        for menu in [Menu("Edit") { Button("Undo") }.isEnabled(enabled.projectedValue),
                     Menu { Button("Up") } label: { Label("Move", icon: "move.png").iconSide(.top).iconSize(20) }, Menu(words.projectedValue) { Button("a.txt") }] {
            let made = Menu.entry(of: menu.node)
            XCTAssertEqual(made.leftOut, [], "\(menu.node)")
            XCTAssertEqual(made.refusing, [], "\(menu.node)")
        }
    }

    /// A submenu shows its picture beside its words where the platform's menus draw pictures; a menu on the menu bar
    /// shows its words alone, its picture left out by name.
    func testASubmenuShowsItsPictureAndAMenuBarsMenuItsWords() throws {
        let row = Renders().render(Text("Row").contextMenu { Menu { Button("Up") } label: { Label("Move", icon: "move.png") } }.node)
        let submenu = try XCTUnwrap(row.subtree.first { $0.type == MenuContract.nodeType })
        XCTAssertEqual(submenu.properties[IconElementContract.icon.token], .string("move.png"))

        let top = Menu.menuBarMenu(Menu { Button("New") } label: { Label("File", icon: "file.png") })
        XCTAssertNil(top.made.properties[IconElementContract.icon.token])
        XCTAssertEqual(top.leftOut, ["icon"])
        let plain = Menu.menuBarMenu(Menu { Button("New") } label: { Label("File", icon: nil) })
        XCTAssertEqual(plain.leftOut, [], "a label with no picture leaves none out")
    }

    /// Being enabled and words from a state are read as the submenu is described: a write describes it alone again.
    func testASubmenusStateIsReadAsItIsDescribed() throws {
        let enabled = State(wrappedValue: true)
        let words = State(wrappedValue: "Recent")
        let renders = Renders()
        let row = renders.render(Text("Row").contextMenu {
            Menu(words.projectedValue) { Button("a.txt") }.isEnabled(enabled.projectedValue).id("recent")
        }.node)
        let first = try XCTUnwrap(row.subtree.first { $0.id == .named("recent") })
        XCTAssertEqual(first.properties[EnabledElementContract.isEnabled.token], .bool(true))
        XCTAssertEqual(first.properties[TextElementContract.text.token], .string("Recent"))
        XCTAssertNil(first.driven?.attachments[EnabledElementContract.isEnabled.token], "no state handed on")

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        words.wrappedValue = "Recent files"
        let again = renders.revisit(changed: Renderer.shared.pendingChanges)
        let written = again.subtree.first { $0.id == .named("recent") }
        XCTAssertEqual(written?.properties[EnabledElementContract.isEnabled.token], .bool(false))
        XCTAssertEqual(written?.properties[TextElementContract.text.token], .string("Recent files"))
    }

    /// A handler or a handle written on a menu keeps it out of another menu, said by name; its words stay its own.
    func testABehaviorKeepsASubmenuOut() {
        XCTAssertEqual(Menu.entry(of: Menu("Tab") { Button("Close") }.onPanUpdated { _ in }.node).refusing,
                       ["panUpdated"])
        XCTAssertTrue(Menu.entry(of: Menu("Tab") { Button("Close") }.control(Control<Menu>()).node).refused)
    }

    /// A JOIN STANDS BEFORE AN `.id`, whichever was written first and whether the menu was given its place between: the
    /// `.id` is said, and the bar leaves the join out by name.
    func testAJoinStandsBeforeAnIdInEitherOrder() {
        let menu = Menu("File") { Button("Open") {} }
        for placed in [menu.id("mine").joins(.file).placement(at: .start), menu.joins(.file).placement(at: .start).id("mine")] {
            XCTAssertTrue(placed.node.identity?.value.base is PlatformMenu, "who it joins is who it is")
            XCTAssertEqual(Menu.barProjection(placed.item).leftOut, ["joins"])
        }
        XCTAssertTrue(hasComplained("`.id` cannot stand beside"), "said of the id written after the join")
    }

    /// A MENU'S JOIN IS THE MENU BAR'S ALONE: on a page's bar it joins nothing, and is left out by name.
    func testOnABarAJoinIsLeftOutByName() {
        let made = Menu.barProjection(Menu("File") { Button("Open") {} }.joins(.file))

        XCTAssertEqual(made.leftOut, ["joins"])
        XCTAssertNil(made.made.identity, "who it joins is who it is on the menu bar alone")
        XCTAssertFalse(made.refused, "the menu stands")
    }
}

/// A view whose body is a menu.
private struct SortMenu: View {
    var body: some View { Menu("Sort") { Button("By name") } }
}

/// The same body written as a button holding a menu, saying its click opens it.
private struct SortButton: View {
    var body: some View {
        Button("Sort").menu { Button("By name") }.setValue(ButtonMenuElementContract.menuOpening, .click)
    }
}
