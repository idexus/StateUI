// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

@MainActor
final class SplitLayoutAdjustmentTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    private func node(_ raw: UInt64) -> SplitNodeID { SplitNodeID(rawValue: raw) }

    func testTheRegionSkeletonTakesItsIDsAfterTheGroupsAndKeepsTheirSlots() throws {
        let layout = F.Layout(regions: .columns(
            .region("docs", title: "Documents", accepting: .document, content: .group([.document(1)])),
            .rows(
                .region("bottom", title: "Bottom", accepting: .tool, content: .group([.tool(1)]))
                    .size(.automatic, minimum: 96, maximum: 240),
                .region("side", title: "Side", accepting: .tool, content: .group([.tool(2)]))
            ).size(.proportional(2))
        ))
        XCTAssertEqual(layout.regions.map { layout.groups(in: $0).map(\.rawValue) }, [[1], [2], [3]])
        XCTAssertEqual(layout.skeletonRoot, node(4))
        XCTAssertEqual(layout.skeleton[node(4)], .branch(.horizontal, [node(5), node(6)]))
        XCTAssertEqual(layout.skeleton[node(5)], .region(layout.regions[0]))
        XCTAssertEqual(layout.skeleton[node(6)], .branch(.vertical, [node(7), node(8)]))
        XCTAssertEqual(layout.sizes[node(6)]?.length, .proportional(2))
        XCTAssertEqual(layout.sizes[node(7)], SplitLayoutSize(length: .automatic, minimum: 96, maximum: 240))

        var next = layout
        let fresh = try next.split(layout.groups(in: layout.regions[0])[0], toward: .end)
        XCTAssertEqual(fresh, node(9), "a new group continues after the skeleton")
    }

    func testACommittedRegionBoundaryAdvancesTheRevisionOnceAndAnIdenticalOneNotAtAll() throws {
        var layout = F.studio()
        let root = layout.skeletonRoot
        guard case let .branch(_, children)? = layout.skeleton[root] else { return XCTFail("Expected a skeleton branch") }
        let change = SplitBranchAdjustment(branch: root, children: children, sizes: [
            SplitNodeAdjustment(node: children[0], declared: .fill, value: .proportional(1.4)),
            SplitNodeAdjustment(node: children[1], declared: .fill, value: .proportional(0.6)),
        ], slackWeight: 0)
        let revision = layout.revision
        try layout.adjust(change)
        XCTAssertEqual(layout.revision, revision + 1)
        XCTAssertEqual(layout.sizes[children[0]]?.adjusted, .proportional(1.4))
        XCTAssertEqual(layout.sizes[children[1]]?.adjusted, .proportional(0.6))

        let adjusted = layout
        try layout.adjust(change)
        XCTAssertEqual(layout, adjusted)
    }

    func testAStaleOrMalformedAdjustmentChangesNothing() throws {
        var layout = F.studio()
        let root = layout.skeletonRoot
        guard case let .branch(_, children)? = layout.skeleton[root] else { return XCTFail("Expected a skeleton branch") }
        let original = layout
        func rejects(_ change: SplitBranchAdjustment, with reason: SplitEditError, line: UInt = #line) {
            XCTAssertThrowsError(try layout.adjust(change), line: line) { XCTAssertEqual($0 as? SplitEditError, reason, line: line) }
            XCTAssertEqual(layout, original, line: line)
        }
        let value = SplitNodeAdjustment(node: children[0], declared: .fill, value: .proportional(2))
        rejects(SplitBranchAdjustment(branch: node(99), children: children, sizes: [value], slackWeight: 0), with: .missingSource)
        rejects(SplitBranchAdjustment(branch: root, children: children.reversed(), sizes: [value], slackWeight: 0), with: .staleTarget)
        rejects(SplitBranchAdjustment(branch: root, children: children, sizes: [
            SplitNodeAdjustment(node: children[0], declared: .automatic, value: .fixed(200)),
        ], slackWeight: 0), with: .staleTarget)
        rejects(SplitBranchAdjustment(branch: root, children: children, sizes: [
            SplitNodeAdjustment(node: node(99), declared: .fill, value: .proportional(2)),
        ], slackWeight: 0), with: .staleTarget)
        rejects(SplitBranchAdjustment(branch: root, children: children, sizes: [
            SplitNodeAdjustment(node: children[0], declared: .fill, value: .fixed(200)),
        ], slackWeight: 0), with: .unsupportedTarget)
        rejects(SplitBranchAdjustment(branch: root, children: children, sizes: [value], slackWeight: -1), with: .unsupportedTarget)
    }

    func testAGroupBranchAdjustmentKeepsAnAutomaticPreferenceAndTheSlackUntilReset() throws {
        var layout = F.documents(.columns(.group([.document(1)]).size(.automatic, minimum: 40),
                                          .group([.document(2)]).size(.fill, maximum: 300)))
        let branch = try F.branch(layout.tree(in: layout.regions[0]))
        let ids = branch.children.map(F.nodeID)
        let declared = layout.sizes
        try layout.adjust(SplitBranchAdjustment(branch: branch.id, children: ids, sizes: [
            SplitNodeAdjustment(node: ids[0], declared: .automatic, value: .fixed(240)),
            SplitNodeAdjustment(node: ids[1], declared: .fill, value: .proportional(1)),
        ], slackWeight: 0.5))
        XCTAssertEqual(layout.sizes[ids[0]]?.adjusted, .fixed(240))
        XCTAssertNil(layout.sizes[ids[1]]?.adjusted, "a share equal to the declaration records no adjustment")
        XCTAssertEqual(layout.slack[branch.id], 0.5)

        try layout.resetSize(branch.id)
        XCTAssertEqual(layout.sizes, declared)
        XCTAssertNil(layout.slack[branch.id])
    }

    func testEqualizingARegionBranchUsesTheSameSlots() throws {
        var layout = F.Layout(regions: .columns(
            .region("docs", title: "Documents", accepting: .document, content: .group([.document(1)]))
                .size(.proportional(3)),
            .region("side", title: "Side", accepting: .tool, content: .group([.tool(1)]))
        ))
        let root = layout.skeletonRoot
        guard case let .branch(_, children)? = layout.skeleton[root] else { return XCTFail("Expected a skeleton branch") }
        let revision = layout.revision
        try layout.equalize(root)
        XCTAssertEqual(layout.sizes[children[0]]?.adjusted, .fill)
        XCTAssertEqual(layout.revision, revision + 1)
        try layout.resetSize(root)
        XCTAssertNil(layout.sizes[children[0]]?.adjusted)
        XCTAssertEqual(layout.revision, revision + 2)
    }

    func testABindingPublishesOneUserWriteForAnAcceptedAdjustmentAndNoneOtherwise() throws {
        let initial = F.studio(), state = State(initial)
        var writes: [F.Layout] = []
        state.storage.keep = { writes.append($0) }
        let root = initial.skeletonRoot
        guard case let .branch(_, children)? = initial.skeleton[root] else { return XCTFail("Expected a skeleton branch") }
        let change = SplitBranchAdjustment(branch: root, children: children, sizes: [
            SplitNodeAdjustment(node: children[0], declared: .fill, value: .proportional(1.2)),
        ], slackWeight: 0)
        XCTAssertThrowsError(try state.projectedValue.editSplitLayout(origin: .user) {
            try $0.adjust(SplitBranchAdjustment(branch: root, children: children.reversed(), sizes: [], slackWeight: 0))
        })
        XCTAssertTrue(writes.isEmpty)
        XCTAssertTrue(try state.projectedValue.editSplitLayout(origin: .user) { try $0.adjust(change) })
        XCTAssertFalse(try state.projectedValue.editSplitLayout(origin: .user) { try $0.adjust(change) })
        XCTAssertEqual(writes.count, 1)
        XCTAssertEqual(writes.first?.sizes[children[0]]?.adjusted, .proportional(1.2))
    }
}
