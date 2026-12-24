// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A `Separator` written among a menu's entries is the menu's own line: it keeps who it is, and nothing else
/// written on it - what is about a stack's line - reaches the menu.
@MainActor
final class SeparatorInMenuTests: XCTestCase {
    /// In a menu, a submenu, a context menu and a button's menu the separator is a `MenuSeparator` between its
    /// neighbors; in a stack it is the stack's line.
    func testASeparatorIsTheLineOfWhatItStandsIn() throws {
        let menu = Menu("File") {
            Button("New")
            Separator()
            Menu("Recent") {
                Button("a.txt")
                Separator()
                Button("Clear")
            }
        }
        let submenu = Menu.entry(of: menu.node).made
        XCTAssertEqual(submenu.children.map(\.type), ["MenuItem", "MenuSeparator", "Menu"])
        XCTAssertEqual(submenu.children[2].children.map(\.type), ["MenuItem", "MenuSeparator", "MenuItem"])

        let row = Text("Row").contextMenu {
            Button("Cut")
            Separator()
            Button("Delete")
        }
        XCTAssertEqual(try XCTUnwrap(row.node.built.children.last).children.map(\.type),
                       ["MenuItem", "MenuSeparator", "MenuItem"])

        let button = Button("More").menu {
            Button("Copy")
            Separator()
            Button("Paste")
        }
        XCTAssertEqual(try XCTUnwrap(button.node.built.children.last).children.map(\.type),
                       ["MenuItem", "MenuSeparator", "MenuItem"])

        let stack = VStack {
            Text("Inbox")
            Separator()
            Text("Archive")
        }
        XCTAssertEqual(stack.node.built.children.map(\.type), ["Text", "Separator", "Text"])
    }

    /// A separator with an id is matched to itself as the entries before it come and go; one with none is matched
    /// by where it stands.
    func testASeparatorKeepsItsIdAsItsNeighborsComeAndGo() throws {
        let menu = { (more: Bool) -> Node in
            Menu.entry(of: Menu("Edit") {
                if more { Button("Undo") }
                Separator().id("line")
                Button("Cut")
            }.node).made
        }
        let differ = Differ()
        let line = { (node: RenderedNode) in node.children.first { $0.type == .menuSeparator }?.id }

        let first = differ.reconcile(nil, with: menu(false))
        let before = try XCTUnwrap(line(first.node))
        XCTAssertEqual(before, .named("line"))

        let grown = differ.reconcile(first.node, with: menu(true))
        XCTAssertEqual(line(grown.node), before, "the same line after an entry came before it")
        XCTAssertFalse(grown.patch.subtree.contains { $0.type == .menuSeparator && $0.fresh },
                       "kept, not made anew")
    }

    /// What is written on a separator beside its id - a margin, a handler, a watch, a handle - is a stack's line's:
    /// the menu's line has none of it, in either order of the modifiers, and it is said once.
    func testWhatAStacksLineIsGivenIsLeftOutAndSaid() throws {
        let handle = Control<Separator>()
        let written: [Separator] = [
            Separator().id("line").margin(12).onTapped {}.onChanged(1) {}.control(handle),
            Separator().margin(12).onTapped {}.onChanged(1) {}.control(handle).id("line"),
        ]
        for separator in written {
            XCTAssertFalse(separator.node.saysOnlyWhoItIs)
            let line = try XCTUnwrap(Menu.entry(of: Menu("File") { separator }.node).made.children.first)

            XCTAssertEqual(line.type, .menuSeparator)
            XCTAssertEqual(line.id, "line", "who it is, kept")
            XCTAssertTrue(line.saysOnlyWhoItIs, "nothing else of the stack's line")
            XCTAssertTrue(line.properties.isEmpty && line.events.isEmpty && line.watches.isEmpty)
            XCTAssertNil(line.control, "no handle is pinned on a menu's line")
        }
        XCTAssertTrue(hasComplained("A Separator in a menu is the menu's own line"))
    }

