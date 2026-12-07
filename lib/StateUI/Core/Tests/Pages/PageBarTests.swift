// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a page hangs on its bars: the toolbar and the desktop menu bar.
//
// Both are lists of things that are NOT views, so they have no case in
// ControlTests - this is where every modifier they declare is covered. A page
// declares its toolbar groups and its menus where their state lives; what its
// view says is in the message that brings it.

import XCTest
@_spi(Host) @testable import StateUI

/// A page with toolbar groups and a menu declared on its content.
private struct BarredPage: View {
    var body: some View {
        Text("one")
            .toolbar {
                ToolbarGroup {
                    Button("Save") {}
                        .id("save")
                        .text("Save")
                        .icon("nav_media.png")
                        .shows(.textAndIcon)
                        .isEnabled(true)

                    Button("Delete")
                        .id("delete")
                        .role(.destructive)
                }
                .placement(at: .overflow)
                .hidesWithSidebar(true)
                .isEnabled(false)
                .spacing(2)

                Button("Undo")
                    .id("undo")
                    .placement(.sidebar, at: .start, order: 1)
                    .hidesWithSidebar(true)

                ToolbarToggle("Ruler", isOn: true)
                    .id("ruler")
                    .icon(on: "ruler_on.png", off: "ruler.png")
                    .shows(.textAndIcon)
                    .placement(at: .start)
                    .onToggled { _ in }
            }
            .menuBar(order: 1) {
                Menu("File") {
                    Button("New") {}
                        .id("new")
                        .text("New")
                        .icon("nav_media.png")
                        .role(.normal)
                        .isEnabled(true)
                    MenuToggle("Ruler", isOn: false)
                        .id("ruler")
                        .onToggled { _ in }
                    Separator().id("sep")
                    Menu("Recent") {
                        Button("a.txt").id("a")
                    }
                    .id("recent")
                    .isEnabled(true)
                }
                .id("file")
                .isEnabled(true)
            }
            .pageTitle("Notes")
    }
}

@MainActor
final class PageBarTests: XCTestCase {
    /// What the page's first message carries - its `.onCreated` run, and what
    /// it wrote walked in.
    private static func arrived() -> HostPatch {
        Renders().settled(Node.page(BarredPage()))
    }

    /// Each toolbar group and menu bar hangs on the element declaring it,
    /// after its own children, as a collection of its own - which is what lets
    /// the host keep the list in step rather than rebuilding it.
    func testADeclarationHangsOnTheElementDeclaringIt() throws {
        let page = Self.arrived()

        XCTAssertEqual(page.children.map { $0.type }, ["Text"])
        let label = page.children[0]
        XCTAssertEqual(label.children.map { $0.type }, ["ToolbarGroup", "ToolbarGroup", "ToolbarGroup", "MenuBar"])

        let toolbar = label.children[0]
        XCTAssertEqual(toolbar.properties["position"], .enumeration(2), "ToolbarPosition.overflow")
        XCTAssertEqual(toolbar.properties["hidesWithSidebar"], .bool(true))
        XCTAssertNil(toolbar.properties["pane"], "unsaid: its declarer's")
        XCTAssertEqual(toolbar.children.map { $0.id }, [.named("save"), .named("delete")])
        XCTAssertEqual(toolbar.children[0].properties["text"], .string("Save"))
        XCTAssertEqual(toolbar.properties["isEnabled"], .bool(false), "the group's, its items out of reach with it")
        XCTAssertNotNil(toolbar.children[0].events?["clicked"])

        let undo = label.children[1]
        XCTAssertEqual(undo.properties["pane"], .enumeration(0), "SidebarViewPane.sidebar")
        XCTAssertEqual(undo.properties["position"], .enumeration(1), "ToolbarPosition.start")
        XCTAssertEqual(undo.properties["ToolbarGroup.order"], .number(1))
        XCTAssertEqual(undo.properties["hidesWithSidebar"], .bool(true))
        XCTAssertEqual(undo.children.map { $0.id }, [.named("undo")])
        XCTAssertNil(undo.children[0].properties["position"], "the item says nothing of where it stands")

        let ruler = try XCTUnwrap(label.children[2].children.first)
        XCTAssertEqual(ruler.type, "ToolbarToggle")
        XCTAssertEqual(ruler.properties["isOn"], .bool(true))
        XCTAssertEqual(ruler.properties["icon"], .string("ruler_on.png"), "its picture while on")
        XCTAssertEqual(ruler.properties["offIcon"], .string("ruler.png"))
        XCTAssertNotNil(ruler.events?["toggled"])

        let menus = try XCTUnwrap(label.children.first { $0.type == "MenuBar" })
        XCTAssertEqual(menus.properties["MenuBar.order"], .number(1))
        let file = menus.children[0]

        XCTAssertEqual(file.type, "Menu")
        XCTAssertEqual(file.children.map { $0.type },
                       ["MenuItem", "MenuToggle", "MenuSeparator", "Menu"])
        XCTAssertEqual(file.children[3].children[0].properties["text"], .string("a.txt"))
    }

