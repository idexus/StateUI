// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A menu on the view itself.
//
// `.contextMenu` is the first View-tier modifier that writes a CHILD rather
// than a property, and that is what these tests are mostly about: where the slot
// lands, that it survives a composed view being expanded, and that a patch about
// one entry carries that entry alone.

import XCTest
@_spi(Host) @testable import StateUI

/// A composed view with a menu written ON it - the case a slot is easiest to
/// lose, because a View has no node of its own to keep one in.
private struct Card: View {
    var body: some View {
        VStack {
            Text("card")
        }
    }
}

@MainActor
final class ContextMenuTests: XCTestCase {
    private func menu(_ view: some View) -> Node? {
        view.node.built.children.first { $0.type == "ContextMenu" }
    }

    func testAMenuTravelsAsASlotAfterTheViewsOwnChildren() throws {
        let node = VStack {
            Text("one")
            Text("two")
        }
        .contextMenu {
            MenuItem("Rename")
            MenuSeparator()
            Menu("Move") { MenuItem("Up") }
        }
        .node.built

        // The view's own children keep the positions the differ gave them, and
        // the slot is appended - the rule a group's header and footer follow.
        XCTAssertEqual(node.children.map { $0.type },
                       ["Text", "Text", "ContextMenu"])

        let flyout = try XCTUnwrap(node.children.last)

        XCTAssertEqual(flyout.children.map { $0.type },
                       ["MenuItem", "MenuSeparator", "Menu"])
        XCTAssertEqual(flyout.children.first?.properties["text"], .string("Rename"))
        XCTAssertEqual(flyout.children.last?.children.first?.properties["text"], .string("Up"))
    }

    /// A menu written on a COMPOSED view reaches what the view is made of.
    ///
    /// A View has no node of its own, so everything written on it lands
    /// on the built content - properties, handlers, watches, and now the slot. Before
    /// `Node.Composed.expand` carried children, this modifier compiled, rendered
    /// nothing and said nothing.
    func testAMenuOnAComposedViewReachesWhatItIsMadeOf() throws {
        let node = Card()
            .contextMenu { MenuItem("Rename") }
            .node.built

        XCTAssertEqual(node.type, "VStack")
        XCTAssertEqual(node.children.map { $0.type }, ["Text", "ContextMenu"])
    }

    /// A leaf takes one too: any view can carry a menu.
    func testALeafViewTakesAMenu() throws {
        let flyout = try XCTUnwrap(menu(Text("row").contextMenu { MenuItem("Copy") }))

        XCTAssertEqual(flyout.children.count, 1)
    }

    /// A patch about one entry carries that entry and nothing else - the rule
    /// every kept list follows, and the reason the host matches by identity.
    func testAChangedEntryCarriesThatEntryAlone() throws {
        let renders = Renders()

        func tree(_ caption: String) -> Node {
            VStack {
                Text("row")
            }
            .contextMenu {
                MenuItem("Rename")
                MenuItem(caption)
            }
            .node
        }

        renders.render(tree("Delete"))
        let patch = renders.render(tree("Remove"))

        let flyout = try XCTUnwrap(patch.children.first { $0.type == "ContextMenu" })

        XCTAssertFalse(flyout.arranged, "the arrangement did not change")
        XCTAssertEqual(flyout.children.count, 1, "the entry that did not change was sent too")
        XCTAssertEqual(flyout.children.first?.properties, ["text": .string("Remove")])
    }

    /// An entry that leaves is NAMED - position cannot say which one went.
    func testAnEntryThatLeavesIsNamed() throws {
        let renders = Renders()

        func tree(_ deletable: Bool) -> Node {
            Text("row")
                .contextMenu {
                    MenuItem("Rename")

                    if deletable {
                        MenuItem("Delete")
                    }
                }
                .node
        }

        renders.render(tree(true))
        let patch = renders.render(tree(false))

        let flyout = try XCTUnwrap(patch.children.first { $0.type == "ContextMenu" })

        XCTAssertTrue(flyout.arranged, "an entry left, so the whole list is said")
        XCTAssertEqual(flyout.children.count, 1, "the one entry left is all it lists")
        XCTAssertEqual(flyout.children.first?.isEmpty, true,
                       "the entry that stayed rides as a stub")
    }

    /// The slot is counted like any other child in the patch; what leaves it out
    /// of the arrangement is the host.
    func testTheSlotIsCountedAmongTheChildrenInThePatch() throws {
        let renders = Renders()

        let patch = renders.render(
            VStack {
                Text("one")
            }
            .contextMenu { MenuItem("Copy") }
            .node)

        XCTAssertTrue(patch.arranged)
        XCTAssertEqual(patch.children.count, 2)
    }
}