    /// A separator hidden for good is no line of the menu - in a menu, a context menu and a button's menu alike; one
    /// shown by a state is the menu's line holding the state, which the menu reads as it is described.
    func testASeparatorHiddenForGoodIsNoLineOfTheMenu() throws {
        let hidden = Menu.entry(of: Menu("Edit") {
            Button("Cut")
            Separator().isVisible(false)
            Button("Delete")
        }.node).made
        XCTAssertEqual(hidden.children.map(\.type), ["MenuItem", "MenuItem"])

        let row = Text("Row").contextMenu {
            Button("Cut")
            Separator().id("line").isVisible(false)
            Button("Delete")
        }
        XCTAssertEqual(try XCTUnwrap(row.node.built.children.last).children.map(\.type), ["MenuItem", "MenuItem"])

        let button = Button("More").menu {
            Button("Copy")
            Separator().isVisible(false)
        }
        XCTAssertEqual(try XCTUnwrap(button.node.built.children.last).children.map(\.type), ["MenuItem"])

        let shown = State(wrappedValue: false)
        let bound = Menu.entry(of: Menu("Edit") {
            Button("Cut")
            Separator().isVisible(shown.projectedValue)
            Button("Delete")
        }.node).made
        XCTAssertEqual(bound.children.map(\.type), ["MenuItem", "MenuSeparator", "MenuItem"], "a state's: the line")
        XCTAssertNotNil(bound.children[1].driven[VisualElementContract.isVisible.token], "holding the state")
    }

    /// A separator saying no more than who it is says nothing to leave out.
    func testASeparatorWithAnIdAloneSaysOnlyWhoItIs() {
        XCTAssertTrue(Separator().node.saysOnlyWhoItIs)
        XCTAssertTrue(Separator().id("line").node.saysOnlyWhoItIs)
        XCTAssertFalse(Separator().margin(12).node.saysOnlyWhoItIs)
    }

    /// Every field a node holds is weighed: who it is, or something said beside it. A field a node gains stands in
    /// neither list until its author says which it is.
    func testEveryFieldOfANodeIsWhoItIsOrSaidBesideIt() throws {
        let whoItIs: Set<String> = ["type", "contract", "identity", "key", "isDeclaration", "branch", "barStanding"]
        let saidBeside: Set<String> = [
            "properties", "children", "producer", "split", "events", "driven", "motion", "motionDeclarations",
            "watches", "created", "destroying", "hostEvents", "engines", "programs", "control", "itemIdentities",
            "shownReadings", "frameRequest", "environments", "describedReads", "controlStates", "controlStateListeners", "composed",
            "pageValues", "valueNumbers", "localDrop", "identityKeys", "parksScopedViews", "wrapsPageContent",
        ]
        let fields = Set(Mirror(reflecting: Separator().node).children.compactMap(\.label))
        XCTAssertEqual(fields.subtracting(whoItIs).subtracting(saidBeside), [], "a field nobody weighed")
        XCTAssertEqual(whoItIs.union(saidBeside).subtracting(fields), [], "a field a node no longer holds")

        let source = try SourceTree.text(in: "SeparatorInMenu.swift")
        for field in saidBeside.sorted() {
            XCTAssertTrue(source.contains(field + ".isEmpty") || source.contains(field + " == nil") || source.contains("!" + field),
                          "saysOnlyWhoItIs does not read \(field)")
        }
    }

    /// What crosses to the host for a menu's line: its type and nothing more - no property, no event - and, unlike
    /// the entries beside it, no key a menu's entries are replaced by when menus merge.
    func testAMenusLineCrossesBareAndTakesNoMenuKey() throws {
        let page = Text("Notes")
            .menuBar {
                Menu("File") {
                    Button("New").id("new")
                    Separator().id("line").margin(12).onTapped {}
                    Button("Close").id("close")
                }
                .id("file")
            }
        let patch = Renders().settled(Node.page(page))
        let entries = try XCTUnwrap(patch.subtree.first { $0.type == .menu }).children

        XCTAssertEqual(entries.map(\.type), [.menuItem, .menuSeparator, .menuItem])
        XCTAssertTrue(entries[1].properties.isEmpty, "\(entries[1].properties)")
        XCTAssertNil(entries[1].events)
        XCTAssertNotNil(entries[0].menuKey)
        XCTAssertNil(entries[1].menuKey, "a line replaces no command")
    }

    /// A style of `Separator` is about a stack's line: it reaches the one in the stack and not the one in the menu.
    func testAStyleOfASeparatorDoesNotReachAMenusLine() throws {
        let page = VStack {
            Separator()
        }
        .menuBar { Menu("File") { Separator() } }
        let styles = StyleSheet { Style<Separator>().margin(12) }
        let patch = Renders().settled(Node.page(page), styles: styles)

        let stacks = try XCTUnwrap(patch.subtree.first { $0.type == .separator })
        let menus = try XCTUnwrap(patch.subtree.first { $0.type == .menuSeparator })
        XCTAssertFalse(stacks.properties.isEmpty, "the stack's line wears the style")
        XCTAssertTrue(menus.properties.isEmpty, "the menu's line does not: \(menus.properties)")
    }
}
