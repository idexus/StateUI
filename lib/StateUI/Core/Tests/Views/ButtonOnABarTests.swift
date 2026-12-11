// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A `Button` written on a bar is the bar's action - the same patch the hosts are handed for a `ToolbarButton` - its
/// own menu, its look there and its states carried; what a bar cannot show is left out by name, and what it cannot
/// honor keeps the action off.
@MainActor
final class ButtonOnABarTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// The bar's groups a page holding `items` at `edge` is handed, as patches.
    private func bar(_ edge: ToolbarEdge = .top, _ items: @escaping () -> ToolbarContent) -> [HostPatch] {
        Renders().render(VStack { Text("Page").toolbar(edge, items) }.node)
            .subtree.filter { $0.type == ToolbarGroupContract.nodeType }
    }

    /// What two patches hold alike: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    /// What `button` is on a bar, its projection alone.
    private func made(_ button: Button) -> Projection {
        Button.entry(of: button.node, on: Node(contract: ToolbarButtonContract.self))
    }

    /// The spellings a bar's action is written with, as a `ToolbarButton` and as a `Button`.
    private var spellings: [(ToolbarButton, Button)] {
        [
            (ToolbarButton("Save"), Button("Save")),
            (ToolbarButton("Save").onClicked {}.id("save"), Button("Save") {}.id("save")),
            (ToolbarButton("Save").isEnabled(false), Button("Save").isEnabled(false)),
            (ToolbarButton("Delete").role(.destructive), Button("Delete").role(.destructive)),
            (ToolbarButton("Save").keyboardShortcut("s"), Button("Save").keyboardShortcut("s")),
            (ToolbarButton("Save").icon("save.png").shows(.iconOnly).accessibilityIdentifier("save"),
             Button("Save").icon("save.png").shows(.iconOnly).accessibilityIdentifier("save")),
            (ToolbarButton().icon("save.png"), Button().icon("save.png")),
            (ToolbarButton("Sort").menu { Button("By name") }, Button("Sort").menu { Button("By name") }),
            (ToolbarButton("Save").onClicked {}.menu { Button("Save as") }.showsMenuArrow(false),
             Button("Save") {}.menu { Button("Save as") }.showsMenuArrow(false)),
            (ToolbarButton("Share").background(.green).textColor(.blue).font(.size(15)).padding(4),
             Button("Share").background(.green).textColor(.blue).font(.size(15)).padding(4)),
        ]
    }

    func testAButtonOnABarIsTheSameItemAsAToolbarButton() {
        for (item, button) in spellings {
            for edge in [ToolbarEdge.top, .bottom] {
                XCTAssertEqual(bar(edge) { ToolbarBuilder.buildExpression(button) }.map(shape),
                               bar(edge) { ToolbarBuilder.buildExpression(item) }.map(shape), "\(button.node)")
            }
            XCTAssertEqual(
                bar { ToolbarBuilder.buildExpression(ToolbarGroup { button }) }
                    .map(shape),
                bar { ToolbarBuilder.buildExpression(ToolbarGroup { item }) }
                    .map(shape), "in a group: \(button.node)")
        }
    }

    /// Placed, the action is the same whichever its `id` and `role` were said before or after where it stands.
    func testPlacedTheActionIsTheSameInEitherOrder() {
        let placed = bar {
            ToolbarBuilder.buildExpression(
                ToolbarButton("Delete").role(.destructive).placement(.sidebar, at: .overflow, order: 2).id("delete"))
        }.map(shape)
        let written: [PlacedButton] = [
            Button("Delete").role(.destructive).id("delete").placement(.sidebar, at: .overflow, order: 2),
            Button("Delete").placement(.sidebar, at: .overflow, order: 2).role(.destructive).id("delete"),
            Button("Delete").id("delete").placement(.sidebar, at: .overflow, order: 2).role(.destructive),
        ]
        for item in written {
            XCTAssertEqual(bar { ToolbarBuilder.buildExpression(item) }.map(shape), placed, "\(item.node)")
        }
        XCTAssertEqual(
            bar { ToolbarBuilder.buildExpression(Button("Add").hidesWithSidebar(true)) }.map(shape),
            bar { ToolbarBuilder.buildExpression(ToolbarButton("Add").hidesWithSidebar(true)) }.map(shape))
    }

    /// A bar's button holds one menu: its context menu is the menu its held press opens, beside no menu of its own -
    /// written with both, or on a menu whose click opens its own, the context menu is left out by name; in a menu it
    /// keeps the command out, as any slot of the view's does.
    func testABarsButtonHoldsOneMenu() {
        let bar = Node(contract: ToolbarButtonContract.self)
        let held = Button.entry(of: Button("Save") {}.contextMenu { Button("Save as") {} }.node, on: bar)
        XCTAssertEqual(held.leftOut, [])
        XCTAssertEqual(held.made.properties[ButtonMenuElementContract.menuOpening.token],
                       MenuOpening.longPress.memberValue)
        XCTAssertEqual(held.made.children.map(\.type), [ButtonMenuContract.nodeType])

        let both = Button.entry(of: Button("Save") {}.menu { Button("Save as") {} }.contextMenu { Button("Copy") {} }.node,
                                on: bar)
        XCTAssertEqual(both.leftOut, ["contextMenu"])
        XCTAssertNil(both.made.properties[ButtonMenuElementContract.menuOpening.token], "the split stays")

        let menu = Button.entry(of: Menu("Sort") { Button("By name") {} }.contextMenu { Button("Reset") {} }.node, on: bar)
        XCTAssertEqual(menu.leftOut, ["contextMenu"])

        let inAMenu = Button.entry(of: Button("Save") {}.contextMenu { Button("Save as") {} }.node,
                                   on: Node(contract: MenuItemContract.self))
        XCTAssertEqual(inAMenu.leftOut, ["contextMenu"], "no press to hold in a menu: left out, the command kept")
        XCTAssertFalse(inAMenu.refused)
    }

    /// Every spelling in use leaves nothing out and nothing keeping it off.
    func testEverySpellingInUseIsQuiet() {
        let title = State(wrappedValue: "Save")
        let enabled = State(wrappedValue: true)
        for button in spellings.map(\.1) + [
            Button(title.projectedValue), Button("Save").isEnabled(enabled.projectedValue), Button("Save").role(.normal),
        ] {
            XCTAssertEqual(made(button).leftOut, [], "\(button.node)")
            XCTAssertEqual(made(button).refusing, [], "\(button.node)")
        }
    }

    /// Every member and every event a `Button` writes is the action's, left out or keeping it off - one of the
    /// three; its words and role are its own, its form is its page's - a bar's action stands in the bar's - and
    /// being shown as a value is honored.
    func testEveryMemberAndEventAButtonWritesHasOneFate() {
        let own: Set<PropertyKey> = [
            TextElementContract.text.token, ButtonContract.role.token, ButtonContract.kind.token,
        ]
        for contract in ButtonContract.worn {
            for case let member as any DeclaredMember in contract.members {
                let name = Node.memberName(member.memberKey.name)
                var button = Button("Save")
                let fates: [Bool]
                if member.facts.kind == .event {
                    let key = EventKey(key: member.memberKey)
                    button.node.addHandler(key) {}
                    let projected = made(button)
                    fates = [projected.made.events[key] != nil, projected.leftOut.contains(name),
                             projected.refusing.contains(name)]
                } else if member.facts.kind == .property {
                    let key = PropertyKey("\(contract.name).\(member.memberKey.name.split(separator: ".").last ?? "")")
                    guard !own.contains(key), key != VisualElementContract.isVisible.token else { continue }
                    button.node.properties[key] = .bool(true)
                    let projected = made(button)
                    fates = [projected.made.properties[key] != nil, projected.leftOut.contains(name),
                             projected.refusing.contains(name)]
                } else {
                    continue
                }
                XCTAssertEqual(fates.filter { $0 }.count, 1, "\(contract.name).\(name)")
            }
        }
    }

    /// A bar's action is heard by its click; a handler of a press or of the pointer, which five hosts' bars cannot
    /// honor, keeps it off the bar - while the states it is in, its look under the pointer and the hand, go with it.
    func testItsClickIsHeardAndAPressHandlerKeepsItOff() {
        var clicked = Button("Share")
        clicked.node.addHandler(ClickElementContract.clicked.token) {}
        XCTAssertEqual(Set(made(clicked).made.events.keys), [ClickElementContract.clicked.token])
        XCTAssertFalse(made(clicked).refused)

        for event in [PressElementContract.pressed.token, PressElementContract.released.token,
                      HoverElementContract.pointerEntered.token, HoverElementContract.pointerExited.token,
                      FocusElementContract.isFocusedChanged.token] {
            var handled = Button("Share")
            handled.node.addHandler(event) {}
            XCTAssertEqual(made(handled).refusing, [event.memberName], event.name)
            XCTAssertTrue(bar { ToolbarBuilder.buildExpression(handled) }.isEmpty, event.name)
        }

        let looked = made(Button("Share").controlState(.hovered) { $0.textColor(.green) }.controlState(.pressed))
        XCTAssertEqual(looked.made.controlStates.count, 2, "its states go with it")
        XCTAssertFalse(looked.refused)
    }

    /// Several actions from a list stand on a bar and in a group as the bar's own actions from a list do.
    func testActionsFromAListStandAsTheBarsOwn() {
        let names = ["Bold", "Italic"]
        XCTAssertEqual(
            bar { ToolbarBuilder.buildExpression(names.map { Button($0).id($0) }) }.map(shape),
            bar { ToolbarBuilder.buildExpression(names.map { ToolbarButton($0).id($0) }) }.map(shape))
        XCTAssertEqual(
            bar { ToolbarBuilder.buildExpression(ToolbarGroup { names.map { Button($0).id($0) } }) }.map(shape),
            bar { ToolbarBuilder.buildExpression(ToolbarGroup { names.map { ToolbarButton($0).id($0) } }) }.map(shape))
        XCTAssertEqual(bar { ToolbarBuilder.buildExpression(names.map { Button($0).id($0) }) }.count, 2)
    }

    /// A style every button wears dresses a page's buttons and no bar's action; a key of `Button`, said before its
    /// place or after, names the look of a bar's action and of a menu standing there.
    func testABarsActionWearsTheStyleItsKeyNames() throws {
        let outlined = StyleKey<Button>("Outlined")
        let sheet = StyleSheet {
            Style<Button>().background(.red)
            Style<Button>(outlined).background(.green)
        }
        func item(_ content: @escaping () -> ToolbarContent) throws -> HostPatch {
            try XCTUnwrap(Renders().render(VStack { Text("Page").toolbar(.top, content) }.node, styles: sheet)
                .subtree.first { $0.type == ToolbarButtonContract.nodeType })
        }
        let green = Material.color(Color(hex: 0x008000)).memberValue
        XCTAssertNil(try item { ToolbarBuilder.buildExpression(Button("Save")) }.properties["background"],
                     "a page's buttons' style reaches no bar")
        XCTAssertEqual(try item { ToolbarBuilder.buildExpression(Button("Save").style(outlined)) }.properties["background"],
                       green, "the key, said before its place")
        XCTAssertEqual(
            try item { ToolbarBuilder.buildExpression(Button("Save").placement(at: .end).style(outlined)) }
                .properties["background"], green, "the key, said after its place")
        XCTAssertEqual(
            try item { ToolbarBuilder.buildExpression(Menu("Sort") { Button("By name") {} }.placement(at: .end)
                .style(outlined)) }.properties["background"], green, "a placed menu's key")
    }

    /// Words and being enabled from a state are read as the action is described - the host is handed values - and
    /// a write describes it alone again.
    func testAStateTheActionFollowsIsReadAsItIsDescribed() throws {
        let title = State(wrappedValue: "Save")
        let enabled = State(wrappedValue: true)
        let isEnabled = EnabledElementContract.isEnabled.token
        let renders = Renders()
        let tree = VStack {
            Text("Page").toolbar { Button(title.projectedValue).isEnabled(enabled.projectedValue).id("save") }
        }.node
        let item = try XCTUnwrap(renders.render(tree).subtree.first { $0.id == .named("save") })
        XCTAssertEqual(item.properties[TextElementContract.text.token], .string("Save"))
        XCTAssertEqual(item.properties[isEnabled], .bool(true))
        XCTAssertNil(item.driven?.attachments[isEnabled], "no state handed on")

        Renderer.shared.clearInvalidation()
        title.wrappedValue = "Save All"
        enabled.wrappedValue = false
        let again = renders.revisit(changed: Renderer.shared.pendingChanges)
        let written = again.subtree.first { $0.id == .named("save") }
        XCTAssertEqual(written?.properties[TextElementContract.text.token], .string("Save All"))
        XCTAssertEqual(written?.properties[isEnabled], .bool(false))
    }

    /// A role is translated case by case on a bar too, and a window's role is left out, the action kept.
    func testARoleIsTranslatedCaseByCase() {
        XCTAssertEqual(made(Button("Delete").role(.destructive)).made.properties[ActionElementContract.role.token],
                       ActionRole.destructive.memberValue)
        XCTAssertNil(made(Button("Save")).made.properties[ActionElementContract.role.token], "unsaid, none")
        XCTAssertEqual(made(Button("OK").role(.primary)).leftOut, ["role"])
        XCTAssertFalse(bar { ToolbarBuilder.buildExpression(Button("Cancel").role(.cancel)) }.isEmpty)
    }

    /// An action stands on its words or its picture: with neither - or words from a state a bar cannot read - it
    /// stands on no bar.
    func testWordsOrAPictureStandOnABar() {
        XCTAssertFalse(made(Button().icon("save.png")).refused, "its picture")
        XCTAssertTrue(made(Button()).wordless)
        XCTAssertTrue(bar { ToolbarBuilder.buildExpression(Button()) }.isEmpty)

        var unread = Button(State(wrappedValue: "Save").projectedValue).node
        unread.driven[TextElementContract.text.token]?.current = nil
        XCTAssertTrue(Button.entry(of: unread, on: Node(contract: ToolbarButtonContract.self)).wordless)
    }

    /// What a bar cannot show is left out by name - a page's width, a state a bar's action is never in - and the
    /// action stays, its style key with it: a key of `Button` names its look there too.
    func testWhatABarCannotShowIsLeftOut() {
        let wide = made(Button("Save").width(120).controlState(.focused) { $0.textColor(.red) }
            .style(StyleKey<Button>("outlined")))
        XCTAssertEqual(wide.leftOut, ["controlState", "width"])
        XCTAssertEqual(wide.made.properties[StyledElementContract.style.token], .name("outlined"))
        XCTAssertFalse(wide.refused)
        XCTAssertEqual(made(Button("Save").controlState(.hovered) { $0.width(120) }).leftOut, ["width"],
                       "a state's setter the bar's action does not wear")
    }

    /// A handle keeps the action off the bar, and reaches no view.
    func testAHandleKeepsTheActionOff() throws {
        let handle = Control<Button>()
        XCTAssertTrue(bar { ToolbarBuilder.buildExpression(Button("Save").control(handle)) }.isEmpty)
        XCTAssertThrowsError(try handle.address.target) { XCTAssertEqual($0 as? StateUIError, .controlOnNoView) }
    }
}
