// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A view written in a menu or on a bar and shown as a state says, `.isVisible($x)`, is carried there: its holder reads
/// the state as it is described, so the hosts are handed the holder as if written without the view while the state
/// says hidden, and with it while shown - after every turn, and no body rebuilt.
@MainActor
final class ShownByAStateInAContextTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A holder of a context: where its entries stand, the kind of node holding them, and the entries it hands the
    /// hosts, by kind and who each is.
    private struct Holder {
        let name: String
        let type: NodeType
        let tree: (Binding<Bool>) -> Node
    }

    private var holders: [Holder] {
        [
            Holder(name: "a context menu", type: ContextMenuContract.nodeType) { shown in
                Text("Row").contextMenu {
                    Button("Save") {}.isVisible(shown).id("save")
                    Button("Open") {}.id("open")
                }.node
            },
            Holder(name: "a button's menu", type: ButtonMenuContract.nodeType) { shown in
                Button("Share") {}.menu {
                    Button("Mail") {}.isVisible(shown).id("save")
                    Button("Copy") {}.id("open")
                }.node
            },
            Holder(name: "a submenu", type: MenuContract.nodeType) { shown in
                Text("Row").contextMenu {
                    Menu("More") {
                        Button("Save") {}.isVisible(shown).id("save")
                        Button("Open") {}.id("open")
                    }
                }.node
            },
            Holder(name: "a separator", type: ContextMenuContract.nodeType) { shown in
                Text("Row").contextMenu {
                    Button("Open") {}.id("open")
                    Separator().isVisible(shown).id("save")
                    Button("Close") {}.id("close")
                }.node
            },
            Holder(name: "a toggle in a menu", type: ContextMenuContract.nodeType) { shown in
                Text("Row").contextMenu {
                    Toggle("Ruler", isOn: State(wrappedValue: false).projectedValue).isVisible(shown).id("save")
                    Button("Open") {}.id("open")
                }.node
            },
            Holder(name: "a submenu in a menu", type: ContextMenuContract.nodeType) { shown in
                Text("Row").contextMenu {
                    Menu("Move") { Button("Up") {} }.isVisible(shown).id("save")
                    Button("Open") {}.id("open")
                }.node
            },
            Holder(name: "a bar's group", type: ToolbarGroupContract.nodeType) { shown in
                Text("Page").toolbar {
                    ToolbarGroup {
                        Button("Save") {}.isVisible(shown).id("save")
                        Button("Open") {}.id("open")
                    }
                }.node
            },
            Holder(name: "a bar's words in a group", type: ToolbarGroupContract.nodeType) { shown in
                Text("Page").toolbar {
                    ToolbarGroup {
                        Text("Saved").isVisible(shown).id("save")
                        Button("Open") {}.id("open")
                    }
                }.node
            },
        ]
    }

    /// The entries `holder` hands the hosts in `patch`, by kind and who each is.
    private func entries(of holder: Holder, in patch: HostPatch) throws -> [String] {
        try XCTUnwrap(patch.subtree.first { $0.type == holder.type }, holder.name).children.map { "\($0.type.name) \($0.id)" }
    }

    func testAHolderHandsTheHostsWhatTheStateShows() throws {
        for holder in holders {
            Renderer.shared.clearInvalidation()
            Renderer.shared.clearStates()
            let shown = State(wrappedValue: true)
            let plain = try entries(of: holder, in: Renders().render(holder.tree(State(wrappedValue: true).projectedValue)))
            XCTAssertTrue(plain.contains { $0.hasSuffix("\"save\"") }, "\(holder.name): \(plain)")
            let without = plain.filter { !$0.hasSuffix("\"save\"") }

            let renders = Renders()
            XCTAssertEqual(try entries(of: holder, in: renders.render(holder.tree(shown.projectedValue))), plain, holder.name)
            for (turn, expected) in [(false, without), (true, plain), (false, without)] {
                Renderer.shared.clearInvalidation()
                shown.wrappedValue = turn
                let again = renders.revisit(changed: Renderer.shared.pendingChanges)
                XCTAssertEqual(try entries(of: holder, in: again), expected, "\(holder.name), shown \(turn)")
            }
        }
    }

    /// An item standing alone on a bar stands in a group of its own: the group goes and comes back with it.
    func testAnItemStandingAloneTakesItsGroupWithIt() throws {
        let shown = State(wrappedValue: true)
        let renders = Renders()
        func groups(_ patch: HostPatch) -> [String] {
            let page = patch.subtree.first { $0.type == TextContract.nodeType }
            return page.map { $0.children.filter { $0.type == ToolbarGroupContract.nodeType }
                .map { $0.children.map { "\($0.id)" }.joined() } } ?? []
        }
        let first = renders.render(Text("Page").toolbar {
            Button("Save") {}.isVisible(shown.projectedValue).id("save")
            Button("Open") {}.id("open")
        }.node)
        XCTAssertEqual(groups(first).count, 2)
        Renderer.shared.clearInvalidation()
        shown.wrappedValue = false
        XCTAssertEqual(groups(renders.revisit(changed: Renderer.shared.pendingChanges)), ["\"open\""], "no group left empty")
        Renderer.shared.clearInvalidation()
        shown.wrappedValue = true
        XCTAssertEqual(groups(renders.revisit(changed: Renderer.shared.pendingChanges)).count, 2)
    }

    /// Entries with no id are matched by their place, as beside an `if`: the first hidden, the entry standing first
    /// runs the second's action; shown again, each runs its own.
    func testAnEntryWithNoIdRunsItsOwnActionBesideAHiddenOne() throws {
        let shown = State(wrappedValue: true)
        var ran: [String] = []
        let renders = Renders()
        let tree = Text("Row").contextMenu {
            Button("Save") { ran.append("save") }.isVisible(shown.projectedValue)
            Button("Open") { ran.append("open") }
        }.node
        let menu = { (patch: HostPatch) in patch.subtree.first { $0.type == ContextMenuContract.nodeType } }
        let first = try XCTUnwrap(menu(renders.render(tree)))
        // The event each element raises, as the hosts were last handed it.
        var raised = Dictionary(uniqueKeysWithValues: first.children.map { ($0.id, $0.events?[ClickElementContract.clicked.token]) })
        func choose(_ patch: HostPatch, at place: Int) throws {
            for child in patch.children { if let event = child.events?[ClickElementContract.clicked.token] { raised[child.id] = event } }
            let id = patch.children.map(\.id)[place]
            XCTAssertTrue(renders.fire(try XCTUnwrap(raised[id] ?? nil)), "\(id)")
        }

        Renderer.shared.clearInvalidation()
        shown.wrappedValue = false
        let hidden = try XCTUnwrap(menu(renders.revisit(changed: Renderer.shared.pendingChanges)))
        XCTAssertEqual(hidden.children.count, 1)
        try choose(hidden, at: 0)
        XCTAssertEqual(ran, ["open"])

        Renderer.shared.clearInvalidation()
        shown.wrappedValue = true
        let again = try XCTUnwrap(menu(renders.revisit(changed: Renderer.shared.pendingChanges)))
        XCTAssertEqual(again.children.count, 2)
        try choose(again, at: 0)
        try choose(again, at: 1)
        XCTAssertEqual(ran, ["open", "save", "open"])
    }

    /// The later of two ways to say whether an entry is shown wins, a value or a state, in either order.
    func testTheLaterWayOfBeingShownWins() throws {
        let shown = State(wrappedValue: true)
        func entries(_ entry: Button) throws -> [String] {
            try XCTUnwrap(Renders().render(Text("Row").contextMenu { entry.id("save"); Button("Open") {}.id("open") }.node)
                .subtree.first { $0.type == ContextMenuContract.nodeType }).children.map { "\($0.id)" }
        }
        XCTAssertEqual(try entries(Button("Save") {}.isVisible(shown.projectedValue).isVisible(false)), ["\"open\""])
        XCTAssertEqual(try entries(Button("Save") {}.isVisible(false).isVisible(shown.projectedValue)), ["\"save\"", "\"open\""])
    }

    /// A view among views keeps being shown from a state as the host follows it: only a view made in another context
    /// is read by its holder.
    func testAViewAmongViewsHandsTheHostTheState() throws {
        let shown = State(wrappedValue: true)
        let patch = Renders().render(VStack { Text("Ready").isVisible(shown.projectedValue).id("ready") }.node)
        let ready = try XCTUnwrap(patch.subtree.first { $0.id == .named("ready") })
        XCTAssertNotNil(ready.driven?.attachments[VisualElementContract.isVisible.token], "the host follows the state")
    }
}
