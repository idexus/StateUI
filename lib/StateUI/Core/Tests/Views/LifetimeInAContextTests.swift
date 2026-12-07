// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A view written in a menu or on a bar is a node of the tree there, so what the core runs for any node runs for it:
/// its creation, its leaving, a watched value's change.
@MainActor
final class LifetimeInAContextTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    func testAnEntrysCreationAndLeavingAreHeard() throws {
        var heard: [String] = []
        let shown = State(wrappedValue: true)
        let renders = Renders()
        renders.render(Text("Row").contextMenu {
            Button("Save") {}.onCreated { heard.append("created") }.onDestroying { heard.append("leaving") }
                .isVisible(shown.projectedValue).id("save")
            Button("Open") {}.id("open")
        }.node)
        XCTAssertEqual(heard, ["created"])

        Renderer.shared.clearInvalidation()
        shown.wrappedValue = false
        renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(heard, ["created", "leaving"])
    }

    /// A bar's action is in the states the pointer puts it in, so a listener of them is heard there.
    func testABarsActionHearsTheStatesItIsIn() throws {
        var heard: [ControlState<Button>] = []
        let made = Button.entry(
            of: Button("Share") {}.onControlStateChanged([.hovered]) { heard.append($0) }.node,
            on: Node(contract: ToolbarButtonContract.self))
        XCTAssertFalse(made.refused)
        var item = made.made
        item.identity = Text("x").id("c").node.identity
        let renders = Renders()
        let action = try XCTUnwrap(renders.render(stack([item], id: "root")).child("c"))
        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(action.events?[HoverElementContract.pointerEntered.token] ?? -1, with: []))
        renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(heard, [.hovered])
    }

    /// A panel's tool standing again in its group's `…` is the same tool: its creation, leaving and watches are the
    /// tool's where it stands, never heard twice.
    func testAToolsEntryInItsGroupsMenuHearsNoLifetimeOfItsOwn() throws {
        let tool = Button("Cut") {}.onCreated {}.onDestroying {}.onChanged(1) {}.onControlStateChanged { _ in }
        let entry = try XCTUnwrap(MenuItem(mirroring: tool.node)).node
        XCTAssertTrue(entry.created.isEmpty && entry.destroying.isEmpty && entry.watches.isEmpty)
        XCTAssertTrue(entry.controlStateListeners.isEmpty)
    }

    func testAnItemsWatchedValueIsHeardChanging() throws {
        var heard: [Int] = []
        let renders = Renders()
        func page(_ count: Int) -> Node {
            Text("Page").toolbar {
                Text("Saved \(count)").onChanged(count) { old, new in heard.append(new) }.id("count")
            }.node
        }
        renders.render(page(1))
        renders.render(page(2))
        XCTAssertEqual(heard, [2])
    }
}
