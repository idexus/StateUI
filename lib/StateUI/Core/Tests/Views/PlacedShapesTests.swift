// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization
import XCTest
@_spi(Host) @testable import StateUI

/// What a `Button`, a `Menu` and a `Toggle` placed on a bar take after `.placement` - who it is, its role, its menu, its look
/// there, its place and its hiding with the sidebar - hands the hosts the patch recorded below, and one written with
/// what a bar cannot honor is said once and stands on no bar.
@MainActor
final class PlacedShapesTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// What a patch holds: each element's kind, who it is, its properties and the events it raises.
    private func shape(_ patch: HostPatch) -> String {
        "\(patch.type.name) \(patch.id) \(patch.properties.sorted { $0.key.name < $1.key.name }.map { "\($0.key.name)=\($0.value)" }) "
            + "\((patch.events?.keys.map(\.name) ?? []).sorted()) [\(patch.children.map(shape).joined(separator: ", "))]"
    }

    /// The bar a page holding `items` at the top is handed.
    private func bar(_ items: @escaping () -> ToolbarContent) -> String {
        shape(Renders().render(VStack { Text("Page").toolbar(.top, items) }.node))
    }

    /// The bars every spelling stands in, by name.
    private var spellings: [(String, String)] {
        let key = StyleKey<Button>("barAction")
        return [
            ("a button, every kept member after its place", bar {
                ToolbarBuilder.buildExpression(Button("Save") {}.placement(.sidebar, at: .end, order: 2).id("save")
                    .role(.destructive).style(key).hidesWithSidebar(true).menu { Button("Save as") {} })
            }),
            ("a button hiding with its sidebar first", bar {
                ToolbarBuilder.buildExpression(Button("Add") {}.hidesWithSidebar(false).placement(at: .start))
            }),
            ("a menu, every kept member after its place", bar {
                ToolbarBuilder.buildExpression(Menu("Sort") { Button("By name") {} }.placement(at: .overflow, order: 1)
                    .id("sort").style(key).hidesWithSidebar(true))
            }),
            ("a toggle, every kept member after its place", bar {
                ToolbarBuilder.buildExpression(Toggle("Ruler", isOn: true).placement(.sidebar, at: .end, order: 2)
                    .id("ruler").icon(on: "ruler_on.png", off: "ruler.png").keyboardShortcut("r")
                    .style(StyleKey<ToolbarToggle>("barSetting")).hidesWithSidebar(true).onToggled { _ in })
            }),
            ("a toggle hiding with its sidebar first", bar {
                ToolbarBuilder.buildExpression(Toggle("Grid", isOn: false).hidesWithSidebar(false).placement(at: .start))
            }),
            ("a toggle of a state, placed", bar {
                ToolbarBuilder.buildExpression(Toggle("Ruler", isOn: Self.ruler.projectedValue).placement(at: .end))
            }),
            ("a link, every kept member after its place", bar {
                ToolbarBuilder.buildExpression(Link("Swift", address: "https://www.swift.org").placement(.sidebar, at: .end, order: 2)
                    .id("swift").style(StyleKey<Link>(key.name)).hidesWithSidebar(true))
            }),
            ("a link hiding with its sidebar first", bar {
                ToolbarBuilder.buildExpression(Link("Blog", address: "https://www.swift.org/blog").hidesWithSidebar(false).placement(at: .start))
            }),
        ]
    }

    /// The shapes each spelling handed the hosts, recorded from the tree while a placed item was a `ToolbarButton` - a
    /// placed setting a `ToolbarToggle`.
    private let recorded: [String: String] = [
        "a button, every kept member after its place":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.hidesWithSidebar=bool(true)", "ToolbarGroup.order=number(2.0)", "ToolbarGroup.pane=enumeration(0)", "ToolbarGroup.position=enumeration(0)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton "save" ["ActionElement.role=enumeration(1)", "TextElement.text=string(\"Save\")"] ["ClickElement.clicked"] [ButtonMenu 4 [] [] [MenuItem 5 ["TextElement.text=string(\"Save as\")"] ["ClickElement.clicked"] []]]]]]"#,
        "a button hiding with its sidebar first":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.hidesWithSidebar=bool(false)", "ToolbarGroup.position=enumeration(1)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["TextElement.text=string(\"Add\")"] ["ClickElement.clicked"] []]]]"#,
        "a menu, every kept member after its place":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.hidesWithSidebar=bool(true)", "ToolbarGroup.order=number(1.0)", "ToolbarGroup.position=enumeration(2)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton "sort" ["ButtonMenuElement.menuOpening=enumeration(3)", "TextElement.text=string(\"Sort\")"] [] [ButtonMenu 4 [] [] [MenuItem 5 ["TextElement.text=string(\"By name\")"] ["ClickElement.clicked"] []]]]]]"#,
        "a toggle, every kept member after its place":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.hidesWithSidebar=bool(true)", "ToolbarGroup.order=number(2.0)", "ToolbarGroup.pane=enumeration(0)", "ToolbarGroup.position=enumeration(0)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarToggle "ruler" ["IconElement.icon=string(\"ruler_on.png\")", "ShortcutElement.keyboardShortcut=values([StateUI.MemberValue.string(\"r\"), StateUI.MemberValue.enumeration(1)])", "TextElement.text=string(\"Ruler\")", "ToggleElement.isOn=bool(true)", "ToggleElement.offIcon=string(\"ruler.png\")"] ["ToggleElement.toggled"] []]]]"#,
        "a toggle hiding with its sidebar first":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.hidesWithSidebar=bool(false)", "ToolbarGroup.position=enumeration(1)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarToggle 4 ["TextElement.text=string(\"Grid\")", "ToggleElement.isOn=bool(false)"] [] []]]]"#,
        "a link, every kept member after its place":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.hidesWithSidebar=bool(true)", "ToolbarGroup.order=number(2.0)", "ToolbarGroup.pane=enumeration(0)", "ToolbarGroup.position=enumeration(0)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton "swift" ["TextElement.text=string(\"Swift\")"] ["ClickElement.clicked"] []]]]"#,
        "a link hiding with its sidebar first":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.hidesWithSidebar=bool(false)", "ToolbarGroup.position=enumeration(1)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarButton 4 ["TextElement.text=string(\"Blog\")"] ["ClickElement.clicked"] []]]]"#,
        "a toggle of a state, placed":
            #"Stack 1 ["Stack.orientation=enumeration(1)"] [] [Text 2 ["TextElement.text=string(\"Page\")"] [] [ToolbarGroup 3 ["ToolbarGroup.position=enumeration(0)", "ToolbarGroup.standsAlone=bool(true)"] [] [ToolbarToggle 4 ["TextElement.text=string(\"Ruler\")", "ToggleElement.isOn=bool(true)"] ["ToggleElement.toggled"] []]]]"#,
    ]

    /// The state a placed toggle's spelling turns.
    private static let ruler = State(wrappedValue: true)

    func testEveryPlacedSpellingHandsTheHostsWhatItDid() {
        XCTAssertEqual(Set(recorded.keys), Set(spellings.map(\.0)), "every spelling recorded")
        for (name, made) in spellings {
            XCTAssertEqual(made, recorded[name], name)
        }
    }

    /// What a button or a menu takes is the same said before its place or after: one patch either way.
    func testWhatABarTakesIsTheSameBeforeItsPlaceOrAfter() {
        let enabled = State(wrappedValue: false)
        let buttons: [(String, (Button) -> Button, (PlacedButton) -> PlacedButton)] = [
            ("isEnabled", { $0.isEnabled(false) }, { $0.isEnabled(false) }),
            ("isEnabled from a state", { $0.isEnabled(enabled.projectedValue) }, { $0.isEnabled(enabled.projectedValue) }),
            ("icon", { $0.icon(.platform(.delete)) }, { $0.icon(.platform(.delete)) }),
            ("shows", { $0.shows(.iconOnly) }, { $0.shows(.iconOnly) }),
            ("keyboardShortcut", { $0.keyboardShortcut("s") }, { $0.keyboardShortcut("s") }),
            ("accessibilityLabel", { $0.accessibilityLabel("Clear all") }, { $0.accessibilityLabel("Clear all") }),
            ("role", { $0.role(.destructive) }, { $0.role(.destructive) }),
            ("id", { $0.id("clear") }, { $0.id("clear") }),
            ("menu", { $0.menu { Button("Clear all") {} } }, { $0.menu { Button("Clear all") {} } }),
            ("contextMenu", { $0.contextMenu { Button("Clear all") {} } }, { $0.contextMenu { Button("Clear all") {} } }),
            ("controlState", { $0.controlState(.hovered) { $0.opacity(0.5) } },
             { $0.controlState(.hovered) { $0.opacity(0.5) } }),
        ]
        for (name, before, after) in buttons {
            XCTAssertEqual(bar { ToolbarBuilder.buildExpression(before(Button("Clear") {}).placement(at: .overflow)) },
                           bar { ToolbarBuilder.buildExpression(after(Button("Clear") {}.placement(at: .overflow))) }, name)
        }
        let menus: [(String, (Menu) -> Menu, (PlacedMenu) -> PlacedMenu)] = [
            ("isEnabled", { $0.isEnabled(false) }, { $0.isEnabled(false) }),
            ("shows", { $0.shows(.iconOnly) }, { $0.shows(.iconOnly) }),
            ("showsMenuArrow", { $0.showsMenuArrow(false) }, { $0.showsMenuArrow(false) }),
            ("contextMenu", { $0.contextMenu { Button("By date") {} } }, { $0.contextMenu { Button("By date") {} } }),
            ("id", { $0.id("sort") }, { $0.id("sort") }),
            ("accessibilityLabel", { $0.accessibilityLabel("Sort the list") }, { $0.accessibilityLabel("Sort the list") }),
        ]
        let links: [(String, (Link) -> Link, (PlacedLink) -> PlacedLink)] = [
            ("isEnabled", { $0.isEnabled(false) }, { $0.isEnabled(false) }),
            ("isEnabled from a state", { $0.isEnabled(enabled.projectedValue) }, { $0.isEnabled(enabled.projectedValue) }),
            ("accessibilityLabel", { $0.accessibilityLabel("The Swift site") }, { $0.accessibilityLabel("The Swift site") }),
            ("id", { $0.id("swift") }, { $0.id("swift") }),
            ("contextMenu", { $0.contextMenu { Button("Copy") {} } }, { $0.contextMenu { Button("Copy") {} } }),
            ("controlState", { $0.controlState(.hovered) { $0.opacity(0.5) } },
             { $0.controlState(.hovered) { $0.opacity(0.5) } }),
        ]
        for (name, before, after) in links {
            XCTAssertEqual(
                bar { ToolbarBuilder.buildExpression(before(Link("Swift", address: "a:")).placement(at: .overflow)) },
                bar { ToolbarBuilder.buildExpression(after(Link("Swift", address: "a:").placement(at: .overflow))) },
                "link: " + name)
        }
        for (name, before, after) in menus {
            XCTAssertEqual(
                bar { ToolbarBuilder.buildExpression(before(Menu("Sort") { Button("By name") {} }).placement(at: .end)) },
                bar { ToolbarBuilder.buildExpression(after(Menu("Sort") { Button("By name") {} }.placement(at: .end))) },
                name)
        }
    }

    /// Being enabled from a state, said after its place, is read as the bar's button is described: a write describes
    /// it again and the host is handed the value.
    func testBeingEnabledFromAStateAfterItsPlaceFollowsTheState() throws {
        let enabled = State(wrappedValue: true)
        let renders = Renders()
        let first = renders.render(VStack {
            Text("Page").toolbar(.top) {
                Button("Clear") {}.placement(at: .overflow).isEnabled(enabled.projectedValue)
            }
        }.node)
        let item = try XCTUnwrap(first.subtree.first { $0.type == ToolbarButtonContract.nodeType })
        XCTAssertEqual(item.properties[EnabledElementContract.isEnabled.token], .bool(true))

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = false
        let again = renders.revisit(changed: Renderer.shared.pendingChanges)
        let written = again.subtree.first { $0.type == ToolbarButtonContract.nodeType }
        XCTAssertEqual(written?.properties[EnabledElementContract.isEnabled.token], .bool(false))
    }

    /// Placed, a button's, a link's and a menu's style is its own kind's key, the platform's or none, each said
    /// plainly.
    func testAPlacedItemsStyleIsItsOwnKindsKey() {
        let key = StyleKey<Button>("barAction"), linked = StyleKey<Link>("barAction")
        for written in [Button("Save") {}.placement(at: .end).style(nil), Button("Save") {}.placement(at: .end).style(.platform),
                        Button("Save") {}.placement(at: .end).style(key)] {
            XCTAssertFalse(bar { ToolbarBuilder.buildExpression(written) }.isEmpty)
        }
        for written in [Link("Swift", address: "a:").placement(at: .end).style(nil),
                        Link("Swift", address: "a:").placement(at: .end).style(.platform),
                        Link("Swift", address: "a:").placement(at: .end).style(linked)] {
            XCTAssertFalse(bar { ToolbarBuilder.buildExpression(written) }.isEmpty)
        }
        for written in [Menu("Sort") { Button("A") {} }.placement(at: .end).style(nil),
                        Menu("Sort") { Button("A") {} }.placement(at: .end).style(.platform)] {
            XCTAssertFalse(bar { ToolbarBuilder.buildExpression(written) }.isEmpty)
        }
    }

    /// A button written with what a bar cannot honor is said once, where the bar's builder makes it, and stands on no
    /// bar.
    func testARefusedPlacedButtonIsSaidOnceAndStandsOnNoBar() {
        let heard = Mutex<[String]>([])
        Complaints.route { words in heard.withLock { $0.append(words) } }
        defer { Complaints.route(to: nil) }
        let made = bar { ToolbarBuilder.buildExpression(Button("Pan") {}.onPanUpdated { _ in }.placement(at: .end)) }
        XCTAssertEqual(heard.withLock { $0 }.count, 1, "\(heard.withLock { $0 })")
        XCTAssertFalse(made.contains("ToolbarButton"), made)
    }
}
