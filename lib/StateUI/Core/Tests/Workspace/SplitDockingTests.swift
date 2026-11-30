// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@testable import StateUI

final class SplitDockingTests: XCTestCase {
    enum File: SplitItem { case first, second, third, fourth }

    func testReorderingSiblingsRetainsTheirParentAndTheirSizedSlots() throws {
        var layout = SplitLayout<File>(.columns(.group([.first]).size(.fixed(100)), .group([.second]).size(.proportional(4))))
        let region = try XCTUnwrap(layout.regions.first)
        let groups = layout.groups(in: region)
        let root = try XCTUnwrap(layout.roots[region])
        let sizes = layout.sizes
        try layout.move(.node(groups[0]), to: .edge(of: groups[1], .end))
        XCTAssertEqual(layout.tree(in: region), .branch(root, .horizontal, [.group(groups[1]), .group(groups[0])]))
        XCTAssertEqual(layout.sizes, sizes)
        let unchanged = layout
        try layout.move(.node(groups[0]), to: .edge(of: groups[1], .end))
        XCTAssertEqual(layout, unchanged)
    }

    func testANewSlotBetweenTwoSharesReceivesAQuarterFromEach() throws {
        var layout = SplitLayout<File>(.columns(.group([.first]).size(.proportional(4)), .group([.second]).size(.proportional(8))))
        let region = try XCTUnwrap(layout.regions.first)
        let groups = layout.groups(in: region)
        let root = try XCTUnwrap(layout.roots[region])
        let tab = try layout.open(.third, at: .between(split: root, first: groups[0], second: groups[1]))
        let added = try XCTUnwrap(layout.group(of: tab))
        XCTAssertEqual(layout.groups(in: region), [groups[0], added, groups[1]])
        XCTAssertEqual([groups[0], added, groups[1]].compactMap { layout.sizes[$0]?.length }, [.proportional(3), .proportional(3), .proportional(6)])
    }

    func testSplittingTheSmallestShareNeverChangesItIntoAFullShare() throws {
        let weight = Double.leastNonzeroMagnitude
        var layout = SplitLayout<File>(.columns(.group([.first]).size(.proportional(weight)), .group([.second])))
        let region = try XCTUnwrap(layout.regions.first)
        let group = try XCTUnwrap(layout.groups(in: region).first)
        let tab = try layout.open(.third, at: .edge(of: group, .end))
        let added = try XCTUnwrap(layout.group(of: tab))
        XCTAssertEqual(layout.sizes[group]?.length, .proportional(weight))
        XCTAssertEqual(layout.sizes[added]?.length, .proportional(weight))
    }

    func testSplittingAnEqualizedSlotRetainsItsDeclaredAndWorkingShares() throws {
        var layout = SplitLayout<File>(.columns(.group([.first]).size(.proportional(4)), .group([.second])))
        let region = try XCTUnwrap(layout.regions.first)
        let group = try XCTUnwrap(layout.groups(in: region).first)
        try layout.equalize(try XCTUnwrap(layout.roots[region]))
        let tab = try layout.open(.third, at: .edge(of: group, .end))
        let added = try XCTUnwrap(layout.group(of: tab))
        for id in [group, added] {
            XCTAssertEqual(layout.sizes[id]?.length, .proportional(2))
            XCTAssertEqual(layout.sizes[id]?.adjusted, .proportional(0.5))
        }
    }

    func testSplittingATinyWorkingSharePreservesBothSidesAndAllowsARealZero() throws {
        for weight in [Double.leastNonzeroMagnitude, 0] {
            var layout = SplitLayout<File>(.columns(.group([.first]), .group([.second])))
            let group = try XCTUnwrap(layout.groups(in: layout.regions[0]).first)
            layout.sizes[group]?.adjusted = .proportional(weight)
            let neighbor = try layout.split(group, toward: .end)
            XCTAssertEqual(layout.sizes[group]?.adjusted, .proportional(weight))
            XCTAssertEqual(layout.sizes[neighbor]?.adjusted, .proportional(weight))
        }
    }

    func testAnEndpointPromotedDuringRemovalStillNamesTheInsertionBoundary() throws {
        var layout = SplitLayout<File>(.columns(.rows(.group([.first]), .group([.second])), .group([.third])))
        let region = try XCTUnwrap(layout.regions.first)
        let groups = layout.groups(in: region)
        let root = try XCTUnwrap(layout.roots[region])
        let inner = try XCTUnwrap(layout.parent(of: groups[0]))
        try layout.move(.node(groups[0]), to: .between(split: root, first: inner, second: groups[2]))
        XCTAssertEqual(layout.tree(in: region), .branch(root, .horizontal, [.group(groups[1]), .group(groups[0]), .group(groups[2])]))
    }

    func testMovingTheRegionsOnlyTabToItsOwnBorderLeavesExplicitEmptyPanelsAlone() throws {
        var layout = SplitLayout<File>(.rows(.group([]), .group([.first]), .group([])))
        let region = try XCTUnwrap(layout.regions.first)
        let tab = try XCTUnwrap(layout.openTabs.first?.id)
        let original = layout
        try layout.move(.tab(tab), to: .regionEdge(region, .top))
        XCTAssertEqual(layout, original)
    }

    func testEverySubtreeMoveInASmallTreeKeepsItsContentsAndAccountsForEveryAllocatedSlot() throws {
        let original = SplitLayout<File>(.columns(.rows(.group([.first]), .group([.second, .third])),
                                                  .group([.fourth]), .group([])))
        let region = try XCTUnwrap(original.regions.first)
        let root = try XCTUnwrap(original.roots[region])
        let initial = original.nodeIDs(under: root)
        var targets: [SplitTarget] = [.regionEdge(region, .start), .regionEdge(region, .bottom)]
        for id in initial {
            targets += [.edge(of: id, .end), .edge(of: id, .top)]
            switch original.nodes[id] {
            case .group: targets.append(.group(id))
            case let .branch(_, children):
                for (first, second) in zip(children, children.dropFirst()) {
                    targets.append(.between(split: id, first: first, second: second))
                }
            case nil: XCTFail("Declared node is missing")
            }
        }
        for source in initial {
            for target in targets {
                var layout = original
                do {
                    try layout.move(.node(source), to: target)
                    let tree = layout.nodeIDs(under: try XCTUnwrap(layout.roots[region]))
                    XCTAssertEqual(tree.count, Set(tree).count)
                    XCTAssertEqual(Set(tree), Set(layout.nodes.keys))
                    XCTAssertEqual(Set(tree).union(layout.skeleton.keys), Set(layout.sizes.keys))
                    let tabs = layout.groups(in: region).flatMap { layout.tabs(in: $0).map(\.id) }
                    XCTAssertEqual(tabs.count, original.tabOrder.count)
                    XCTAssertEqual(Set(tabs), Set(original.tabOrder))
                    if case .branch = original.nodes[source] {
                        for held in original.nodeIDs(under: source) { XCTAssertEqual(layout.nodes[held], original.nodes[held]) }
                    }
                } catch is SplitEditError {
                    XCTAssertEqual(layout, original)
                }
            }
        }
    }
}