    /// The same guarantee `testEveryModifierIsExercised` gives a control, for
    /// the elements that belong to a page rather than to a view: a modifier no
    /// message carries is one the host can quietly not implement.
    func testEveryToolbarAndMenuModifierIsExercised() throws {
        let sent = Self.keys(in: Self.arrived())

        for source in [
            "ToolbarButton.swift", "ToolbarGroup.swift", "ToolbarToggle.swift", "MenuItem.swift",
            "MenuToggle.swift", "View+MenuBar.swift",
        ] {
            let declared = try SourceTree.propertyKeys(in: source)

            XCTAssertFalse(declared.isEmpty, "the scan found nothing \(source) writes")

            let missing = declared.subtracting(sent).sorted()

            XCTAssertTrue(missing.isEmpty, """
                \(source) declares \(missing.joined(separator: ", ")), which \
                BarredPage does not use.

                These hang off a PAGE rather than sitting in a view, so they \
                have no control case - this is where they are covered.
                """)
        }
    }

    /// Every property name a patch carries, however deep it sits.
    private static func keys(in patch: HostPatch) -> Set<String> {
        patch.children.reduce(into: Set(patch.properties.keys.map { $0.memberName })) { names, child in
            names.formUnion(keys(in: child))
        }
    }

    /// A group declared on an arrangement stands after its pages, and a title
    /// view holds the one view it was given.
    func testAnArrangementsGroupFollowsItsPagesAndATitleViewHoldsOneView() {
        struct Plain: View {
            var body: some View { Text("one") }
        }

        let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Plain() } destination: { _ in Plain() }
            .toolbar { Button("Share").id("share") }
            .titleView { Text("title") }
        let built = stack.node

