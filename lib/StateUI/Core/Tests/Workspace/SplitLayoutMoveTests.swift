// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import XCTest

@MainActor
final class SplitLayoutMoveTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    func testCenterMergePreservesOrderSelectionAndThePromotedBranchIdentity() throws {
        var layout = F.documents(.columns(.group([.document(1), .document(2)]),
                                          .rows(.group([.document(3), .document(4)]), .group([.document(5)]))))
        let region = layout.regions[0]
        let root = try F.branch(layout.tree(in: region))
        let inner = try F.branch(root.children[1])
        let groups = layout.groups(in: region)
        let source = layout.tabs(in: groups[0]).map(\.id)
        let destination = layout.tabs(in: groups[1]).map(\.id)
        try layout.select(source[1])
        let revision = layout.revision
        try layout.move(.node(groups[0]), to: .group(groups[1], before: destination[1]))
        XCTAssertEqual(layout.revision, revision + 1)
        XCTAssertEqual(layout.tree(in: region), .branch(inner.id, .vertical, [.group(groups[1]), .group(groups[2])]))
        XCTAssertEqual(layout.tabs(in: groups[1]).map(\.id), [destination[0], source[0], source[1], destination[1]])
        XCTAssertEqual(layout.selected(in: groups[1]), source[1])
        XCTAssertEqual(layout.activeGroup(for: .document), groups[1])
    }

    func testRegionEdgeSplitsTheRootThatRemainsAfterExtraction() throws {
        var layout = F.documents(.columns(.group([.document(1)]), .rows(.group([.document(2)]), .group([.document(3)]))))
        let region = layout.regions[0]
        let outer = try F.branch(layout.tree(in: region))
        let nested = try F.branch(outer.children[1])
        let groups = layout.groups(in: region)
        let originalIDs = layout.openTabs.map(\.id)
        try layout.move(.node(groups[0]), to: .regionEdge(region, .top))
        let promoted = try F.branch(layout.tree(in: region))
        XCTAssertEqual(layout.tree(in: region), .branch(promoted.id, .vertical, [
            .group(groups[0]), .branch(nested.id, .vertical, [.group(groups[1]), .group(groups[2])]),
        ]))
        XCTAssertEqual(layout.openTabs.map(\.id), originalIDs)
        let same = layout
        try layout.move(.node(groups[0]), to: .regionEdge(region, .top))
        XCTAssertEqual(layout, same)
    }

    func testMovingABranchBetweenSiblingsKeepsItsWholeSubtreeEvenAlongTheSameAxis() throws {
        var layout = F.documents(.columns(.group([.document(1)]), .group([.document(2)]),
                                          .columns(.group([.document(3)]), .group([.document(4)]))))
        let region = layout.regions[0]
        let root = try F.branch(layout.tree(in: region))
        let subtree = try F.branch(root.children[2])
        let first = F.nodeID(root.children[0]), second = F.nodeID(root.children[1])
        let revision = layout.revision
        try layout.move(.node(subtree.id), to: .between(split: root.id, first: first, second: second))
        XCTAssertEqual(layout.tree(in: region), .branch(root.id, .horizontal, [root.children[0], root.children[2], root.children[1]]))
        XCTAssertEqual(layout.revision, revision + 1)
        let before = layout
        XCTAssertThrowsError(try layout.open(.document(5), at: .between(split: root.id, first: first, second: second))) {
            XCTAssertEqual($0 as? SplitEditError, .staleTarget)
        }
        XCTAssertEqual(layout, before)
    }

    func testEdgesReuseTheMatchingAxisAndWrapTheOtherAxis() throws {
        var layout = F.documents(.rows(.group([.document(1)]), .group([.document(2)])))
        let region = layout.regions[0]
        let root = try F.branch(layout.tree(in: region))
        let groups = layout.groups(in: region)
        let above = try layout.split(groups[1], toward: .top)
        XCTAssertEqual(layout.tree(in: region), .branch(root.id, .vertical, [.group(groups[0]), .group(above), .group(groups[1])]))
        let right = try layout.split(above, toward: .end)
        let nested = try F.branch(try F.branch(layout.tree(in: region)).children[1])
        XCTAssertEqual(layout.tree(in: region), .branch(root.id, .vertical, [
            .group(groups[0]), .branch(nested.id, .horizontal, [.group(above), .group(right)]), .group(groups[1]),
        ]))
        try layout.close(.node(right))
        XCTAssertEqual(layout.tree(in: region), .branch(root.id, .vertical, [.group(groups[0]), .group(above), .group(groups[1])]))
    }

    func testAnEdgeOpenPublishesOnceAndASoleTabCannotSplitItsOwnGroup() throws {
        var layout = F.documents(.group([.document(1)]))
        let region = layout.regions[0], source = layout.groups(in: layout.regions[0])[0]
        let tab = try XCTUnwrap(layout.selected(in: source))
        let before = layout
        for edge in [SplitEdge.start, .end, .top, .bottom] {
            try layout.move(.tab(tab), to: .edge(of: source, edge))
            try layout.move(.tab(tab), to: .regionEdge(region, edge))
            try layout.move(.node(source), to: .regionEdge(region, edge))
        }
        XCTAssertEqual(layout, before)
        let newTab = try layout.open(.document(2), at: .edge(of: source, .start))
        let groups = layout.groups(in: region)
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups.last, source)
        XCTAssertEqual(layout.selected(in: groups[0]), newTab)
        XCTAssertEqual(layout.selected(in: source), tab)
        XCTAssertEqual(layout.revision, before.revision + 1)
        var untouched = before
        let next = try untouched.open(.document(2), at: .edge(of: source, .start))
        XCTAssertEqual(next, newTab)
        XCTAssertEqual(untouched, layout)
    }

    func testCrossRegionSubtreeMoveAndCloseLeaveEachRegionUsable() throws {
        var layout = F.Layout(regions: .columns(
            .region("first", title: "First", accepting: .tool, content: .rows(.group([.tool(1)]), .group([.tool(2)]))),
            .region("next", title: "Next", accepting: .tool, content: .group([.tool(3)]))
        ))
        let origin = layout.regions[0], destination = layout.regions[1]
        let original = try XCTUnwrap(layout.tree(in: origin))
        let subtree = try F.branch(original).id, target = layout.groups(in: destination)[0]
        let tabs = layout.openTabs
        let before = layout
        XCTAssertThrowsError(try layout.move(.node(subtree), to: .group(target))) {
            XCTAssertEqual($0 as? SplitEditError, .unsupportedTarget)
        }
        XCTAssertEqual(layout, before)
        try layout.move(.node(subtree), to: .edge(of: target, .start))
        let newRoot = try F.branch(layout.tree(in: destination))
        XCTAssertEqual(layout.tree(in: destination), .branch(newRoot.id, .horizontal, [original, .group(target)]))
        let placeholder = try XCTUnwrap(layout.groups(in: origin).first)
        XCTAssertEqual(layout.tree(in: origin), .group(placeholder))
        XCTAssertTrue(layout.tabs(in: placeholder).isEmpty)
        XCTAssertEqual(layout.openTabs.map(\.id), tabs.map(\.id))
        XCTAssertTrue(layout.openTabs.allSatisfy { $0.regionID == destination })
        XCTAssertEqual(layout.openTabs.map(\.groupID), tabs.map(\.groupID))
        try layout.close(.node(subtree))
        XCTAssertEqual(layout.tree(in: destination), .group(target))
        XCTAssertEqual(layout.tree(in: origin), .group(placeholder))
        XCTAssertEqual(layout.openTabs.map(\.item), [.tool(3)])
        XCTAssertEqual(layout.activeGroup(for: .tool), target)
    }

    func testInvalidSourcesTargetsAndCyclesPreserveTheEntireModelAndAllocator() throws {
        var layout = F.studio()
        let docs = layout.groups(in: layout.regions[0])[0]
        let tool = layout.groups(in: layout.regions[1])[0]
        let added = try layout.split(docs, toward: .end)
        let obsolete = try layout.split(added, toward: .bottom)
        let removed = try layout.open(.document(9), at: .group(obsolete))
        try layout.close(.node(obsolete))
        let root = try F.branch(layout.tree(in: layout.regions[0])).id
        let tab = try XCTUnwrap(layout.selected(in: docs))
        let toolTab = try XCTUnwrap(layout.selected(in: tool))
        let before = layout
        func rejects(_ reason: SplitEditError, _ edit: (inout F.Layout) throws -> Void, line: UInt = #line) {
            XCTAssertThrowsError(try edit(&layout), line: line) { XCTAssertEqual($0 as? SplitEditError, reason, line: line) }
            XCTAssertEqual(layout, before, line: line)
        }
        rejects(.incompatibleDomain) { _ = try $0.open(.tool(10), at: .edge(of: added, .top)) }
        rejects(.incompatibleDomain) { try $0.move(.node(added), to: .group(tool)) }
        rejects(.incompatibleDomain) { try $0.move(.tab(toolTab), to: .edge(of: docs, .bottom)) }
        rejects(.staleTarget) { try $0.move(.tab(tab), to: .group(added, before: toolTab)) }
        rejects(.staleTarget) { try $0.move(.tab(tab), to: .between(split: root, first: added, second: docs)) }
        rejects(.missingSource) { try $0.move(.tab(removed), to: .group(docs)) }
        rejects(.missingSource) { try $0.close(.node(obsolete)) }
        rejects(.missingTarget) { try $0.move(.tab(tab), to: .edge(of: obsolete, .end)) }
        rejects(.cycle) { try $0.move(.node(root), to: .edge(of: added, .end)) }
        var baseline = before
        XCTAssertEqual(try layout.split(docs, toward: .bottom), try baseline.split(docs, toward: .bottom))
        XCTAssertEqual(try layout.open(.document(5), at: .group(docs)), try baseline.open(.document(5), at: .group(docs)))
        XCTAssertEqual(layout, baseline)
    }
}
