// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A panel's `…` menu opens what a tab or a panel shows elsewhere by its address, leaving the source as it stands.
@MainActor
final class SplitWorkspaceLinkTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    private func menu(of group: SplitNodeID, _ state: State<F.Layout>, renders: Renders,
                      address: @escaping @MainActor (SplitSelection<F.Item>) -> String?) throws -> HostPatch {
        let holder = try XCTUnwrap(renders.render(ZStack {
            SplitWorkspace(state.projectedValue) { tab in SplitTab("\(tab.item)") { Text("\(tab.item)") } }
                .externalAddress(address)
        }.node).children.first { $0.type == SplitWorkspaceContract.nodeType })
        let arrangement = try XCTUnwrap(holder.properties[.arrangement].flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        var found: ElementID?
        func walk(_ node: SplitWorkspaceNode) {
            switch node {
            case .group(let shown): if shown.node == group { found = shown.menu }
            case .branch(let branch): branch.children.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        return try XCTUnwrap(holder.subtree.first { $0.id == found })
    }

    func testOpenSeparatelyLaunchesTheAddressAndLeavesTheSourceAsItStands() async throws {
        let state = State(F.studio())
        var writes = 0
        state.storage.keep = { _ in writes += 1 }
        let bottom = state.wrappedValue.groups(in: state.wrappedValue.regions[1])[0]
        var asked: [[F.Item]] = []
        let renders = Renders()
        let panel = try menu(of: bottom, state, renders: renders) { selection in
            asked.append(selection.tabs.map(\.item))
            return selection.single.map { "studio://tool/\($0)" } ?? "studio://panel/\(selection.tabs.count)"
        }
        XCTAssertTrue(asked.contains([.tool(1)]) && asked.contains([.tool(1), .tool(2)]),
                      "made as the menu is: each panel's tab shown, and the panel where it holds several")
        let tab = try XCTUnwrap(panel.subtree.first { $0.properties[.text] == .string("Open separately") })
        XCTAssertNotNil(panel.subtree.first { $0.properties[.text] == .string("Open panel separately") })

        _ = drainedActs()
        XCTAssertTrue(renders.fire(try XCTUnwrap(tab.events?[ClickElementContract.clicked.token])))
        for _ in 0..<20 { await Task.yield() }
        let launched = drainedActs().filter { $0.act == ApplicationContract.launchAddress.token }
        XCTAssertEqual(launched.map(\.arguments), [[.string("studio://tool/tool(1)")]])
        if let id = launched.first?.completion { HostBoundary.reply(id, with: [.bool(true)]) }
        for _ in 0..<20 { await Task.yield() }
        XCTAssertEqual(writes, 0, "the tab stays where it stands")
    }

    func testASelectionWithNoAddressOffersNoOpening() throws {
        let state = State(F.studio())
        let bottom = state.wrappedValue.groups(in: state.wrappedValue.regions[1])[0]
        let panel = try menu(of: bottom, state, renders: Renders()) { _ in nil }
        XCTAssertNil(panel.subtree.first { $0.properties[.text] == .string("Open separately") })
        XCTAssertNil(panel.subtree.first { $0.properties[.text] == .string("Open panel separately") })
    }
}
