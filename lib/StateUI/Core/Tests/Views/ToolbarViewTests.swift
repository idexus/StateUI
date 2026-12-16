// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A toolbar standing in content: a view holding a bar's groups, its items dressed as a bar's at a page's foot.
/// Design: docs/design/views/pages.md#a-toolbar-standing-in-content
@MainActor
final class ToolbarViewTests: XCTestCase {
    func testFragmentsKeepTheirGroupAndOneAction() throws {
        var count = 0
        @MenuBuilder func commands(_ included: Bool) -> MenuEntries {
            if included { Button("Keep") { count += 1 }.id("keep").keyboardShortcut("s") }
        }
        @ToolbarGroupBuilder func tools() -> ToolbarGroupContent { Button("Save") {}.id("save") }
        @ToolbarBuilder func bar() -> ToolbarContent { ToolbarGroup { tools() } }
        let renders = Renders()
        let shown = renders.render(Toolbar {
            bar()
            Menu("File") { commands(false); commands(true) }
        }.node)
        XCTAssertEqual(shown.children.count, 2)
        let items = shown.subtree.filter { $0.id == .named("keep") }
        XCTAssertEqual(items.count, 1)
        XCTAssertTrue(renders.fire(try XCTUnwrap(items.first?.events?[ClickElementContract.clicked.token])))
        XCTAssertEqual(count, 1)
    }

    /// A TOOLBAR IS A VIEW HOLDING A BAR'S GROUPS: a lone item in a group of its own, a group as written, room as a
    /// group's - each saying it stands on a bar off the top, as a page's foot holds them.
    func testAToolbarIsAViewHoldingABarsGroups() throws {
        let bar = Toolbar {
            Button("Bold") {}.id("bold")
            ToolbarGroup {
                Button("Left") {}
                Button("Right") {}
            }
            Spacer()
            Menu("More") { Button("Clear") {} }
        }
        XCTAssertEqual(bar.node.type, ToolbarContract.nodeType)
        XCTAssertEqual(bar.node.children.map(\.type), Array(repeating: ToolbarGroupContract.nodeType, count: 4))

        let shown = Renders().settled(VStack { bar }.node)
        let made = try XCTUnwrap(shown.subtree.first { $0.type == ToolbarContract.nodeType })
        let groups = made.subtree.filter { $0.type == ToolbarGroupContract.nodeType }
        XCTAssertEqual(groups.count, 4)
        XCTAssertEqual(groups.map { $0.properties[ToolbarGroupContract.barEdge.token] }, Array(repeating: ToolbarEdge.bottom.memberValue, count: 4))
        XCTAssertEqual(made.subtree.filter { $0.type == ToolbarButtonContract.nodeType }.count, 4, "three buttons and a menu's")
    }

    /// ITS ITEMS WEAR THE LOOK OF A BAR AT A PAGE'S FOOT, never the top's, and its own look is a bar's - written on
    /// it or in its style.
    func testItsItemsWearTheFootsLookAndItsOwnIsABars() throws {
        let sheet = StyleSheet {
            Style<Button>(.toolbarButton).textColor(.gray)
            Style<Button>(.toolbarButton(.bottom)).textColor(.red)
            Style<Toolbar>().barBackground(.color(.navy)).barGroupSpacing(12)
        }
        let shown = Renders().settled(VStack {
            Toolbar { Button("Bold") {} }.barButtonStyle(.plain)
        }.node, styles: sheet)
        let made = try XCTUnwrap(shown.subtree.first { $0.type == ToolbarContract.nodeType })
        let item = try XCTUnwrap(made.subtree.first { $0.type == ToolbarButtonContract.nodeType })

        XCTAssertEqual(item.properties["textColor"], Color.red.memberValue, "the foot's look")
        XCTAssertEqual(made.properties[BarElementContract.barBackground.token], Material.color(.navy).memberValue, "its style's")
        XCTAssertEqual(made.properties[BarElementContract.barGroupSpacing.token], MemberValue.number(12))
        XCTAssertEqual(made.properties[BarElementContract.barButtonStyle.token], BarButtonStyle.plain.memberValue, "written on it")
    }

    /// A SEARCH WRITTEN IN A TOOLBAR IS LEFT OUT, said once; the rest stands.
    func testASearchWrittenInAToolbarIsLeftOut() throws {
        let query = State(wrappedValue: "")
        let shown = Renders().settled(VStack {
            Toolbar {
                SearchField(query.projectedValue).id("search")
                Button("Add") {}.id("add")
            }
        }.node)
        XCTAssertNil(shown.subtree.first { $0.id == .named("search") })
        XCTAssertNotNil(shown.subtree.first { $0.id == .named("add") }, "the rest stands")
        XCTAssertTrue(hasComplained(SearchField.offAToolbar))
    }

    /// A TOOLBAR HOLDING NOTHING HOLDS NO GROUP: an item a condition takes away leaves the view, with no child.
    func testAToolbarHoldingNothingHoldsNoGroup() throws {
        let shows = false
        let bar = Toolbar { if shows { Button("Add") {} } }
        XCTAssertEqual(bar.node.children.count, 0)
        let shown = Renders().settled(VStack { bar }.node)
        XCTAssertEqual(try XCTUnwrap(shown.subtree.first { $0.type == ToolbarContract.nodeType }).subtree.count, 1, "itself alone")
    }

    /// IN A CONTROL'S CONTENT A TOOLBAR IS LEFT OUT, alone and by name: its items take the hand.
    func testInAControlsContentAToolbarIsLeftOut() throws {
        let before = SaidOnce.shared.everySaid.count
        let shown = Renders().settled(VStack {
            Button("Row") {} content: {
                Text("Row")
                Toolbar { Button("Bold") {} }
            }
        }.node)
        XCTAssertNil(shown.subtree.first { $0.type == ToolbarContract.nodeType })
        XCTAssertEqual(shown.subtree.filter { $0.type == .text }.count, 1, "the rest of the content stands")
        XCTAssertFalse(SaidOnce.shared.everySaid.dropFirst(before).filter { $0.contains("Toolbar") }.isEmpty)
    }
}