        XCTAssertEqual(built.children.map { $0.type }.suffix(2), ["ToolbarGroup", "TitleView"], "after the root page")
        XCTAssertEqual(built.children.count, 3)
        XCTAssertEqual(built.children[2].children.map { $0.type }, ["Text"])
    }

    /// A toolbar at a page's foot says so on each of its groups, a label's among them; one at the top says nothing.
    func testAToolbarAtThePagesFootSaysItOnEachGroup() {
        let page = Text("one")
            .toolbar(.bottom) {
                Button("Share")
                Text("3 items").id("count")
            }
            .toolbar { Button("Edit") }

        XCTAssertEqual(page.node.children.map(\.type), ["ToolbarGroup", "ToolbarGroup", "ToolbarGroup"])
        XCTAssertEqual(page.node.children.map { $0.properties["barEdge"] }, [.enumeration(1), .enumeration(1), nil])
        XCTAssertEqual(page.node.children[1].children.map(\.type), ["ToolbarLabel"])
    }

    /// An item in a group stands where its group does: its own placement is
    /// left out, and said once.
    func testAnItemsPlacementInAGroupIsLeftOut() {
        let group = ToolbarGroup {
            Button("Bold").placement(at: .start)
            Button("Italic")
        }
        .placement(at: .end, order: 2)

        XCTAssertEqual(group.node.properties.keys.map(\.name).sorted(), ["ToolbarGroup.order", "ToolbarGroup.position"])
        XCTAssertEqual(group.node.children.map { $0.properties.keys.map(\.name).sorted() }, [["TextElement.text"], ["TextElement.text"]])
        XCTAssertTrue(hasComplained("A toolbar item in a ToolbarGroup stands where its group does"))
    }

    /// A placed toggle in a group stands where its group does, as a placed button: the same item as the toggle
    /// written there, its own placement left out, and said once.
    func testAPlacedTogglesPlacementInAGroupIsLeftOut() {
        let placed = ToolbarGroup {
            Toggle("Ruler", isOn: true).placement(at: .start).hidesWithSidebar(true).icon("ruler.png")
            Toggle("Grid", isOn: false)
        }
        let plain = ToolbarGroup {
            Toggle("Ruler", isOn: true).icon("ruler.png")
            Toggle("Grid", isOn: false)
        }

        XCTAssertEqual(placed.node.children.map(\.type), ["ToolbarToggle", "ToolbarToggle"])
        XCTAssertEqual(placed.node.children.map(\.properties), plain.node.children.map(\.properties))
        XCTAssertEqual(placed.node.properties.keys.map(\.name), [], "the group says no place of the toggle's")
        XCTAssertTrue(hasComplained("A toolbar item in a ToolbarGroup stands where its group does"))
    }

    /// A group its author declared says where it stands - its pane, its position, its order, whether it hides with
    /// the sidebar - on itself and nothing on its items, at a page's foot as at its top; only a lone item's own group
    /// says it stands alone.
    func testADeclaredGroupSaysItsWholePlacementOnItself() {
        for edge in [ToolbarEdge.top, .bottom] {
            let page = Text("one").toolbar(edge) {
                ToolbarGroup {
                    Button("Bold")
                    Button("Italic")
                }
                .placement(.sidebar, at: .start, order: 2)
                .hidesWithSidebar(true)
                ToolbarGroup { Button("Underline") }
                Button("Share")
            }
            let groups = page.node.children
            let said: MemberValue? = edge == .top ? nil : .enumeration(1)

            XCTAssertEqual(groups.map(\.type), ["ToolbarGroup", "ToolbarGroup", "ToolbarGroup"], "\(edge)")
            XCTAssertEqual(groups.map { $0.children.count }, [2, 1, 1], "\(edge)")
            XCTAssertEqual(groups.map { $0.properties["barEdge"] }, [said, said, said], "\(edge)")
            XCTAssertEqual(groups.map { $0.properties["standsAlone"] }, [nil, nil, .bool(true)], "\(edge)")
            XCTAssertEqual(groups[0].properties["pane"], .enumeration(0), "SidebarViewPane.sidebar, \(edge)")
            XCTAssertEqual(groups[0].properties["position"], .enumeration(1), "ToolbarPosition.start, \(edge)")
            XCTAssertEqual(groups[0].properties["ToolbarGroup.order"], .number(2), "\(edge)")
            XCTAssertEqual(groups[0].properties["hidesWithSidebar"], .bool(true), "\(edge)")
            XCTAssertEqual(groups[1].properties.keys.map(\.name).sorted(), edge == .top ? [] : ["ToolbarGroup.barEdge"],
                           "a declared group of one says nothing more, \(edge)")
            for item in groups.flatMap(\.children) {
                XCTAssertEqual(item.properties.keys.map(\.name).sorted(), ["TextElement.text"], "\(edge)")
            }
        }
    }

    /// A sidebar view's groups hang on the sidebar view after its columns, each
    /// saying the part of its bar it names.
    func testASidebarViewsGroupsFollowItsColumns() {
        let split = SidebarView { Text("Folders") } detail: { Text("Notes") }
            .showsSidebar(State(wrappedValue: true).projectedValue)
            .toolbar {
                Button("Add").placement(.sidebar)
                Button("Share")
            }
        let groups = split.node.children.suffix(2)

        XCTAssertEqual(split.node.children.count, 4)
        XCTAssertEqual(groups.map(\.type), ["ToolbarGroup", "ToolbarGroup"])
        XCTAssertEqual(groups.map { $0.properties["pane"] }, [.enumeration(0), nil], "the detail's unsaid")
    }

    /// A group keeps its element as the view it hangs on gains and loses
    /// children, and its items keep theirs; a group declared and then not is
    /// taken away, and one declared anew is a new element.
    func testAGroupKeepsItsElementAsTheViewItHangsOnChanges() throws {
        let view = { (more: Bool, grouped: Bool) -> Node in
            var stack = VStack {
                Text("one")
                if more { Text("two") }
            }
            if grouped { stack = stack.toolbar { Button("Save").id("save") } }
            return stack.node
        }
        let differ = Differ()
        let group = { (patch: HostPatch) in patch.children.first { $0.type == "ToolbarGroup" } }

        let first = differ.reconcile(nil, with: view(false, true))
        let before = try XCTUnwrap(group(first.patch)?.id)

        let grown = differ.reconcile(first.node, with: view(true, true))
        XCTAssertEqual(grown.node.children.last?.id, before, "the same group after a child came before it")
        XCTAssertEqual(grown.node.children.last?.children.first?.id, .named("save"))

        let gone = differ.reconcile(grown.node, with: view(true, false))
        XCTAssertFalse(gone.node.children.contains { $0.type == "ToolbarGroup" })

        let back = differ.reconcile(gone.node, with: view(true, true))
        XCTAssertNotEqual(back.node.children.last?.id, before, "a group declared anew is another element")
    }

    /// A page with neither says nothing about them, so a host that has none is
    /// not told to empty one.
    func testAPageWithNoToolbarSendsNoSlot() {
        struct Plain: View {
            var body: some View { Text("one") }
        }

        XCTAssertEqual(Node.page(Plain()).built.children.map { $0.type }, ["Text"])
    }
}
