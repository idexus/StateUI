// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import XCTest

@MainActor
final class SplitLayoutInvariantTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    func testEveryTabInsertionInSmallTreesPreservesTheOtherTabsOwnershipAndOrder() throws {
        for shape in 0..<3 {
            for mask in 0..<8 {
                let leaves: [SplitGroups<F.Item>] = (0..<3).map { index in
                    let items: [F.Item] = mask & (1 << index) == 0 ? [.document(index)] : [.document(index), .document(index)]
                    return .group(items)
                }
                let preset: SplitGroups<F.Item>
                switch shape {
                case 0: preset = .columns(leaves[0], leaves[1], leaves[2])
                case 1: preset = .columns(leaves[0], .rows(leaves[1], leaves[2]))
                default: preset = .rows(.columns(leaves[0], leaves[1]), leaves[2])
                }
                let original = F.documents(preset)
                let groups = original.groups(in: original.regions[0])
                let root = try F.branch(original.tree(in: original.regions[0]))
                let a = F.nodeID(root.children[0]), b = F.nodeID(root.children[1])
                for group in groups {
                    var rejected = original
                    let tab = try XCTUnwrap(original.selected(in: group))
                    XCTAssertThrowsError(try rejected.move(.tab(tab), to: .between(split: root.id, first: b, second: a))) {
                        XCTAssertEqual($0 as? SplitEditError, .staleTarget)
                    }
                    XCTAssertEqual(rejected, original)
                    XCTAssertThrowsError(try rejected.move(.node(root.id), to: .edge(of: group, .bottom))) {
                        XCTAssertEqual($0 as? SplitEditError, .cycle)
                    }
                    XCTAssertEqual(rejected, original)
                }
                for source in groups {
                    for tab in original.tabs(in: source) {
                        for target in groups {
                            let anchors: [SplitTabID?] = original.tabs(in: target).map(\.id) + [nil]
                            for anchor in anchors {
                                try verifyInsertion(from: source, tab: tab.id, to: target, before: anchor, in: original)
                            }
                        }
                    }
                }
            }
        }
    }

    private func verifyInsertion(from source: SplitNodeID, tab: SplitTabID, to target: SplitNodeID,
                                 before anchor: SplitTabID?, in original: F.Layout) throws {
        let region = original.regions[0], groups = original.groups(in: region)
        var expected = Dictionary(uniqueKeysWithValues: groups.map { ($0, original.tabs(in: $0).map(\.id)) })
        var edited = original
        try edited.move(.tab(tab), to: .group(target, before: anchor))
        if tab != anchor {
            expected[source]?.removeAll { $0 == tab }
            var destination = try XCTUnwrap(expected[target])
            let index = try anchor.map { key in try XCTUnwrap(destination.firstIndex(of: key)) } ?? destination.endIndex
            destination.insert(tab, at: index)
            expected[target] = destination
            if expected[source]?.isEmpty == true { expected[source] = nil }
        }
        let orderedGroups = groups.filter { expected[$0] != nil }
        XCTAssertEqual(edited.groups(in: region), orderedGroups)
        for group in orderedGroups {
            let actual = edited.tabs(in: group).map(\.id)
            XCTAssertEqual(actual, expected[group])
            XCTAssertTrue(actual.contains(try XCTUnwrap(edited.selected(in: group))))
        }
        let changed = expected[target] != original.tabs(in: target).map(\.id)
        XCTAssertEqual(edited.revision, original.revision + (changed ? 1 : 0))
        if !changed { XCTAssertEqual(edited, original) }
        XCTAssertEqual(edited.openTabs.map(\.id), original.openTabs.map(\.id))
        let reachable = orderedGroups.flatMap { edited.tabs(in: $0).map(\.id) }
        XCTAssertEqual(Set(reachable), Set(original.openTabs.map(\.id)))
        XCTAssertEqual(Set(reachable).count, reachable.count)
        var seen = Set<SplitNodeID>()
        func visit(_ node: SplitTreeView) {
            XCTAssertTrue(seen.insert(F.nodeID(node)).inserted)
            if case .branch(_, _, let children) = node {
                XCTAssertGreaterThanOrEqual(children.count, 2)
                children.forEach(visit)
            }
        }
        visit(try XCTUnwrap(edited.tree(in: region)))
    }
}
