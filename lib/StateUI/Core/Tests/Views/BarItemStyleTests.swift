// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An item on a bar is styled by the kind of view its author wrote: its role's look at its bar's edge
// (`.toolbarButton`, `.toolbarGroup`), a style its own key names in place of it, its own values over either, and its
// control states followed from the pointer and the press.

import XCTest
@_spi(Host) @testable import StateUI

extension StyleKey where Target == Button {
    fileprivate static let outlined = StyleKey("Outlined")
    fileprivate static let keyed = StyleKey("Keyed")
    fileprivate static let unfiled = StyleKey("Unfiled")
}

extension StyleKey where Target == Link {
    fileprivate static let linked = StyleKey("Linked")
}

extension StyleKey where Target == Picker {
    fileprivate static let picked = StyleKey("Picked")
}

extension StyleKey where Target == Toggle {
    fileprivate static let ruled = StyleKey("Ruled")
}

@MainActor
final class BarItemStyleTests: XCTestCase {
    private let green = Color(hex: 0x008000).memberValue
    private let blue = Color(hex: 0x0000FF).memberValue
    private let gray = Color(hex: 0x808080).memberValue
    private let red = Color(hex: 0xFF0000).memberValue

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// Renders `item` alone in a stack, as the element "c", under `styles`.
    private func render(_ renders: Renders, _ item: Node, styles: StyleSheet? = nil) -> HostPatch? {
        renders.render(stack([item], id: "root"), styles: styles).child("c")
    }

    /// Every element of a page holding `items` on its bar at `edge`, rendered by `renders` under `styles`.
    private func bar(
        _ renders: Renders = Renders(), _ edge: ToolbarEdge = .top, styles: StyleSheet? = nil,
        @ToolbarBuilder _ items: @escaping () -> ToolbarContent
    ) -> [HostPatch] {
        renders.render(VStack { Text("Page").toolbar(edge, items) }.node, styles: styles).subtree
    }

    /// The element saying `words`.
    private func item(_ words: String, in patches: [HostPatch]) throws -> HostPatch {
        try XCTUnwrap(patches.first { $0.properties[TextElementContract.text.token] == .string(words) }, words)
    }

    /// The group the element saying `words` stands in.
    private func group(of words: String, in patches: [HostPatch]) throws -> HostPatch {
        try XCTUnwrap(patches.first { patch in
            patch.type == ToolbarGroupContract.nodeType
                && patch.children.contains { $0.properties[TextElementContract.text.token] == .string(words) }
        }, words)
    }

    /// A PICKER OF LABELS SAYS ITS VALUE HAS NO PICTURE, and a style of the bar's buttons gives it none: with the value turned,
    /// with none selected, and with the last picture gone from the list.
    func testAPickersValueWithNoPictureStandsOverTheBarsStyle() throws {
        let chosen = State<String?>(wrappedValue: "Home")
        let sheet = StyleSheet { Style<Button>(.toolbarButton).icon(.star) }
        let icon = IconElementContract.icon.token
        let renders = Renders()
        func show(_ pictures: Bool) -> [HostPatch] {
            bar(renders, styles: sheet) {
                Picker(["Home", "Other"], selection: chosen.projectedValue) {
                    Label($0, icon: pictures && $0 == "Home" ? .home : nil)
                }
                .placeholder("Choose").id("choice")
            }
        }
        XCTAssertEqual(try item("Home", in: show(true)).properties[icon], ImageSource.home.memberValue)
        chosen.wrappedValue = "Other"
        let other = try item("Other", in: show(true))
        XCTAssertNil(other.properties[icon])
        XCTAssertTrue(other.clearedProperties.contains(icon), "the bar's style supplied a picture for a value with none")
        chosen.wrappedValue = nil
        XCTAssertNil(try item("Choose", in: show(false)).properties[icon])
        let plain = State(wrappedValue: "Home")
        let words = bar(styles: sheet) { Picker(["Home"], selection: plain.projectedValue) }
        XCTAssertEqual(try item("Home", in: words).properties[icon], ImageSource.star.memberValue, "words alone say nothing of one")
    }

