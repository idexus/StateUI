// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

@MainActor
final class SplitWorkspaceTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    private func workspace(_ binding: Binding<F.Layout>) -> Node {
        ZStack {
            SplitWorkspace(binding) { tab in
                SplitTab(tab.item.name) { Text(tab.item.name) }
            }
            .panelShape(.roundedRectangle(12))
        }.node
    }

    private func surface(in patch: HostPatch) throws -> HostPatch {
        try XCTUnwrap(patch.children.first { $0.type == SplitWorkspaceContract.nodeType })
    }

    private func arrangement(of surface: HostPatch) throws -> SplitWorkspaceArrangement {
        let value = try XCTUnwrap(surface.properties[.arrangement])
        return try XCTUnwrap(SplitWorkspaceArrangement(memberValue: value))
    }

    func testEveryGroupHasAFrameAHeaderAndItsSelectedContentAndEveryBoundaryADivider() throws {
        let state = State(F.studio())
        let renders = Renders()
        let surface = try surface(in: renders.render(workspace(state.projectedValue)))
        let arrangement = try arrangement(of: surface)
        XCTAssertEqual(arrangement.inset, 5)
        guard case .branch(let root) = arrangement.root else { return XCTFail("Expected the region columns") }
        XCTAssertEqual(root.children.count, 2)
        var groups: [SplitWorkspaceGroup] = [], dividers: [ElementID] = []
        func walk(_ node: SplitWorkspaceNode) {
            switch node {
            case .group(let group): groups.append(group)
            case .branch(let branch):
                dividers += branch.dividers.compactMap { $0 }
                branch.children.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        XCTAssertEqual(groups.map(\.node), state.wrappedValue.allGroups)
        XCTAssertEqual(dividers.count, 2)
        var placed: [ElementID] = dividers + [arrangement.preview] + [arrangement.picker].compactMap { $0 }
        XCTAssertNotNil(arrangement.picker, "a workspace always has its picker for a narrow room")
        XCTAssertEqual(arrangement.active, state.wrappedValue.active)
        for group in groups {
            let parts: [ElementID?] = [group.frame, group.header, group.tools, group.menu, group.content, group.tabPicker,
                                       group.menuWithTabs, group.ground, group.edge]
            placed += parts.compactMap { $0 } + group.tabs
            // The header's ground stands over the content and under the header, its edge over the ground.
            let order = surface.children.map(\.id)
            if let ground = group.ground.flatMap(order.firstIndex(of:)), let header = group.header.flatMap(order.firstIndex(of:)),
               let edge = group.edge.flatMap(order.firstIndex(of:)) {
                XCTAssertLessThan(ground, header, "the ground under its header")
                XCTAssertGreaterThan(edge, ground, "the edge over the ground")
                XCTAssertLessThan(edge, header, "the edge under the header")
                if let content = group.content.flatMap(order.firstIndex(of:)) {
                    XCTAssertGreaterThan(ground, content, "the ground over its content")
                }
            } else {
                XCTFail("every group has its header's ground and edge")
            }
        }
        XCTAssertEqual(groups.map(\.tabs.count), state.wrappedValue.allGroups.map { state.wrappedValue.tabs(in: $0).count })
        XCTAssertEqual(groups.map(\.selected), groups.map { _ in 0 }, "each group starts on its first tab")
        XCTAssertEqual(Set(placed).count, placed.count)
        XCTAssertEqual(Set(surface.children.map(\.id)), Set(placed), "the surface's children are exactly its places")
        XCTAssertEqual(surface.children.filter { $0.type == SplitDividerContract.nodeType }.map(\.id).sorted { "\($0)" < "\($1)" },
                       dividers.sorted { "\($0)" < "\($1)" })
    }

    /// The workspace's own modifiers and every view's come in either order, as a control's do.
    func testItsOwnModifiersAndEveryViewsComeInEitherOrder() throws {
        let state = State(F.studio())
        let tab: @MainActor (SplitTabContext<F.Item>) -> SplitTab<Text> = { context in
            SplitTab("\(context.item)") { Text("\(context.item)") }
        }
        let after = SplitWorkspace(state.projectedValue, tab: tab).dividerThickness(4).panelToolbar { _ in Text("Tools") }
            .height(300)
        let before = SplitWorkspace(state.projectedValue, tab: tab).height(300).dividerThickness(4)
            .panelToolbar { _ in Text("Tools") }.divider { _ in Rectangle() }
        for view in [AnyView(after), AnyView(before)] {
            let surface = try surface(in: Renders().render(VStack { view }.node))
            XCTAssertEqual(surface.properties[DividedElementContract.dividerThickness.token], .number(4))
            XCTAssertEqual(surface.properties[VisualElementContract.height.token], .number(300))
        }
    }

    func testDescribingTheWorkspaceAgainWithTheSameLayoutNeitherClearsNorResendsItsArrangement() throws {
        let state = State(F.studio())
        let renders = Renders()
        _ = try surface(in: renders.render(workspace(state.projectedValue)))
        let again = renders.render(workspace(state.projectedValue))
        for patch in again.subtree where patch.type == SplitWorkspaceContract.nodeType {
            XCTAssertFalse(patch.clearedProperties.contains(.arrangement), "the arrangement stands")
            XCTAssertNil(patch.properties[.arrangement], "an unchanged arrangement is not sent again")
        }
        try state.wrappedValue.select(state.wrappedValue.tabs(in: state.wrappedValue.allGroups[0])[1].id)
        let changed = renders.render(workspace(state.projectedValue))
        let holder = try XCTUnwrap(changed.subtree.first { $0.type == SplitWorkspaceContract.nodeType })
        XCTAssertNotNil(holder.properties[.arrangement])
        XCTAssertFalse(holder.clearedProperties.contains(.arrangement))
    }

    func testAnAnchoredWorkspaceKeepsItsArrangementAsItsBranchIsDescribedAgain() throws {
        let state = State(F.studio())
        func page(open: Bool, label: String) -> Node {
            VStack {
                ViewScope {
                    if open {
                        SplitWorkspace(state.projectedValue) { tab in SplitTab(label) { Text(label) } }
                    } else {
                        Text("Closed")
                    }
                }
                .onChanged(open) {}
            }.node
        }
        let renders = Renders()
        let first = renders.render(page(open: true, label: "First"))
        let anchor = try XCTUnwrap(first.subtree.first { $0.type == .anchor })
        let holder = try XCTUnwrap(anchor.children.first)
        XCTAssertEqual(holder.type, SplitWorkspaceContract.nodeType)
        XCTAssertNotNil(holder.properties[.arrangement])
        let relabeled = renders.render(page(open: true, label: "Second"))
        XCTAssertTrue(relabeled.subtree.contains { $0.properties[.text] == .string("Second") })
        XCTAssertFalse(relabeled.subtree.contains { $0.clearedProperties.contains(.arrangement) })
        XCTAssertFalse(relabeled.subtree.contains(where: \.replace))
        _ = renders.render(page(open: false, label: "Closed"))
        let reopened = renders.render(page(open: true, label: "Third"))
        let again = try XCTUnwrap(reopened.subtree.first { $0.type == SplitWorkspaceContract.nodeType })
        XCTAssertNotNil(again.properties[.arrangement], "a workspace made again names its places")
    }

    func testAResizeFromTheHostWritesTheLayoutOnceAndAStaleOneNotAtAll() throws {
        let state = State(F.studio())
        var writes: [F.Layout] = []
        state.storage.keep = { writes.append($0) }
        let renders = Renders()
        let holder = try surface(in: renders.render(workspace(state.projectedValue)))
        let handler = try XCTUnwrap(holder.events?[SplitWorkspaceContract.branchResized.token])
        guard case .branch(let root) = try arrangement(of: holder).root else { return XCTFail("Expected a branch") }
        let children = root.children.map(\.node)
        let change = SplitBranchAdjustment(branch: root.node, children: children, sizes: [
            SplitNodeAdjustment(node: children[0], declared: .fill, value: .proportional(1.5)),
        ], slackWeight: 0)
        XCTAssertTrue(renders.fire(handler, with: [change.memberValue]))
        XCTAssertEqual(writes.count, 1)
        XCTAssertEqual(state.wrappedValue.sizes[children[0]]?.adjusted, .proportional(1.5))

        let stale = SplitBranchAdjustment(branch: root.node, children: children.reversed(), sizes: [], slackWeight: 0)
        XCTAssertTrue(renders.fire(handler, with: [stale.memberValue]))
        XCTAssertTrue(renders.fire(handler, with: [change.memberValue]))
        XCTAssertEqual(writes.count, 1, "a stale or unchanged adjustment writes nothing")

        let again = try arrangement(of: surface(in: renders.render(workspace(state.projectedValue))))
        guard case .branch(let adjusted) = again.root else { return XCTFail("Expected a branch") }
        XCTAssertEqual(adjusted.children[0].adjusted, .proportional(1.5))
    }

    func testSelectingAnotherTabKeepsTheContentAlreadyShownOnTheSurface() throws {
        let state = State(F.studio())
        let renders = Renders()
        let first = try surface(in: renders.render(workspace(state.projectedValue)))
        let docs = state.wrappedValue.groups(in: state.wrappedValue.regions[0])[0]
        let tabs = state.wrappedValue.tabs(in: docs).map(\.id)
        guard case .branch(let root) = try arrangement(of: first).root,
              case .group(let group) = root.children[0].content, let shown = group.content else { return XCTFail("Expected the docs group") }
        try state.wrappedValue.select(tabs[1])
        let second = try surface(in: renders.render(workspace(state.projectedValue)))
        guard case .branch(let next) = try arrangement(of: second).root,
              case .group(let selected) = next.children[0].content else { return XCTFail("Expected the docs group") }
        XCTAssertNotEqual(selected.content, shown)
        XCTAssertFalse(second.children.contains { $0.id == shown && $0.replace }, "the first tab's content stays mounted")
        if case .arranged(let patches) = second.children { XCTAssertTrue(patches.map(\.id).contains(shown)) }
    }

    private func walk(_ node: SplitWorkspaceNode, _ visit: (SplitWorkspaceGroup) -> Void) {
        switch node {
        case .group(let group): visit(group)
        case .branch(let branch): branch.children.forEach { walk($0.content, visit) }
        }
    }

    func testATappedTabIsSelectedWithOneUserWrite() throws {
        let state = State(F.studio())
        var writes: [F.Layout] = []
        state.storage.keep = { writes.append($0) }
        let renders = Renders()
        let holder = try surface(in: renders.render(workspace(state.projectedValue)))
        var docs: SplitWorkspaceGroup?
        walk(try arrangement(of: holder).root) { if docs == nil { docs = $0 } }
        let second = try XCTUnwrap(docs?.tabs.last)
        let tab = try XCTUnwrap(holder.subtree.first { $0.id == second })
        let tapped = try XCTUnwrap(tab.events?[ViewContract.tapped.token])
        XCTAssertTrue(renders.fire(tapped))
        XCTAssertEqual(writes.count, 1)
        let group = state.wrappedValue.allGroups[0]
        XCTAssertEqual(state.wrappedValue.selected(in: group), state.wrappedValue.tabs(in: group).last?.id)
        XCTAssertTrue(renders.fire(tapped))
        XCTAssertEqual(writes.count, 1, "the tab already selected writes nothing")
    }

    func testEachPanelsToolsActForTheirOwnGroupUnderTheSameID() throws {
        let state = State(F.studio())
        var saved: [SplitNodeID] = []
        let renders = Renders()
        let patch = renders.render(ZStack {
            SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }
                .panelToolbar { group in Button("Save") { saved.append(group.id) }.id("save") }
        }.node)
        let holder = try surface(in: patch)
        var tools: [ElementID] = []
        walk(try arrangement(of: holder).root) { if let place = $0.tools { tools.append(place) } }
        let buttons = try tools.map { id in
            try XCTUnwrap(holder.subtree.first { $0.id == id }?.children.first { $0.type == ButtonContract.nodeType })
        }
        XCTAssertEqual(Set(buttons.map(\.id)).count, 3, "one element a group, though each says \"save\"")
        XCTAssertFalse(buttons.contains { $0.id == .named("save") })
        for button in buttons { XCTAssertTrue(renders.fire(try XCTUnwrap(button.events?[ClickElementContract.clicked.token]))) }
        XCTAssertEqual(saved, state.wrappedValue.allGroups)
        XCTAssertFalse(patch.subtree.contains { $0.type == ToolbarGroupContract.nodeType }, "a panel's tools join no bar")
        var menus: [ElementID] = []
        walk(try arrangement(of: holder).root) { if let menu = $0.menu { menus.append(menu) } }
        let mirrored = try XCTUnwrap(holder.subtree.first { $0.id == menus.last }?.subtree.first {
            $0.type == MenuItemContract.nodeType && $0.properties[.text] == .string("Save")
        })
        XCTAssertTrue(renders.fire(try XCTUnwrap(mirrored.events?[ClickElementContract.clicked.token])))
        XCTAssertEqual(saved.last, state.wrappedValue.allGroups.last, "the menu's Save acts for its own group")
    }

    /// A layout made anew in place of another gives a tab whose number another item had there fresh content: no
    /// view of the item gone hands its own state to the item come; the same item keeps its own.
    func testATabNumberTakenByAnotherItemGetsFreshContent() throws {
        let state = State(F.documents(.group([.document(1)])))
        let renders = Renders()
        let page = {
            ZStack {
                SplitWorkspace(state.projectedValue) { tab in SplitTab("\(tab.item)") { Tally() } }
            }.node
        }
        var patch = renders.render(page())
        let press = { (patch: HostPatch) throws -> Bool in
            let button = try XCTUnwrap(patch.subtree.first { $0.type == ButtonContract.nodeType && $0.properties[.text] == .string("Count") })
            return renders.fire(try XCTUnwrap(button.events?[ClickElementContract.clicked.token]))
        }
        XCTAssertTrue(try press(patch))
        patch = renders.render(page(), changed: Renderer.shared.pendingChanges)
        let count = { renders.words().first { $0.hasPrefix("Counted") } }
        XCTAssertEqual(count(), "Counted 1", "the tab's own state")

        state.wrappedValue = F.documents(.group([.document(1)]))
        renders.render(page())
        XCTAssertEqual(count(), "Counted 1", "the same item in a layout made again keeps its own")
        state.wrappedValue = F.documents(.group([.document(2)]))
        renders.render(page())
        XCTAssertEqual(count(), "Counted 0", "another item under the same number starts fresh")
    }

    /// A panel's tool the application disables stands disabled in the panel's menu too, given at once or by a state:
    /// the menu offers no act the tool refuses.
    func testADisabledToolIsDisabledInThePanelsMenuToo() throws {
        let state = State(F.studio())
        let enabled = State(wrappedValue: false)
        let renders = Renders()
        let patch = renders.render(ZStack {
            SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }
                .panelToolbar { _ in
                    Button("Save").id("save").isEnabled(false)
                    Button("Share").id("share").isEnabled(enabled.projectedValue)
                }
        }.node)
        let holder = try surface(in: patch)
        var menus: [ElementID] = []
        walk(try arrangement(of: holder).root) { if let menu = $0.menu { menus.append(menu) } }
        let menu = try XCTUnwrap(holder.subtree.first { $0.id == menus.last })
        let item = { (words: String) in
            menu.subtree.first { $0.type == MenuItemContract.nodeType && $0.properties[.text] == .string(words) }
        }
        XCTAssertEqual(try XCTUnwrap(item("Save")).properties[.isEnabled], .bool(false), "a tool disabled at once")
        let share = try XCTUnwrap(item("Share"))
        XCTAssertEqual(share.properties[.isEnabled], .bool(false), "and one enabled by a state, read as it is described")
        XCTAssertNil(share.driven?.attachments[.isEnabled], "no state handed on")

        Renderer.shared.clearInvalidation()
        enabled.wrappedValue = true
        let again = renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(again.subtree.first { $0.id == share.id }?.properties[.isEnabled], .bool(true),
                       "a write after it is built enables it there")
    }

    /// The panel's `…` is its tools' overflow: a tool holding a menu is a submenu under its words - its own action
    /// first where its click is its own, a line, its menu's entries; a `Menu` its entries alone; one whose menu holds
    /// nothing its command alone. What names a tool and its entries - an id, a shortcut - stays theirs where they
    /// stand.
    func testThePanelsMenuIsItsToolsOverflow() throws {
        let state = State(F.studio())
        var saved = 0
        let renders = Renders()
        let patch = renders.render(ZStack {
            SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }
                .panelToolbar { _ in
                    Button("Save") { saved += 1 }.id("save")
                        .menu { Button("Save as") {}.id("saveAs").keyboardShortcut("s") }
                    Menu("Sort") { Button("By name") {} }
                    Button("Pin") {}.menu {}
                }
        }.node)
        let holder = try surface(in: patch)
        var menus: [ElementID] = []
        walk(try arrangement(of: holder).root) { if let menu = $0.menu { menus.append(menu) } }
        let menu = try XCTUnwrap(holder.subtree.first { $0.id == menus.last })
        let entries = try XCTUnwrap(menu.children.first { $0.type == ButtonMenuContract.nodeType }).children
        func said(_ entry: HostPatch) -> String {
            switch entry.type {
            case MenuSeparatorContract.nodeType: "-"
            case MenuContract.nodeType:
                "\(entry.properties[.text]?.string ?? "")[\(entry.children.map(said).joined(separator: ";"))]"
            default: entry.properties[.text]?.string ?? "?"
            }
        }
        XCTAssertEqual(Array(entries.map(said).prefix(3)), ["Save[Save;-;Save as]", "Sort[By name]", "Pin"])

        let save = entries[0]
        XCTAssertNotEqual(save.id, .named("save"), "the tool's id stays the tool's")
        let saveAs = try XCTUnwrap(save.children.last)
        XCTAssertNotEqual(saveAs.id, .named("saveAs"), "and its entry's")
        XCTAssertNil(saveAs.properties[ShortcutElementContract.keyboardShortcut.token], "and the entry's shortcut")
        XCTAssertTrue(renders.fire(save.children[0].events?[ClickElementContract.clicked.token] ?? -1))
        XCTAssertEqual(saved, 1, "its own action, first in its submenu")
    }

    /// A group's tabs stand three ways, and each names them once: the button of its tabs shows the selected one and
    /// chooses any; the `…` twin standing where the button does not fit lists them; the `…` that stands beside the
    /// tabs or their button lists none. An empty group has neither the button nor the twin.
    func testTheTabsButtonAndTheMenuListingTabsNameEveryTabAndThePlainMenuNone() throws {
        var layout = F.studio()
        let side = layout.groups(in: layout.regions[2])[0]
        try layout.close(.tab(try XCTUnwrap(layout.selected(in: side))))
        let state = State(layout)
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let renders = Renders()
        let holder = try surface(in: renders.render(ZStack {
            SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }
        }.node))
        var groups: [SplitWorkspaceGroup] = []
        walk(try arrangement(of: holder).root) { groups.append($0) }
        let full = try XCTUnwrap(groups.first { $0.tabIDs.count > 1 })
        let titles = full.tabIDs.compactMap { id in layout.openTabs.first { $0.id == id }?.item.name }
        let chosen = try XCTUnwrap(layout.selected(in: full.node).flatMap { id in layout.openTabs.first { $0.id == id } })
        func items(_ place: ElementID?) throws -> [String] {
            try XCTUnwrap(holder.subtree.first { $0.id == place }).subtree.compactMap { node -> String? in
                guard node.type == MenuItemContract.nodeType, case .string(let words)? = node.properties[.text] else { return nil }
                return words
            }
        }
        let named = titles.map { $0 == chosen.item.name ? "✓ " + $0 : $0 }
        XCTAssertTrue(try items(full.menu).allSatisfy { !named.contains($0) }, "the plain menu lists no tab")
        XCTAssertEqual(Array(try items(full.menuWithTabs).prefix(titles.count)), named, "its twin lists every tab first")
        let button = try XCTUnwrap(holder.subtree.first { $0.id == full.tabPicker })
        XCTAssertEqual(button.properties[.text], .string(chosen.item.name), "the button shows the selected tab")
        XCTAssertEqual(try items(full.tabPicker), named, "and chooses among every tab")

        let other = try XCTUnwrap(titles.first { $0 != chosen.item.name })
        let entry = try XCTUnwrap(button.subtree.first { $0.properties[.text] == .string(other) })
        XCTAssertTrue(renders.fire(try XCTUnwrap(entry.events?[ClickElementContract.clicked.token])))
        XCTAssertEqual(writes, 1, "choosing a tab is one write")
        XCTAssertEqual(state.wrappedValue.selected(in: full.node).flatMap { id in state.wrappedValue.openTabs.first { $0.id == id }?.item.name },
                       other)

        let empty = try XCTUnwrap(groups.first { $0.node == side })
        XCTAssertNil(empty.tabPicker, "an empty group has no button of tabs")
        XCTAssertNil(empty.menuWithTabs, "and no menu listing them")
    }

    /// A panel and its tabs wear the library's look until the application files its own under their keys - the
    /// panel's ground, the shown tab's box and words apart from the others' - and the look every `Text` or `Stack` of
    /// the application wears does not reach them.
    func testAPanelAndItsTabsWearTheirKeysStyles() throws {
        let state = State(F.studio())
        func parts(_ sheet: StyleSheet?) throws -> (panel: HostPatch, shown: HostPatch, other: HostPatch) {
            let holder = try surface(in: Renders().render(ZStack {
                SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }
            }.node, styles: sheet))
            var groups: [SplitWorkspaceGroup] = []
            walk(try arrangement(of: holder).root) { groups.append($0) }
            let group = try XCTUnwrap(groups.first { $0.tabs.count > 1 })
            let selected = try XCTUnwrap(group.selected)
            let child = { (id: ElementID) in try XCTUnwrap(holder.children.first { $0.id == id }) }
            let other = group.tabs.indices.first { $0 != selected }!
            return (try child(try XCTUnwrap(group.frame)), try child(group.tabs[selected]), try child(group.tabs[other]))
        }
        func words(_ tab: HostPatch) -> HostPatch? { tab.subtree.first { $0.type == TextContract.nodeType } }

        let unstyled = try parts(nil)
        XCTAssertEqual(unstyled.panel.properties[BorderElementContract.lineWidth.token], .number(1),
                       "the library's panel where the application files no sheet")
        XCTAssertEqual(unstyled.other.properties["background"], Color.transparent.memberValue, "and its tabs")

        let plain = try parts(StyleSheet { Style<Text>().font(.size(40)); Style<Stack>().background(.red) })
        XCTAssertEqual(plain.panel.properties[BorderElementContract.lineWidth.token], .number(1), "the library's panel")
        XCTAssertNotEqual(plain.shown.properties["background"], Color.red.memberValue, "no implicit Stack style")
        XCTAssertEqual(plain.other.properties["background"], Color.transparent.memberValue, "a tab not shown is clear")
        XCTAssertNil(words(plain.shown)?.properties["fontSize"], "no implicit Text style")
        XCTAssertEqual(words(plain.other)?.properties["textColor"], Color.text.opacity(0.65).memberValue.resolvingTheme(),
                       "its words dimmed")

        let filed = try parts(StyleSheet {
            Style<Surface>(.panel).background(.white).lineWidth(2)
            Style<Stack>(.panelSelectedTab).background(.purple).shape(.capsule)
            Style<Text>(.panelSelectedTabTitle).textColor(.white).font(.size(13))
        })
        XCTAssertEqual(filed.panel.properties["background"], Color.white.memberValue)
        XCTAssertEqual(filed.panel.properties[BorderElementContract.lineWidth.token], .number(2))
        XCTAssertEqual(filed.shown.properties["background"], Color.purple.memberValue, "the shown tab's box")
        XCTAssertEqual(words(filed.shown)?.properties["fontSize"], .number(13), "and its words")
        XCTAssertEqual(filed.other.properties["background"], Color.transparent.memberValue, "the other tabs keep theirs")
    }

    /// The room between a panel's header and its content is the author's: none unless set, a style's for every
    /// workspace, and a workspace's own written value over the style.
    func testTheHeaderSpacingIsTheAuthorsByStyleOrByValue() throws {
        let state = State(F.studio())
        let token = SplitWorkspaceContract.headerSpacing.token
        func spacing(_ written: Double?, _ sheet: StyleSheet) throws -> MemberValue? {
            let workspace = SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }
            let node = written.map { value in ZStack { workspace.headerSpacing(value) }.node } ?? ZStack { workspace }.node
            return try surface(in: Renders().render(node, styles: sheet)).properties[token]
        }
        let styled = StyleSheet { Style<SplitWorkspace<F.Item, Text>>().headerSpacing(6) }

        XCTAssertNil(try spacing(nil, StyleSheet {}), "none unless set")
        XCTAssertEqual(try spacing(nil, styled), .number(6), "a style's")
        XCTAssertEqual(try spacing(4, styled), .number(4), "the workspace's own over the style")
    }

    /// The room between panels is the dividers' tier's, as a split view's: unwritten unless set - the host reads the
    /// workspace's 8 - a style's for every workspace, a workspace's own over the style; and each divider's drawing is
    /// clipped to the room the workspace was given.
    func testTheDividerThicknessIsTheDividedTiers() throws {
        let state = State(F.studio())
        let token = DividedElementContract.dividerThickness.token
        func holder(_ written: Double?, _ sheet: StyleSheet) throws -> HostPatch {
            let workspace = SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }
                .divider { _ in Rectangle() }
            let node = written.map { value in ZStack { workspace.dividerThickness(value) }.node } ?? ZStack { workspace }.node
            return try surface(in: Renders().render(node, styles: sheet))
        }
        func drawn(_ holder: HostPatch) -> [MemberValue?] {
            holder.children.filter { $0.type == SplitDividerContract.nodeType }.map { divider in
                divider.children.first.flatMap {
                    $0.properties[VisualElementContract.width.token] ?? $0.properties[VisualElementContract.height.token]
                }
            }
        }
        let styled = StyleSheet { Style<SplitWorkspace<F.Item, Text>>().dividerThickness(12) }

        let cases: [(written: Double?, sheet: StyleSheet, property: Double?, room: Double)] =
            [(nil, StyleSheet {}, nil, 8), (nil, styled, 12, 12), (4, styled, 4, 4)]
        for (written, sheet, property, room) in cases {
            let surface = try holder(written, sheet)
            XCTAssertEqual(surface.properties[token], property.map(MemberValue.number), "unwritten, a style's, its own")
            let drawings = drawn(surface)
            XCTAssertFalse(drawings.isEmpty, "the studio has dividers")
            XCTAssertTrue(drawings.allSatisfy { $0 == MemberValue.number(room) }, "every drawing in \(room): \(drawings)")
        }

        // Its standard look draws on the same road, each divider the same three dots.
        let dotted = try surface(in: Renders().render(ZStack {
            SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }.dividerStyle(.dots)
        }.node))
        let dots = dotted.children.filter { $0.type == SplitDividerContract.nodeType }
            .map { $0.subtree.filter { $0.type == EllipseContract.nodeType }.count }
        XCTAssertFalse(dots.isEmpty)
        XCTAssertEqual(Set(dots), [3], "three dots in every divider")
    }

    /// Where a host states the room its platform leaves around a floating panel, a workspace's dividers take that room
    /// in every look where nothing is written; a split view keeps its own, a written room still wins, and a host
    /// stating none leaves the workspace's 8 and the dots' 4.
    func testAStatedPanelInsetIsAWorkspacesRoomInEveryLook() throws {
        let workspace = SplitWorkspaceContract.nodeType, split = SplitViewContract.nodeType
        let state = State(F.studio())
        func dotted() throws -> [MemberValue?] {
            let holder = try surface(in: Renders().render(ZStack {
                SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }.dividerStyle(.dots)
            }.node))
            return holder.children.filter { $0.type == SplitDividerContract.nodeType }
                .map { $0.children.first?.properties[VisualElementContract.width.token] ?? $0.children.first?.properties[VisualElementContract.height.token] }
        }
        HostBoundary.setPanelInset(10)
        defer { HostBoundary.setPanelInset(nil) }
        for style in [nil, SplitDividerStyle.line, .capsule, .dots] {
            XCTAssertEqual(DividedElementContract.defaultThickness(of: workspace, style: style), 10, "\(String(describing: style))")
            XCTAssertEqual(DividedElementContract.defaultThickness(of: split, style: style), style == .dots ? 4 : 6)
        }
        XCTAssertEqual(DividedElementContract.thickness(written: 3, of: workspace, style: nil), 3, "a written room wins")
        let stated = try dotted()
        XCTAssertFalse(stated.isEmpty)
        XCTAssertTrue(stated.allSatisfy { $0 == .number(10) }, "the differ draws the dots in the stated room: \(stated)")

        HostBoundary.setPanelInset(nil)
        XCTAssertEqual(DividedElementContract.defaultThickness(of: workspace, style: nil), 8)
        XCTAssertEqual(DividedElementContract.defaultThickness(of: workspace, style: .dots), 4)
        let unstated = try dotted()
        XCTAssertTrue(unstated.allSatisfy { $0 == .number(4) }, "\(unstated)")
    }

    func testAnEmptyGroupShowsWhatTheWorkspaceGivesItAndTheMenuSplitsWithOneWrite() throws {
        var layout = F.studio()
        let side = layout.groups(in: layout.regions[2])[0]
        try layout.close(.tab(try XCTUnwrap(layout.selected(in: side))))
        let state = State(layout)
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let renders = Renders()
        let holder = try surface(in: renders.render(ZStack {
            SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }
                .emptyPanel { group in Text("Nothing in \(group.id.rawValue)") }
        }.node))
        var empty: SplitWorkspaceGroup?
        walk(try arrangement(of: holder).root) { if $0.node == side { empty = $0 } }
        let shown = try XCTUnwrap(empty?.content)
        XCTAssertNil(empty?.selected)
        XCTAssertTrue(holder.subtree.first { $0.id == shown }?.subtree.contains { $0.properties[.text] == .string("Nothing in \(side.rawValue)") } == true)
        let column = holder.subtree.first { $0.id == shown }?.subtree.first { $0.type == StackContract.nodeType }
        XCTAssertEqual(column?.properties[.horizontalAlignment], .enumeration(Alignment.center.rawValue), "in the panel's middle")
        XCTAssertEqual(column?.properties[.verticalAlignment], .enumeration(Alignment.center.rawValue), "at its own size")

        let menu = try XCTUnwrap(holder.subtree.first { $0.id == empty?.menu })
        let split = try XCTUnwrap(menu.subtree.first { $0.properties[.text] == .string("Split right") })
        XCTAssertTrue(renders.fire(try XCTUnwrap(split.events?[ClickElementContract.clicked.token])))
        XCTAssertEqual(writes, 1)
        XCTAssertEqual(state.wrappedValue.groups(in: state.wrappedValue.regions[2]).count, 2)
    }

    func testADropShowsTheLayoutItsEditWouldLeaveAndLandsAsThatEditWithOneWrite() throws {
        let initial = F.studio(), state = State(initial)
        var writes: [F.Layout] = []
        state.storage.keep = { writes.append($0) }
        let renders = Renders()
        let holder = try surface(in: renders.render(workspace(state.projectedValue)))
        let changed = try XCTUnwrap(holder.events?[SplitWorkspaceContract.dropTargetChanged.token])
        let dropped = try XCTUnwrap(holder.events?[SplitWorkspaceContract.dropped.token])
        let bottom = initial.groups(in: initial.regions[1])[0], side = initial.groups(in: initial.regions[2])[0]
        let tasks = try XCTUnwrap(initial.selected(in: bottom))
        let drop = SplitDrop(source: .tab(tasks), target: .edge(of: side, .top))

        XCTAssertTrue(renders.fire(changed, with: [Optional(drop).memberValue]))
        let shown = renders.render(workspace(state.projectedValue))
        let preview = try XCTUnwrap(shown.subtree.first { $0.type == SplitWorkspaceContract.nodeType }?.properties[.preview])
        var expected = initial
        try expected.move(.tab(tasks), to: .edge(of: side, .top))
        XCTAssertEqual(SplitWorkspacePreview(memberValue: preview)?.focus, expected.active, "the group the edit makes")
        XCTAssertTrue(writes.isEmpty, "a preview writes nothing")

        XCTAssertTrue(renders.fire(dropped, with: [drop.memberValue]))
        XCTAssertEqual(writes, [expected], "the drop is the command's edit, revision and all")
        let landed = renders.render(workspace(state.projectedValue))
        XCTAssertTrue(landed.subtree.contains { $0.clearedProperties.contains(.preview) }, "the preview goes when the hand lets go")
    }

    private static func text(_ patch: HostPatch) -> String? {
        if case .string(let words)? = patch.properties[.text] { return words }
        return nil
    }

    func testThePanelMenuMovesATabOrAPanelAsADropOnAnotherPanelsMiddleDoes() throws {
        let initial = F.studio()
        let bottom = initial.groups(in: initial.regions[1])[0], side = initial.groups(in: initial.regions[2])[0]
        let tasks = try XCTUnwrap(initial.selected(in: bottom))
        func moved(by pick: (HostPatch, Renders) throws -> Void) throws -> [F.Layout] {
            let state = State(initial)
            var writes: [F.Layout] = []
            state.storage.keep = { writes.append($0) }
            let renders = Renders()
            try pick(try surface(in: renders.render(workspace(state.projectedValue))), renders)
            return writes
        }
        func item(_ submenu: String, in holder: HostPatch) throws -> [HostPatch] {
            var menu: SplitWorkspaceGroup?
            walk(try arrangement(of: holder).root) { if $0.node == bottom { menu = $0 } }
            let panel = try XCTUnwrap(holder.subtree.first { $0.id == menu?.menu })
            let sub = try XCTUnwrap(panel.subtree.first { $0.type == MenuContract.nodeType && $0.properties[.text] == .string(submenu) })
            return sub.subtree.filter { $0.type == MenuItemContract.nodeType }
        }
        for (submenu, source) in [("Move tab to", SplitSource.tab(tasks)), ("Move panel to", .node(bottom))] {
            let byMenu = try moved { holder, renders in
                let targets = try item(submenu, in: holder)
                XCTAssertEqual(targets.count, 1, "the one other panel of tools; the documents take none")
                XCTAssertTrue(targets.first.flatMap(Self.text)?.hasPrefix("Side") == true, "named by its region")
                XCTAssertTrue(renders.fire(try XCTUnwrap(targets.first?.events?[ClickElementContract.clicked.token])))
            }
            let byDrop = try moved { holder, renders in
                XCTAssertTrue(renders.fire(try XCTUnwrap(holder.events?[SplitWorkspaceContract.dropped.token]),
                                           with: [SplitDrop(source: source, target: .group(side)).memberValue]))
            }
            XCTAssertEqual(byMenu.count, 1, "\(submenu): one write")
            XCTAssertEqual(byMenu, byDrop, "\(submenu) leaves the layout a drop on the panel's middle leaves")
        }
    }

    func testThePickerNamesEveryPanelAndShowsAnEmptyOneWithOneWrite() throws {
        var layout = F.studio()
        let side = layout.groups(in: layout.regions[2])[0]
        try layout.close(.tab(try XCTUnwrap(layout.selected(in: side))))
        let state = State(layout)
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let renders = Renders()
        let holder = try surface(in: renders.render(workspace(state.projectedValue)))
        let picker = try XCTUnwrap(holder.subtree.first { $0.id == (try? arrangement(of: holder))?.picker })
        let choices = picker.subtree.filter { $0.type == MenuItemContract.nodeType }
        XCTAssertEqual(choices.count, 3, "every panel, the empty one too")
        XCTAssertEqual(choices.filter { Self.text($0)?.hasPrefix("✓ ") == true }.count, 1, "the active one checked")
        let empty = try XCTUnwrap(choices.first { $0.properties[.text] == .string("Side") }, "an empty panel by its region alone")
        XCTAssertTrue(renders.fire(try XCTUnwrap(empty.events?[ClickElementContract.clicked.token])))
        XCTAssertEqual(writes, 1)
        XCTAssertEqual(state.wrappedValue.active, side, "the empty panel is the one shown")
        XCTAssertEqual(try arrangement(of: surface(in: renders.render(workspace(state.projectedValue)))).active, side)
    }

    /// A toggle among a panel's tools takes a toolbar's form for a setting - a button that stays pressed while it is
    /// on - where its kind is unsaid or automatic; a kind said stands; its `…` entry is the same checked entry.
    func testAToggleAmongAPanelsToolsIsAButtonWhereItsKindIsUnsaid() throws {
        let state = State(F.documents(.group([.document(1)])))
        let patch = Renders().render(ZStack {
            SplitWorkspace(state.projectedValue) { tab in SplitTab("\(tab.item)") { Text("\(tab.item)") } }
                .panelToolbar { _ in
                    Toggle("Lock", isOn: true).id("lock")
                    Toggle("Wrap", isOn: false).kind(.automatic).id("wrap")
                    Toggle("Ruler", isOn: true).kind(.switch).id("ruler")
                }
        }.node)
        let holder = try surface(in: patch)
        let toggles = holder.subtree.filter { $0.type == ToggleContract.nodeType }
        let kinds = toggles.map { $0.properties[ToggleContract.kind.token].flatMap(ToggleKind.init(memberValue:)) }
        XCTAssertEqual(kinds, [.button, .button, .switch], "unsaid and automatic a button; a switch said stands")
        XCTAssertEqual(holder.subtree.filter { $0.type == MenuToggleContract.nodeType }.count, 6, "each a checked entry in both menus")
    }

    /// A panel's `…`, the picker and a tool asking for no look of its own are plain - no background at rest, one
    /// under the pointer: the style every button of the application wears does not reach them, the one it files
    /// under `.panelMenu`, `.panelPicker` or `.panelTool` does, and a tool asking for the platform's look keeps it.
    func testThePanelsOwnButtonsArePlainUntilAStyleIsFiledForThem() throws {
        let state = State(F.studio())
        func buttons(_ sheet: StyleSheet) throws -> (menu: HostPatch, picker: HostPatch, tool: HostPatch, native: HostPatch) {
            let shown = ZStack {
                SplitWorkspace(state.projectedValue) { tab in SplitTab(tab.item.name) { Text(tab.item.name) } }
                    .panelToolbar { _ in
                        Button("Save").id("save")
                        Button("Share").style(.platform).id("share")
                    }
            }.node
            let holder = try surface(in: Renders().render(shown, styles: sheet))
            let button = { (words: String) in
                holder.subtree.first { $0.type == ButtonContract.nodeType && $0.properties[.text] == .string(words) }
            }
            return (try XCTUnwrap(button("Panel menu")), try XCTUnwrap(button("Panels")),
                    try XCTUnwrap(button("Save")), try XCTUnwrap(button("Share")))
        }
        var shown = try buttons(StyleSheet { Style<Button>().background(.purple) })
        for (name, patch) in [("menu", shown.menu), ("picker", shown.picker), ("tool", shown.tool)] {
            XCTAssertEqual(patch.properties["background"], Color.transparent.memberValue, "the \(name) is plain at rest")
            XCTAssertEqual(patch.properties["BorderElement.lineWidth"], .number(0), "the \(name) has no frame on any platform")
        }
        XCTAssertEqual(shown.menu.properties["showsMenuArrow"], .bool(false), "the `…` alone, no arrow beside it")
        XCTAssertNil(shown.native.properties["background"], "a tool asking for the platform's look keeps it")
        XCTAssertNil(shown.native.properties["BorderElement.lineWidth"], "and its frame")

        shown = try buttons(StyleSheet {
            Style<Button>().background(.purple)
            Style<Button>(.panelMenu).background(.red)
            Style<Button>(.panelPicker).background(.green)
            Style<Button>(.panelTool).background(.blue)
        })
        XCTAssertEqual(shown.menu.properties["background"], Color.red.memberValue, "the menu's own style")
        XCTAssertEqual(shown.picker.properties["background"], Color.green.memberValue, "the picker's own style")
        XCTAssertEqual(shown.tool.properties["background"], Color.blue.memberValue, "the tools' own style")
    }

    /// A toggle among a panel's tools standing as a button is as plain as the tools - no frame, no background at rest
    /// nor while on, its picture in their square - its state its picture's; a switch said stands as the platform draws
    /// it, a toggle asking for a look of its own keeps it, and a style filed under `.panelTool` gives it a background
    /// while on.
    func testAToggleAmongAPanelsToolsIsAsPlainAsTheToolsUntilAStyleSaysMore() throws {
        let state = State(F.documents(.group([.document(1)])))
        func toggles(_ sheet: StyleSheet) throws -> [String: HostPatch] {
            let patch = Renders().render(ZStack {
                SplitWorkspace(state.projectedValue) { tab in SplitTab("\(tab.item)") { Text("\(tab.item)") } }
                    .panelToolbar { _ in
                        Toggle("Lock", isOn: true).icon(on: .lock, off: .unlock).id("lock")
                        Toggle("Ruler", isOn: true).kind(.switch).id("ruler")
                        Toggle("Wrap", isOn: true).style(.platform).id("wrap")
                    }
            }.node, styles: sheet)
            let holder = try surface(in: patch)
            return Dictionary(uniqueKeysWithValues: holder.subtree.filter { $0.type == ToggleContract.nodeType }
                .compactMap { node in node.properties[.text]?.string.map { ($0, node) } })
        }
        var shown = try toggles(StyleSheet { Style<Toggle>().background(.purple) })
        let lock = try XCTUnwrap(shown["Lock"])
        XCTAssertEqual(lock.properties["background"], Color.transparent.memberValue, "plain while on")
        XCTAssertEqual(lock.properties["BorderElement.lineWidth"], .number(0), "no frame")
        XCTAssertEqual(lock.properties[.iconSize], .number(15), "its picture in the tools' square")
        XCTAssertEqual(try XCTUnwrap(shown["Ruler"]).properties["background"], Color.purple.memberValue,
                       "a switch wears the application's toggles' look")
        XCTAssertNil(try XCTUnwrap(shown["Wrap"]).properties["background"], "a toggle asking for the platform's look")

        shown = try toggles(StyleSheet {
            Style<Toggle>(.panelTool).controlState(.on) { $0.background(.blue) }
        })
        XCTAssertEqual(try XCTUnwrap(shown["Lock"]).properties["background"], Color.blue.memberValue,
                       "a background while on, as the style filed under the key says")
    }

    func testATabTellsAScreenReaderItsPlaceAndAHeaderNamesItsPanel() throws {
        let state = State(F.studio())
        let renders = Renders()
        let holder = try surface(in: renders.render(workspace(state.projectedValue)))
        let docs = state.wrappedValue.groups(in: state.wrappedValue.regions[0])[0]
        var places: SplitWorkspaceGroup?
        walk(try arrangement(of: holder).root) { if $0.node == docs { places = $0 } }
        let tabs = try XCTUnwrap(places?.tabs).compactMap { id in holder.subtree.first { $0.id == id } }
        XCTAssertEqual(tabs.map { $0.properties[.accessibilityValue] }, [.string("Selected, 1 of 2"), .string("2 of 2")])
        let header = try XCTUnwrap(holder.subtree.first { $0.id == places?.header })
        XCTAssertEqual(header.properties[.accessibilityLabel], .string("Documents · Document 1"), "its region and the tab it shows")
    }

    func testEscapeReturnsTheMaximizationTheUserWorksInAndIsNoKeyOtherwise() throws {
        var layout = F.studio()
        let calm = try surface(in: Renders().render(workspace(State(layout).projectedValue)))
        XCTAssertFalse([Key](memberValue: calm.properties[.keysTaken] ?? .nothing)?.contains(.escape) == true,
                       "nothing maximized: Escape stays the fields'")

        let docs = layout.groups(in: layout.regions[0])[0]
        try layout.maximize(docs)
        let state = State(layout)
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let renders = Renders()
        let holder = try surface(in: renders.render(workspace(state.projectedValue)))
        XCTAssertEqual([Key](memberValue: holder.properties[.keysTaken] ?? .nothing), [.escape])
        XCTAssertTrue(renders.fire(try XCTUnwrap(holder.events?[KeyboardElementContract.keyPressed.token]),
                                   with: [Key.escape.memberValue, KeyModifiers().memberValue]))
        XCTAssertEqual(writes, 1)
        XCTAssertFalse(state.wrappedValue.isMaximized(docs), "Escape returned it")
    }

    func testARefusedDestinationShowsNoPreviewAndWritesNothing() throws {
        let initial = F.studio(), state = State(initial)
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let renders = Renders()
        let holder = try surface(in: renders.render(workspace(state.projectedValue)))
        let docs = initial.groups(in: initial.regions[0])[0], bottom = initial.groups(in: initial.regions[1])[0]
        let tasks = try XCTUnwrap(initial.selected(in: bottom))
        for target in [SplitTarget.group(docs), .edge(of: docs, .end), .group(bottom, before: tasks)] {
            let drop = SplitDrop(source: .tab(tasks), target: target)
            XCTAssertTrue(renders.fire(try XCTUnwrap(holder.events?[SplitWorkspaceContract.dropTargetChanged.token]),
                                       with: [Optional(drop).memberValue]))
            let shown = renders.render(workspace(state.projectedValue))
            XCTAssertFalse(shown.subtree.contains { $0.properties[.preview] != nil }, "\(target) shows no preview")
            XCTAssertTrue(renders.fire(try XCTUnwrap(holder.events?[SplitWorkspaceContract.dropped.token]), with: [drop.memberValue]))
        }
        XCTAssertEqual(writes, 0)
        XCTAssertEqual(state.wrappedValue, initial)
    }

    func testACarriedGroupOrABoundaryDropMakesTheEditTheCommandWould() throws {
        var initial = F.studio()
        let bottom = initial.groups(in: initial.regions[1])[0]
        let alerts = try XCTUnwrap(initial.tabs(in: bottom).last?.id)
        try initial.move(.tab(alerts), to: .edge(of: bottom, .end))
        guard case let .branch(row, .horizontal, children)? = initial.tree(in: initial.regions[1]) else { return XCTFail("Expected a row") }
        let state = State(initial)
        var writes: [F.Layout] = []
        state.storage.keep = { writes.append($0) }
        let renders = Renders()
        let holder = try surface(in: renders.render(workspace(state.projectedValue)))
        let dropped = try XCTUnwrap(holder.events?[SplitWorkspaceContract.dropped.token])
        let side = initial.groups(in: initial.regions[2])[0]
        let clock = try XCTUnwrap(initial.selected(in: side))

        var between = initial
        try between.move(.tab(clock), to: .between(split: row, first: F.nodeID(children[0]), second: F.nodeID(children[1])))
        XCTAssertTrue(renders.fire(dropped, with: [SplitDrop(source: .tab(clock),
            target: .between(split: row, first: F.nodeID(children[0]), second: F.nodeID(children[1]))).memberValue]))
        XCTAssertEqual(writes.last, between, "a tab over a divider stands between its neighbors")

        _ = renders.render(workspace(state.projectedValue))
        var carried = between
        let group = F.nodeID(children[1])
        try carried.move(.node(group), to: .edge(of: F.nodeID(children[0]), .start))
        XCTAssertTrue(renders.fire(dropped, with: [SplitDrop(source: .node(group), target: .edge(of: F.nodeID(children[0]), .start)).memberValue]))
        XCTAssertEqual(writes.last, carried, "a carried header takes its whole group")
        XCTAssertEqual(writes.count, 2)
    }
}

private extension SplitLayoutFixture.Item {
    var name: String {
        switch self {
        case .document(let number): "Document \(number)"
        case .tool(let number): "Tool \(number)"
        }
    }
}

/// A view counting presses of its own button in its own state.
private struct Tally: View {
    @State private var count = 0

    var body: some View {
        VStack {
            Text("Counted \(count)")
            Button("Count") { count += 1 }
        }
    }
}
