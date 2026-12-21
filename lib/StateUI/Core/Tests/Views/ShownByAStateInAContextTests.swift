// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A view written in a menu or on a bar and shown as a state says, `.isVisible($x)`, is carried there: its holder reads
/// the state as it is described, so the hosts are handed the holder as if written without the view while the state
/// says hidden, and with it while shown - after every turn, and no body rebuilt.
@MainActor
final class ShownByAStateInAContextTests: XCTestCase {
    /// A BAR'S ITEM HIDDEN BY A STATE ON A STACK LEAVES THE STACK'S PAGES AND ITS INSET STANDING: the stack puts its
    /// pages in as it is described, before or after the item is left out, and the item alone goes - with an inset
    /// written on either side of the bar or none.
    func testABarsItemHiddenOnAStackLeavesItsPagesAndItsInset() throws {
        let path = State(wrappedValue: [1])
        let sharing = State(wrappedValue: false)
        func stack() -> NavigationStack {
            NavigationStack(path.projectedValue) { Text("Root") } destination: { Text("Page \($0)") }
        }
        func bar(_ stack: NavigationStack) -> NavigationStack {
            stack.toolbar { Button("Share") {}.isVisible(sharing.projectedValue) }
        }
        let trees: [(String, () -> Node)] = [
            ("no inset", { bar(stack()).node }),
            ("the inset first", { bar(stack().safeAreaInset(edge: .top) { Text("Banner") }).node }),
            ("the bar first", { bar(stack()).safeAreaInset(edge: .top) { Text("Banner") }.node }),
        ]
        for (what, tree) in trees {
            for shown in [false, true] {
                sharing.wrappedValue = shown
                let patch = Renders().render(tree())
                let types = patch.children.map(\.type)
                XCTAssertEqual(types.filter { $0 == PageContract.nodeType }.count, 2, "\(what), shown \(shown): \(types)")
                XCTAssertEqual(types.filter { $0 == ToolbarGroupContract.nodeType }.count, shown ? 1 : 0,
                               "\(what), shown \(shown): \(types)")
                XCTAssertEqual(types.filter { $0 == SafeAreaInsetContract.nodeType }.count, what == "no inset" ? 0 : 1,
                               "\(what), shown \(shown): \(types)")
            }
        }
    }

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
            Holder(name: "a menu on the menu bar", type: MenuContract.nodeType) { shown in
                Text("Page").menuBar {
                    Menu("File") {
                        Button("Save") {}.isVisible(shown).id("save")
                        Button("Open") {}.id("open")
                    }
                }.node
            },
            Holder(name: "a toggle on a bar", type: ToolbarGroupContract.nodeType) { shown in
                Text("Page").toolbar {
                    ToolbarGroup {
                        Toggle("Ruler", isOn: State(wrappedValue: false).projectedValue).isVisible(shown).id("save")
                        Button("Open") {}.id("open")
                    }
                }.node
            },
            Holder(name: "a menu on a bar", type: ToolbarGroupContract.nodeType) { shown in
                Text("Page").toolbar {
                    ToolbarGroup {
                        Menu("Sort") { Button("By name") {} }.isVisible(shown).id("save")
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

    /// A row holding the menu, as an application writes it: a view's body, and a list's rows.
    private struct Row: View {
        let shown: Binding<Bool>
        var body: some View {
            Text("Row").contextMenu {
                Button("Save") {}.isVisible(shown).id("save")
                Button("Open") {}.id("open")
            }
        }
    }

    /// The holder under a composed view and in a list's rows reads the state as one standing alone does.
    func testAHolderUnderAViewAndInARowReadsTheState() throws {
        let trees: [(String, (Binding<Bool>) -> Node)] = [
            ("a view's body", { shown in VStack { Row(shown: shown) }.node }),
            ("a list's rows", { shown in
                VStack {
                    ForEach(["a", "b"], id: \.self) { name in
                        Text(name).contextMenu {
                            Button("Save") {}.isVisible(shown).id("save")
                            Button("Open") {}.id("open")
                        }
                    }
                }.node
            }),
        ]
        for (name, tree) in trees {
            Renderer.shared.clearInvalidation()
            Renderer.shared.clearStates()
            let shown = State(wrappedValue: true)
            let renders = Renders()
            func menus(_ patch: HostPatch) -> [String] {
                patch.subtree.filter { $0.type == ContextMenuContract.nodeType }.map { $0.children.map { "\($0.id)" }.joined(separator: " ") }
            }
            let first = menus(renders.render(tree(shown.projectedValue)))
            XCTAssertFalse(first.isEmpty, name)
            XCTAssertTrue(first.allSatisfy { $0 == "\"save\" \"open\"" }, "\(name): \(first)")
            for (turn, expected) in [(false, "\"open\""), (true, "\"save\" \"open\"")] {
                Renderer.shared.clearInvalidation()
                shown.wrappedValue = turn
                let again = menus(renders.revisit(changed: Renderer.shared.pendingChanges))
                XCTAssertEqual(again.count, first.count, "\(name), shown \(turn): every menu described again")
                XCTAssertTrue(again.allSatisfy { $0 == expected }, "\(name), shown \(turn): \(again)")
            }
        }
    }

    /// An item standing alone on a bar stands in a group of its own, placed or not - behind More too: the group goes
    /// and comes back with it.
    func testAnItemStandingAloneTakesItsGroupWithIt() throws {
        func groups(_ patch: HostPatch) -> [String] {
            let page = patch.subtree.first { $0.type == TextContract.nodeType }
            return page.map { $0.children.filter { $0.type == ToolbarGroupContract.nodeType }
                .map { $0.children.map { "\($0.id)" }.joined() } } ?? []
        }
        /// Each group's id, by the id of the item it holds.
        func groupIDs(_ patch: HostPatch) -> [String: ElementID] {
            let page = patch.subtree.first { $0.type == TextContract.nodeType }
            let groups = page?.children.filter { $0.type == ToolbarGroupContract.nodeType } ?? []
            return Dictionary(uniqueKeysWithValues: groups.compactMap { group in
                group.children.first.map { ("\($0.id)", group.id) }
            })
        }
        let bars: [(String, (Binding<Bool>) -> Node)] = [
            ("alone", { shown in
                Text("Page").toolbar {
                    Button("Save") {}.isVisible(shown).id("save")
                    Button("Open") {}.id("open")
                }.node
            }),
            ("behind More", { shown in
                Text("Page").toolbar {
                    Button("Save") {}.isVisible(shown).id("save").placement(at: .overflow)
                    Button("Open") {}.id("open").placement(at: .overflow)
                }.node
            }),
        ]
        for (name, bar) in bars {
            Renderer.shared.clearInvalidation()
            Renderer.shared.clearStates()
            let shown = State(wrappedValue: true)
            let renders = Renders()
            let first = renders.render(bar(shown.projectedValue))
            XCTAssertEqual(groups(first).count, 2, name)
            let open = try XCTUnwrap(groupIDs(first)["\"open\""], name)
            Renderer.shared.clearInvalidation()
            shown.wrappedValue = false
            let hidden = renders.revisit(changed: Renderer.shared.pendingChanges)
            let page = try XCTUnwrap(hidden.subtree.first { $0.type == TextContract.nodeType }, name)
            XCTAssertEqual(page.children.filter { $0.type == ToolbarGroupContract.nodeType }.map(\.id), [open],
                           "\(name): no group left empty - Open's stays itself")
            Renderer.shared.clearInvalidation()
            shown.wrappedValue = true
            XCTAssertEqual(groups(renders.revisit(changed: Renderer.shared.pendingChanges)).count, 2, name)
        }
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

    /// A view among views keeps being shown from a state as the host follows it - the library's, an application's
    /// own, one standing in a slot: only a node made in another context is read by its holder.
    func testAViewAmongViewsHandsTheHostTheState() throws {
        let shown = State(wrappedValue: true)
        let presented = State(wrappedValue: true)
        let patch = Renders().render(VStack {
            Text("Ready").isVisible(shown.projectedValue).id("ready")
            Lamp().isVisible(shown.projectedValue).id("lamp")
        }.sheet(isPresented: presented.projectedValue) { Lamp().isVisible(shown.projectedValue).id("lampInASheet") }
            .node)
        for id in ["ready", "lamp", "lampInASheet"] {
            let view = try XCTUnwrap(patch.subtree.first { $0.id == .named(id) }, id)
            XCTAssertNotNil(view.driven?.attachments[VisualElementContract.isVisible.token], "\(id): the host follows the state")
        }
    }
}

/// An element of an application's own, declared the way an application declares one.
private enum LampContract: ElementContract {
    static let nodeType: NodeType = "Test.ShownLamp"
    static let tiers: [any Tier.Type] = [ViewContract.self]
    static let members: [any ContractMember] = []
}

/// The element's view: its node from its contract.
private struct Lamp: ElementView {
    var node = Node(contract: LampContract.self)
}