    /// Runs the handler the element answers `event` with, then walks what it wrote: the element again.
    private func fire(_ renders: Renders, _ patch: HostPatch, _ event: EventKey) -> HostPatch? {
        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(patch.events?[event] ?? -1, with: []), "\(event) is heard")
        return renders.revisit(changed: Renderer.shared.pendingChanges).subtree.first { $0.id == patch.id }
    }

    /// The look of a bar's actions dresses each one, and a style its own key names the one asking for it, in its
    /// place.
    func testAStyleDressesTheItemsItIsFor() throws {
        let sheet = StyleSheet {
            Style<Button>(.toolbarButton).background(.green)
            Style<Button>(.outlined).stroke(.blue).lineWidth(1)
        }
        let patches = bar(styles: sheet) {
            Button("Save") {}
            Button("Sign out") {}.style(.outlined)
        }

        XCTAssertEqual(try item("Save", in: patches).properties["background"], Material.color(Color(hex: 0x008000)).memberValue)
        let outlined = try item("Sign out", in: patches)
        XCTAssertEqual(outlined.properties["BorderElement.stroke"], Brush.solidColor(Color(hex: 0x0000FF)).memberValue)
        XCTAssertNil(outlined.properties["background"], "a keyed style stands in place of the one every action wears")
    }

    /// An action's own state is written on it: the pointer coming over it shows the state's values, and leaving
    /// gives its own back.
    func testAButtonsStateFollowsThePointer() throws {
        let renders = Renders()
        let button = try item("Share", in: bar(renders) {
            Button("Share") {}.controlState(.hovered) { $0.textColor(.green) }
        })
        XCTAssertTrue(button.eventNames.isSuperset(of: ["pointerEntered", "pointerExited"]))

        XCTAssertEqual(fire(renders, button, "pointerEntered")?.properties["textColor"], green)
        XCTAssertEqual(fire(renders, button, "pointerExited")?.cleared, ["textColor"])
    }

    /// A button on a bar is pressed as a button is.
    func testAButtonsPressShowsItsPressedLook() throws {
        let renders = Renders()
        let button = try item("Share", in: bar(renders) {
            Button("Share") {}.controlState(.pressed) { $0.textColor(.green) }
        })

        XCTAssertEqual(fire(renders, button, "pressed")?.properties["textColor"], green)
        XCTAssertEqual(fire(renders, button, "released")?.cleared, ["textColor"])
    }

    /// A group follows the pointer over it: its outline takes another color.
    func testAGroupsOutlineFollowsThePointer() throws {
        let renders = Renders()
        let shown = try group(of: "Add", in: bar(renders) {
            ToolbarGroup { Button("Add") {} }
                .stroke(.green)
                .controlState(.hovered) { $0.stroke(.blue) }
        })

        XCTAssertEqual(shown.properties["BorderElement.stroke"], Brush.solidColor(Color(hex: 0x008000)).memberValue)
        XCTAssertEqual(fire(renders, shown, "pointerEntered")?.properties["BorderElement.stroke"], Brush.solidColor(Color(hex: 0x0000FF)).memberValue)
    }

    /// A setting wears its on look while it stands on - its own state, said before its place or after.
    func testASettingWearsItsOnLook() throws {
        let patches = bar {
            Toggle("Pin", isOn: true).controlState(.on) { $0.textColor(.blue) }
            Toggle("Ruler", isOn: true).placement(at: .end).controlState(.on) { $0.textColor(.blue) }
        }
        XCTAssertEqual(try item("Pin", in: patches).properties["textColor"], blue)
        XCTAssertEqual(try item("Ruler", in: patches).properties["textColor"], blue)
    }

    /// THE SETTINGS' LOOK IS WRITTEN FOR A TOGGLE: the role's at either edge, the bottom's over it at the foot, a key
    /// of `Toggle` in its place; the look every page's toggle wears reaches none.
    func testTheSettingsLookIsWrittenForAToggle() throws {
        let sheet = StyleSheet {
            Style<Toggle>().textColor(.green).background(.green)
            Style<Toggle>(.toolbarToggle).textColor(.gray).font(.weight(.semibold))
            Style<Toggle>(.toolbarToggle(.bottom)).textColor(.red)
            Style<Toggle>(.ruled).textColor(.blue)
        }
        for edge in [ToolbarEdge.top, .bottom] {
            let patches = bar(Renders(), edge, styles: sheet) {
                Toggle("Grid", isOn: false)
                Toggle("Pin", isOn: false).placement(at: .end)
                Toggle("Ruler", isOn: false).style(.ruled)
            }
            for words in ["Grid", "Pin"] {
                let setting = try item(words, in: patches)
                XCTAssertEqual(setting.properties["textColor"], edge == .top ? gray : red, "\(edge) \(words)")
                XCTAssertEqual(setting.properties[FontElementContract.fontWeight.token], FontWeight.semibold.memberValue)
                XCTAssertNil(setting.properties["background"], "a page's toggles' look reaches no bar")
            }
            XCTAssertEqual(try item("Ruler", in: patches).properties["textColor"], blue, "its own key")
        }
    }

    /// The look of a bar's groups dresses every group on a bar: one its author declared, and a lone item's own.
    func testAGroupStyleDressesEveryGroupOnABar() throws {
        let sheet = StyleSheet { Style<ToolbarGroup>(.toolbarGroup).background(.green) }
        let patches = bar(styles: sheet) {
            ToolbarGroup { Button("Add") {} }
            Button("Sort") {}
        }

        XCTAssertEqual(try group(of: "Add", in: patches).properties["background"], Material.color(Color(hex: 0x008000)).memberValue)
        XCTAssertEqual(try group(of: "Sort", in: patches).properties["background"], Material.color(Color(hex: 0x008000)).memberValue)
    }

    /// What a sheet dressing a bar's groups, actions and settings lands on a page's bar at either edge: each item's
    /// values and the states it wears, a page's button styles reaching none of them.
    private func barLook(_ sheet: StyleSheet, on edge: ToolbarEdge) -> [String] {
        let pin = State(wrappedValue: false)
        var lines: [String] = []
        do {
            let page = Text("Page").toolbar(edge) {
                ToolbarGroup {
                    Button("Save") {}
                    Toggle("Pin", isOn: pin.projectedValue)
                }
                Button("Share") {}.textColor(.green)
                Button("Sign out") {}.placement(at: .end).style(.outlined)
                Button("Delete") {}.role(.destructive)
                Button("Keyed") {}.style(.keyed)
            }.node
            func walk(_ node: Node) {
                if [ToolbarGroupContract.nodeType, ToolbarButtonContract.nodeType, ToolbarToggleContract.nodeType]
                    .contains(node.type) {
                    let dressed = styled(node, with: sheet)
                    let words = node.properties[TextElementContract.text.token]?.string ?? "group"
                    let values = dressed.properties.filter { $0.key != TextElementContract.text.token }
                        .map { "\($0.key.name.split(separator: ".").last ?? "")=\(said($0.value))" }.sorted()
                    let states = dressed.controlStates.map { state in
                        "\(state.key.name){\(state.setters.map { "\($0.key.name.split(separator: ".").last ?? "")=\(said($0.value))" }.sorted().joined(separator: " "))}"
                    }
                    lines.append(([words] + values + states).joined(separator: " "))
                }
                node.children.forEach(walk)
            }
            walk(page)
        }
        return lines
    }

    /// A value as a line of the transcript says it: a color in hex, a list in brackets.
    private func said(_ value: MemberValue) -> String {
        switch value {
        case .color(let red, let green, let blue, let alpha):
            "#" + [red, green, blue, alpha].map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
        case .values(let values): "[" + values.map(said).joined(separator: ",") + "]"
        case .numbers(let numbers): "[" + numbers.map { "\($0)" }.joined(separator: ",") + "]"
        case .number(let number): "\(number)"
        case .enumeration(let number): "e\(number)"
        case .bool(let bool): "\(bool)"
        default: "\(value)"
        }
    }

    /// THE BAR'S LOOK STANDS AS IT STOOD: a sheet saying every member and state of a bar's items - written for the
    /// kinds of view an author places there - lands as the bar's own kinds' did, on either edge; a page's key written
    /// before its place names its look on the bar too.
    func testTheBarsLookLandsAsPinned() throws {
        let sheet = StyleSheet {
            Style<Button>().background(.red)
            Style<Button>(role: .destructive).textColor(.red)
            Style<Button>(.keyed).background(.blue)
            Style<ToolbarGroup>(.toolbarGroup)
                .background(.white).shape(.roundedRectangle(12)).stroke(.gray).lineWidth(1).padding(3).spacing(2)
                .controlState(.hovered) { $0.stroke(.blue) }
            Style<Button>(.toolbarButton)
                .font(.weight(.semibold)).shape(.roundedRectangle(9)).padding(horizontal: 12, vertical: 0)
                .textColor(.gray)
                .controlState(.hovered) { $0.background(.gray) }
                .controlState(.pressed) { $0.background(.green) }
            Style<Button>(.outlined).stroke(.blue).lineWidth(1)
            Style<Toggle>(.toolbarToggle)
                .font(.weight(.semibold)).shape(.roundedRectangle(9))
                .controlState(.hovered) { $0.background(.gray) }
                .controlState(.on) { $0.textColor(.blue) }
        }
        let top = barLook(sheet, on: .top)
        let box = "background=#ffffffff lineWidth=1.0 padding=[3.0,3.0,3.0,3.0]"
        let outline = "stroke=[e1,#808080ff] Hovered{stroke=[e1,#0000ffff]}"
        let group = "group \(box) shape=[e1,12.0] spacing=2.0"
        let face = "fontWeight=e2 padding=[12.0,0.0,12.0,0.0]"
        let states = "Hovered{background=#808080ff} Pressed{background=#008000ff}"
        // Share's own color over the style's; Sign out's key standing in place of the one every action wears;
        // Delete's role and every action's page style reaching none; Keyed's key, written before its place, naming
        // its look there.
        XCTAssertEqual(top, [
            "\(group) \(outline)",
            "Save \(face) shape=[e1,9.0] textColor=#808080ff \(states)",
            "Pin fontWeight=e2 isOn=false shape=[e1,9.0] Hovered{background=#808080ff} On{textColor=#0000ffff}",
            "\(group) standsAlone=true \(outline)",
            "Share \(face) shape=[e1,9.0] textColor=#008000ff \(states)",
            "group \(box) position=e0 shape=[e1,12.0] spacing=2.0 standsAlone=true \(outline)",
            "Sign out lineWidth=1.0 stroke=[e1,#0000ffff]",
            "\(group) standsAlone=true \(outline)",
            "Delete \(face) role=e1 shape=[e1,9.0] textColor=#808080ff \(states)",
            "\(group) standsAlone=true \(outline)",
            "Keyed background=#0000ffff",
        ])
        XCTAssertEqual(
            barLook(sheet, on: .bottom).map { $0.split(separator: " ").filter { $0 != "barEdge=e1" }.joined(separator: " ") }, top,
            "the foot's items dressed as the top's")
    }

    /// A group's style says the room between its buttons and inside it, and a button's the room inside it.
    func testAStyleSaysTheRoomOfAGroupAndAButton() throws {
        let sheet = StyleSheet {
            Style<ToolbarGroup>(.toolbarGroup).spacing(2).padding(3)
            Style<Button>(.toolbarButton).padding(horizontal: 12, vertical: 0)
        }
        let patches = bar(styles: sheet) { ToolbarGroup { Button("Add") {} } }

        let shown = try group(of: "Add", in: patches)
        XCTAssertEqual(shown.properties["ToolbarGroup.spacing"], .number(2))
        XCTAssertEqual(shown.properties["padding"], Insets(3).memberValue)
        XCTAssertEqual(try item("Add", in: patches).properties["padding"], Insets(horizontal: 12, vertical: 0).memberValue)
    }

    func testWordsAndLabelsHaveSeparateRolesAtBothEdges() throws {
        let sheet = StyleSheet {
            Style<Text>().textColor(.blue)
            Style<Text>(.toolbarText(.bottom)).textColor(.red)
            Style<Text>(.toolbarText).textColor(.gray).font(.weight(.regular))
            Style<Label>(.toolbarLabel).textColor(.green).font(.weight(.semibold))
            Style<Label>(.toolbarLabel(.bottom)).textColor(.blue)
        }
        for edge in [ToolbarEdge.top, .bottom] {
            let patches = bar(Renders(), edge, styles: sheet) {
                Text("Text").placement(at: .start)
                Label("Label", icon: "mark.png").placement(at: .end)
                ToolbarGroup {
                    Label("Grouped label", icon: "mark.png")
                    Text("Grouped text")
                    Label("Local", icon: "mark.png").textColor(.red)
                }
            }
            for words in ["Text", "Grouped text"] {
                let text = try item(words, in: patches)
                XCTAssertEqual(text.properties[.textColor], edge == .bottom ? red : gray)
                XCTAssertEqual(text.properties[.fontWeight], FontWeight.regular.memberValue)
            }
            for words in ["Label", "Grouped label"] {
                let label = try item(words, in: patches)
                XCTAssertEqual(label.properties[.textColor], edge == .bottom ? blue : Color.green.memberValue)
                XCTAssertEqual(label.properties[.fontWeight], FontWeight.semibold.memberValue)
            }
            XCTAssertEqual(try item("Local", in: patches).properties[.textColor], red)
            XCTAssertEqual(try item("Page", in: patches).properties[.textColor], blue)
        }
    }

    func testALabelsToolbarKeyCannotSelectAStackStyleInPageContent() throws {
        let styles = StyleSheet {
            Style<Label>(StyleKey("status")).textColor(.blue)
            Style<Stack>(StyleKey("status")).background(.red)
        }
        let label = Label("Ready", icon: "mark.png").style(StyleKey<Label>("status"))
        let patch = Renders().render(VStack { label }.node, styles: styles)
        XCTAssertFalse(patch.subtree.contains { $0.properties[.background] == Color.red.memberValue })
    }

    func testABarLooksUpTheSameKeyByTheAuthorsType() throws {
        let text = StyleKey<Text>("status")
        let label = StyleKey<Label>("status")
        let sheet = StyleSheet {
            Style<Text>(text).textColor(.red)
            Style<Label>(label).textColor(.blue)
        }
        let patches = bar(styles: sheet) {
            Label("Saved", icon: "mark.png").style(label)
            Text("Ready").style(text)
        }
        XCTAssertEqual(try item("Saved", in: patches).properties[.textColor], blue)
        XCTAssertEqual(try item("Ready", in: patches).properties[.textColor], red)
    }

    /// AN EDGE'S LOOK STANDS OVER ITS ROLE ON EVERY ROAD TO A BAR: what the bottom's look says, the foot's actions
    /// and groups wear - written in a group, alone, placed, a menu, a link, a picker - and the top's never; what it
    /// leaves unsaid they wear as the role says.
    func testAnEdgesLookStandsOverItsRoleOnEveryRoad() throws {
        let chosen = State(wrappedValue: "Name")
        let sheet = StyleSheet {
            Style<Button>(.toolbarButton).textColor(.gray).font(.weight(.semibold))
            Style<Button>(.toolbarButton(.bottom)).textColor(.red)
            Style<ToolbarGroup>(.toolbarGroup).background(.white).padding(3)
            Style<ToolbarGroup>(.toolbarGroup(.bottom)).background(.red)
        }
        for edge in [ToolbarEdge.top, .bottom] {
            let patches = bar(Renders(), edge, styles: sheet) {
                ToolbarGroup { Button("Grouped") {} }
                Button("Alone") {}
                Button("Placed") {}.placement(at: .end)
                Menu("Menu") { Button("A") {} }
                Menu("Placed menu") { Button("B") {} }.placement(at: .end)
                Link("Link", address: "https://example.com")
                Link("Placed link", address: "https://example.com").placement(at: .end)
                Picker(["Name", "Date"], selection: chosen.projectedValue)
            }
            let actions = patches.filter { $0.type == ToolbarButtonContract.nodeType }
            let groups = patches.filter { $0.type == ToolbarGroupContract.nodeType }
            XCTAssertEqual(actions.count, 8, "\(edge)")
            XCTAssertEqual(groups.count, 8, "\(edge)")
            for action in actions {
                XCTAssertEqual(action.properties["textColor"], edge == .top ? gray : red, "\(edge) \(action.properties[TextElementContract.text.token] ?? MemberValue.nothing)")
                XCTAssertEqual(action.properties[FontElementContract.fontWeight.token], FontWeight.semibold.memberValue, "the role under it")
            }
            for group in groups {
                XCTAssertEqual(group.properties["background"], edge == .top ? Material.color(.white).memberValue : Material.color(Color(hex: 0xFF0000)).memberValue, "\(edge)")
                XCTAssertEqual(group.properties["padding"], Insets(3).memberValue, "the role under it")
            }
        }
    }

    /// AN OWN KEY NAMES ITS LOOK FOR THE KIND OF VIEW ITS AUTHOR WROTE, in the role's place: a button's and a
    /// menu's by a key of `Button`, a link's of `Link`, a picker's of `Picker`, before its place or after; a key no
    /// style is filed under, or none, gives the role's back, and the platform's own look none.
    func testAnOwnKeyNamesTheLookOfItsAuthorsKind() throws {
        let chosen = State(wrappedValue: "Name")
        let sheet = StyleSheet {
            Style<Button>(.toolbarButton).textColor(.gray)
            Style<Button>(.keyed).textColor(.green)
            Style<Link>(.linked).textColor(.green)
            Style<Picker>(.picked).textColor(.green)
        }
        let patches = bar(styles: sheet) {
            Button("Keyed") {}.style(.keyed)
            Button("Placed keyed") {}.placement(at: .end).style(.keyed)
            Menu("Menu keyed") { Button("A") {} }.style(.keyed)
            Link("Linked", address: "https://example.com").style(.linked)
            Picker(["Name", "Date"], selection: chosen.projectedValue).style(.picked)
            Button("Unfiled") {}.style(.unfiled)
            Button("Unkeyed") {}.style(.keyed).placement(at: .end).style(nil)
            Button("Platform") {}.style(.platform)
        }

        for words in ["Keyed", "Placed keyed", "Menu keyed", "Linked", "Name"] {
            XCTAssertEqual(try item(words, in: patches).properties["textColor"], green, words)
        }
        XCTAssertEqual(try item("Unfiled", in: patches).properties["textColor"], gray, "no style filed: the role's")
        XCTAssertEqual(try item("Unkeyed", in: patches).properties["textColor"], gray, "no key: the role's")
        XCTAssertNil(try item("Platform", in: patches).properties["textColor"], "the platform's own look")
    }

    /// A SETTING'S LOOK FOLLOWS THE ACTIONS' RULES: the platform's own look asked wears none, a sheet written anew
    /// dresses it again, the bottom's state stands over the role's setter by setter.
    func testASettingsLookFollowsTheActionsRules() throws {
        let colored = StyleSheet { Style<Toggle>(.toolbarToggle).textColor(.gray) }
        XCTAssertEqual(try item("Grid", in: bar(styles: colored) { Toggle("Grid", isOn: false) }).properties["textColor"], gray)
        XCTAssertNil(try item("Grid", in: bar(styles: colored) { Toggle("Grid", isOn: false).style(.platform) })
            .properties["textColor"], "the platform's own look")

        let sheet = StyleSheet {
            Style<Toggle>(.toolbarToggle).controlState(.hovered) { $0.background(.gray).textColor(.gray) }
            Style<Toggle>(.toolbarToggle(.bottom)).controlState(.hovered) { $0.background(.red) }
        }

        let renders = Renders()
        let tree = { VStack { Text("Page").toolbar(.bottom) { Toggle("Grid", isOn: false) } }.node }
        let setting = try item("Grid", in: renders.render(tree(), styles: sheet).subtree)
        let lit = fire(renders, setting, "pointerEntered")
        XCTAssertEqual(lit?.properties["background"], Material.color(Color(hex: 0xFF0000)).memberValue)
        XCTAssertEqual(lit?.properties["textColor"], gray, "the role's setter beside the bottom's")

        let anew = StyleSheet { Style<Toggle>(.toolbarToggle).textColor(.green) }
        XCTAssertEqual(renders.settled(tree(), styles: anew).subtree
            .first { $0.type == ToolbarToggleContract.nodeType }?.properties["textColor"], green, "a sheet written anew")
    }

    /// A page's button asking for the look of the bar's actions at an edge wears it over the role's.
    func testAPagesButtonAskingForAnEdgesLookWearsItOverTheRoles() throws {
        let sheet = StyleSheet {
            Style<Button>(.toolbarButton).textColor(.gray).font(.weight(.semibold))
            Style<Button>(.toolbarButton(.bottom)).textColor(.red)
        }
        let button = Renders().render(VStack { Button("Save") {}.style(.toolbarButton(.bottom)) }.node, styles: sheet)
            .subtree.first { $0.type == ButtonContract.nodeType }
        XCTAssertEqual(button?.properties["textColor"], red)
        XCTAssertEqual(button?.properties[FontElementContract.fontWeight.token], FontWeight.semibold.memberValue)
    }

    /// A group's style written with no key dresses no group, which is said: its look is its role's.
    func testAGroupsStyleWithNoKeyDressesNoGroup() throws {
        let sheet = StyleSheet { Style<ToolbarGroup>().background(.green) }
        XCTAssertNil(try group(of: "Add", in: bar(styles: sheet) { ToolbarGroup { Button("Add") {} } }).properties["background"])
        XCTAssertTrue(hasComplained(BarRole.groupWithNoRole))
    }

    /// A DECLARED GROUP MOVED TO ANOTHER EDGE IS DRESSED FOR THE EDGE IT REACHES, its action too, whichever way it moves.
    func testADeclaredGroupMovedToAnotherEdgeIsDressedForIt() throws {
        let sheet = StyleSheet {
            Style<Button>(.toolbarButton).textColor(.gray)
            Style<Button>(.toolbarButton(.bottom)).textColor(.red)
            Style<ToolbarGroup>(.toolbarGroup).background(.white)
            Style<ToolbarGroup>(.toolbarGroup(.bottom)).background(.red)
        }
        let foot = State(wrappedValue: false)
        let renders = Renders()
        let tree = {
            VStack { Text("Page").toolbar(foot.wrappedValue ? .bottom : .top) { ToolbarGroup { Button("Save") {} } } }.node
        }
        _ = renders.render(tree(), styles: sheet)

        for (atTheFoot, words, background) in [(true, red, 0xFF0000), (false, gray, 0xFFFFFF)] {
            Renderer.shared.clearInvalidation()
            foot.wrappedValue = atTheFoot
            let moved = renders.settled(tree(), styles: sheet, changed: Renderer.shared.pendingChanges).subtree
            let action = try XCTUnwrap(moved.first { $0.type == ToolbarButtonContract.nodeType })
            let group = try XCTUnwrap(moved.first { $0.type == ToolbarGroupContract.nodeType })
            XCTAssertEqual(action.properties["textColor"], words)
            XCTAssertEqual(group.properties["background"], Material.color(Color(hex: UInt32(background))).memberValue)
        }
    }

    /// AN EXTENSION'S ACTION ON A BAR WEARS THE LOOK OF THE BAR'S ACTIONS at its edge, as an application's does.
    func testAnExtensionsActionWearsTheBarsLook() throws {
        let sheet = StyleSheet {
            Style<Button>(.toolbarButton).textColor(.gray)
            Style<Button>(.toolbarButton(.bottom)).textColor(.red)
        }
        let patches = bar(Renders(), .bottom, styles: sheet) { ExtensionAction(words: "Scan") }
        XCTAssertEqual(try item("Scan", in: patches).properties["textColor"], red)
    }

    /// A SHEET WRITTEN ANEW DRESSES AN ACTION ASKING BY ITS KEY AGAIN: the keyed look while a sheet files it, the
    /// role's while none does, and the keyed one again.
    func testASheetWrittenAnewDressesAKeyedActionAgain() throws {
        let filed = StyleSheet {
            Style<Button>(.toolbarButton).textColor(.gray)
            Style<Button>(.keyed).textColor(.green)
        }
        let unfiled = StyleSheet { Style<Button>(.toolbarButton).textColor(.gray) }
        let renders = Renders()
        let tree = { VStack { Text("Page").toolbar { Button("Keyed") {}.style(.keyed) } }.node }
        let color = { (patch: HostPatch) in patch.subtree.first { $0.type == ToolbarButtonContract.nodeType }?.properties["textColor"] }

        XCTAssertEqual(color(renders.render(tree(), styles: filed)), green)
        XCTAssertEqual(color(renders.settled(tree(), styles: unfiled)), gray, "no style filed under its key")
        XCTAssertEqual(color(renders.settled(tree(), styles: filed)), green, "filed again")
    }

    /// AN EDGE'S STATES STAND OVER ITS ROLE'S SETTER BY SETTER: under the pointer the foot's action wears what the
    /// bottom's hovered state says and what the role's says beside it.
    func testAnEdgesStatesStandOverItsRolesSetterBySetter() throws {
        let sheet = StyleSheet {
            Style<Button>(.toolbarButton).controlState(.hovered) { $0.background(.gray).textColor(.gray) }
            Style<Button>(.toolbarButton(.bottom)).controlState(.hovered) { $0.background(.red) }
        }
        let renders = Renders()
        let action = try item("Save", in: bar(renders, .bottom, styles: sheet) { Button("Save") {} })
        let lit = fire(renders, action, "pointerEntered")
        XCTAssertEqual(lit?.properties["background"], Material.color(Color(hex: 0xFF0000)).memberValue)
        XCTAssertEqual(lit?.properties["textColor"], gray)
    }

    /// A BAR MOVED TO ANOTHER EDGE, OR A SHEET WRITTEN ANEW, DRESSES ITS ITEMS AGAIN as they stand.
    func testAnEdgeOrASheetWrittenAnewDressesTheItemsAgain() throws {
        let sheet = StyleSheet {
            Style<Button>(.toolbarButton).textColor(.gray)
            Style<Button>(.toolbarButton(.bottom)).textColor(.red)
        }
        let foot = State(wrappedValue: false)
        let renders = Renders()
        let tree = { VStack { Text("Page").toolbar(foot.wrappedValue ? .bottom : .top) { Button("Save") {} } }.node }
        XCTAssertEqual(try item("Save", in: renders.render(tree(), styles: sheet).subtree).properties["textColor"], gray)

        Renderer.shared.clearInvalidation()
        foot.wrappedValue = true
        let moved = renders.settled(tree(), styles: sheet, changed: Renderer.shared.pendingChanges).subtree
        XCTAssertEqual(moved.first { $0.type == ToolbarButtonContract.nodeType }?.properties["textColor"], red,
                       "moved to the foot")

        let anew = StyleSheet { Style<Button>(.toolbarButton(.bottom)).textColor(.green) }
        let restyled = renders.settled(tree(), styles: anew).subtree
        XCTAssertEqual(restyled.first { $0.type == ToolbarButtonContract.nodeType }?.properties["textColor"], green,
                       "a sheet written anew")
    }

    /// AN ITEM NO BAR SHOWS IS SAID AND TAKES NO PLACE: a view of the application's own wearing `ToolbarItem` is a page's
    /// button there, which no host stands on a bar.
    func testAnItemNoBarShowsIsSaidAndTakesNoPlace() throws {
        let patches = bar { SaveAction() }

        XCTAssertNil(patches.first { $0.type == ToolbarGroupContract.nodeType }, "it takes no place on the bar")
        XCTAssertTrue(hasComplained("SaveAction on a bar stands nowhere"), "and is said by its type")
    }

    /// A LABEL'S KEY ON A BAR IS NO WORD OF PAGE CONTENT: what is written after it, before its place or after, says
    /// nothing.
    func testALabelsKeyOnABarSaysNothingOfPageContent() throws {
        let key = StyleKey<Label>("status")
        let said = WindowDiagnostics()
        let patches = said.observing {
            bar {
                Label("Saved", icon: "mark.png").style(key).padding(4)
                Label("Synced", icon: "mark.png").placement(at: .start).style(key).textColor(.red)
                Label("Sent", icon: "mark.png").style(key).placement(at: .end).textColor(.red)
            }
        }
        XCTAssertEqual(said.complaints.map(\.message), [])
        XCTAssertEqual(try item("Synced", in: patches).properties[.textColor], red)
    }

    /// A MODIFIER OF AN EXTENSION'S PLACED ITEM RUNS ONCE, whatever type its item's modifiers answer.
    func testAPlacedExtensionsModifierRunsOnce() {
        struct Action: ToolbarItem, PropertyContainer {
            var node = Node(contract: ToolbarButtonContract.self)

            func modified(_ change: (inout Node) -> Void) -> Node {
                var copy = node
                change(&copy)
                return copy
            }
        }

        var calls = 0
        let placed = Action().placement(at: .end).modified {
            calls += 1
            $0.write(TextElementContract.text, "\(calls)")
        }
        XCTAssertEqual(calls, 1, "one modifier, one application")
        XCTAssertEqual(placed.node.properties[TextElementContract.text.token],
                       .string("1"))
    }
}

/// An action an extension writes on a bar itself: a bar's action node of its own making, its words written.
private struct ExtensionAction: ToolbarItem {
    var node = Node(contract: ToolbarButtonContract.self)

    init(words: String) {
        node.write(TextElementContract.text, words)
    }
}

/// A view of the application's own wearing `ToolbarItem`: its body is a page's button.
private struct SaveAction: View, ToolbarItem {
    var body: some View { Button("Save") {} }
}
