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
        XCTAssertEqual(arrangement.dividerThickness, 8)
        guard case .branch(let root) = arrangement.root else { return XCTFail("Expected the region columns") }
        XCTAssertEqual(root.slots.count, 2)
        var groups: [SplitWorkspaceGroup] = [], dividers: [ElementID] = []
        func walk(_ node: SplitWorkspaceNode) {
            switch node {
            case .group(let group): groups.append(group)
            case .branch(let branch):
                dividers += branch.dividers
                branch.slots.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        XCTAssertEqual(groups.map(\.node), state.wrappedValue.allGroups)
        XCTAssertEqual(dividers.count, 2)
        let placed = groups.flatMap { [$0.frame, $0.header] + ($0.content.map { [$0] } ?? []) } + dividers
        XCTAssertEqual(Set(placed).count, placed.count)
        XCTAssertEqual(Set(surface.children.map(\.id)), Set(placed), "the surface's children are exactly its places")
        XCTAssertEqual(surface.children.filter { $0.type == SplitDividerContract.nodeType }.map(\.id).sorted { "\($0)" < "\($1)" },
                       dividers.sorted { "\($0)" < "\($1)" })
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
                Group {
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
        let children = root.slots.map(\.node)
        let change = SplitBranchAdjustment(branch: root.node, children: children, slots: [
            SplitNodeAdjustment(node: children[0], declared: .fill, value: .proportional(1.5)),
        ], slackWeight: 0)
        XCTAssertTrue(renders.fire(handler, with: [change.memberValue]))
        XCTAssertEqual(writes.count, 1)
        XCTAssertEqual(state.wrappedValue.sizes[children[0]]?.adjusted, .proportional(1.5))

        let stale = SplitBranchAdjustment(branch: root.node, children: children.reversed(), slots: [], slackWeight: 0)
        XCTAssertTrue(renders.fire(handler, with: [stale.memberValue]))
        XCTAssertTrue(renders.fire(handler, with: [change.memberValue]))
        XCTAssertEqual(writes.count, 1, "a stale or unchanged adjustment writes nothing")

        let again = try arrangement(of: surface(in: renders.render(workspace(state.projectedValue))))
        guard case .branch(let adjusted) = again.root else { return XCTFail("Expected a branch") }
        XCTAssertEqual(adjusted.slots[0].adjusted, .proportional(1.5))
    }

    func testSelectingAnotherTabKeepsTheContentAlreadyShownOnTheSurface() throws {
        let state = State(F.studio())
        let renders = Renders()
        let first = try surface(in: renders.render(workspace(state.projectedValue)))
        let docs = state.wrappedValue.groups(in: state.wrappedValue.regions[0])[0]
        let tabs = state.wrappedValue.tabs(in: docs).map(\.id)
        guard case .branch(let root) = try arrangement(of: first).root,
              case .group(let group) = root.slots[0].content, let shown = group.content else { return XCTFail("Expected the docs group") }
        try state.wrappedValue.select(tabs[1])
        let second = try surface(in: renders.render(workspace(state.projectedValue)))
        guard case .branch(let next) = try arrangement(of: second).root,
              case .group(let selected) = next.slots[0].content else { return XCTFail("Expected the docs group") }
        XCTAssertNotEqual(selected.content, shown)
        XCTAssertFalse(second.children.contains { $0.id == shown && $0.replace }, "the first tab's content stays mounted")
        if case .arranged(let patches) = second.children { XCTAssertTrue(patches.map(\.id).contains(shown)) }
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
