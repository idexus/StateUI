// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUI
import XCTest

@MainActor
final class SplitLayoutTests: XCTestCase {
    private typealias F = SplitLayoutFixture
    private enum File: SplitItem { case readme, todo }
    private enum Pane: String, SplitItem, Codable { case files, readme, log }

    /// The files beside the editor over the log, the files declared three times as wide.
    /// What an application keeps of `layout`: its coded form.
    private static func kept(_ layout: SplitLayout<Pane>) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(layout)
    }

    private static func panes() -> SplitLayout<Pane> {
        SplitLayout(regions: .columns(
            .region("files", title: "Files", accepting: .content, content: .group([.files])).size(.proportional(3)),
            .rows(
                .region("editor", title: "Editor", accepting: .content, content: .group([.readme])),
                .region("log", title: "Log", accepting: .content, content: .group([.log]))
            )
        ))
    }

    func testTheRegionTreeNamesTheRegionsShownAndTheBranchesBetweenThem() throws {
        let layout = Self.panes()
        let files = try XCTUnwrap(layout.region(named: "files")), editor = try XCTUnwrap(layout.region(named: "editor"))
        let log = try XCTUnwrap(layout.region(named: "log"))
        guard case let .branch(outer, _, children) = layout.regionTree, children.count == 2,
              case let .branch(inner, _, _) = children[1] else { return XCTFail("\(layout.regionTree)") }
        XCTAssertEqual(layout.regionTree, .branch(outer, .horizontal, [
            .region(files), .branch(inner, .vertical, [.region(editor), .region(log)]),
        ]))
        let single = SplitLayout<File>(.rows(.group([.readme]), .group([.todo])))
        XCTAssertEqual(single.regionTree, .region(single.regions[0]), "one region, no branch around it")
    }

    func testTheSizeVerbsTakeABranchBetweenRegions() throws {
        var layout = Self.panes()
        guard case let .branch(outer, _, _) = layout.regionTree else { return XCTFail("\(layout.regionTree)") }
        let revision = layout.revision, declared = try Self.kept(layout)
        try layout.equalize(outer)
        XCTAssertEqual(layout.revision, revision + 1)
        XCTAssertNotEqual(try Self.kept(layout), declared, "the files' three shares made one, kept")
        try layout.resetSize(outer)
        XCTAssertEqual(layout.revision, revision + 2)
        XCTAssertEqual(try Self.kept(layout), declared, "the declaration again")
        try layout.resetSize(outer)
        XCTAssertEqual(layout.revision, revision + 2, "nothing left to reset")
    }

    /// A branch between regions holds no group and no tab: every other verb refuses it and changes nothing, and
    /// every read answers nothing of it.
    func testEveryOtherVerbRefusesABranchBetweenRegions() throws {
        let layout = Self.panes()
        guard case let .branch(outer, _, children) = layout.regionTree, children.count == 2,
              case let .branch(inner, _, _) = children[1] else { return XCTFail("\(layout.regionTree)") }
        let editor = try XCTUnwrap(layout.region(named: "editor"))
        let group = layout.groups(in: editor)[0], tab = layout.tabs(in: group)[0].id
        for branch in [outer, inner] {
            let edits: [(String, (inout SplitLayout<Pane>) throws -> Void)] = [
                ("close it", { try $0.close(.node(branch)) }),
                ("move it into a group", { try $0.move(.node(branch), to: .group(group)) }),
                ("move it to a region's edge", { try $0.move(.node(branch), to: .regionEdge(editor, .end)) }),
                ("move a tab into it", { try $0.move(.tab(tab), to: .group(branch)) }),
                ("move a tab beside it", { try $0.move(.tab(tab), to: .edge(of: branch, .end)) }),
                ("move a tab between its children", { try $0.move(.tab(tab), to: .between(split: branch, first: inner, second: inner)) }),
                ("open in it", { try $0.open(.readme, at: .group(branch)) }),
                ("open beside it", { try $0.open(.readme, at: .edge(of: branch, .start)) }),
                ("split it", { try $0.split(branch, toward: .end) }),
                ("activate it", { try $0.activate(branch) }),
                ("maximize it", { try $0.maximize(branch) }),
                ("restore it", { try $0.restore(branch) }),
            ]
            for (name, edit) in edits {
                var edited = layout
                XCTAssertThrowsError(try edit(&edited), name)
                XCTAssertEqual(edited, layout, name)
            }
            XCTAssertEqual(layout.tabs(in: branch).map(\.id), [])
            XCTAssertNil(layout.selected(in: branch))
            XCTAssertFalse(layout.isMaximized(branch))
        }
    }

    func testHomogeneousAndNamedPresetsMaterializeIndependentIdentitiesInOrder() throws {
        let plain = SplitLayout<File>(.rows(.group([.readme, .readme]), .group([.todo])))
        let region = try XCTUnwrap(plain.regions.first)
        XCTAssertEqual(plain.regions.count, 1)
        let groups = plain.groups(in: region)
        XCTAssertEqual(groups.count, 2)
        let root = try F.branch(plain.tree(in: region))
        XCTAssertEqual(plain.tree(in: region), .branch(root.id, .vertical, groups.map(SplitTreeView.group)))
        let openings = plain.tabs(in: groups[0])
        XCTAssertEqual(openings.map(\.item), [.readme, .readme])
        XCTAssertNotEqual(openings[0].id, openings[1].id)
        XCTAssertEqual(plain.selected(in: groups[0]), openings[0].id)

        let named = F.studio()
        let names = ["docs", "bottom", "side"]
        XCTAssertEqual(named.regions, names.compactMap { named.region(named: $0) })
        XCTAssertEqual(Set(named.regions).count, 3)
        XCTAssertNil(named.region(named: "other"))
        XCTAssertEqual(named.openTabs.map(\.item), [.document(1), .document(2), .tool(1), .tool(2), .tool(3)])
    }

    func testOpeningTheSameDocumentCreatesAnIndependentTab() throws {
        var layout = F.documents(.group([.document(7)]))
        let group = try XCTUnwrap(layout.groups(in: layout.regions[0]).first)
        let first = try XCTUnwrap(layout.selected(in: group))
        let original = layout
        let next = try layout.open(.document(7), at: .group(group))
        XCTAssertNotEqual(first, next)
        XCTAssertEqual(layout.tabs(in: group).map(\.id), [first, next])
        XCTAssertEqual(layout.selected(in: group), next)
        XCTAssertEqual(layout.revision, original.revision + 1)
        XCTAssertEqual(original.tabs(in: group).map(\.id), [first])
        try layout.close(.tab(next))
        let third = try layout.open(.document(7), at: .group(group))
        XCTAssertNotEqual(third, next)
    }

    func testSelectActivatesItsGroupAndTheOtherDomainKeepsItsOwnActiveGroup() throws {
        var layout = F.studio()
        let docs = layout.groups(in: layout.regions[0])[0]
        let bottom = layout.groups(in: layout.regions[1])[0]
        let side = layout.groups(in: layout.regions[2])[0]
        let otherEditor = try layout.split(docs, toward: .end)
        XCTAssertNil(layout.selected(in: otherEditor))
        XCTAssertEqual(layout.activeGroup(for: .document), otherEditor)
        try layout.activate(side)
        XCTAssertEqual(layout.activeGroup(for: .tool), side)
        let originalSelection = try XCTUnwrap(layout.selected(in: docs))
        try layout.select(originalSelection)
        XCTAssertEqual(layout.activeGroup(for: .document), docs)
        XCTAssertEqual(layout.activeGroup(for: .tool), side)
        let same = layout
        try layout.select(originalSelection)
        XCTAssertEqual(layout, same)
        try layout.activate(bottom)
        XCTAssertEqual(layout.activeGroup(for: .document), docs)
        let atTools = layout.revision
        try layout.select(originalSelection)
        XCTAssertEqual(layout.revision, atTools + 1, "selecting the existing document brings its group back into focus")
        XCTAssertEqual(layout.activeGroup(for: .tool), bottom)
        try layout.select(originalSelection)
        XCTAssertEqual(layout.revision, atTools + 1)
    }

    func testClosingChoosesASuccessorAndLeavesAnAddressableEmptyGroup() throws {
        var layout = F.documents(.columns(.group([.document(1)]), .group([.document(2), .document(3), .document(4)])))
        let region = layout.regions[0]
        let groups = layout.groups(in: region)
        let tabs = layout.tabs(in: groups[1]).map(\.id)
        try layout.select(tabs[1])
        try layout.close(.tab(tabs[1]))
        XCTAssertEqual(layout.selected(in: groups[1]), tabs[2])
        try layout.close(.tab(tabs[2]))
        XCTAssertEqual(layout.selected(in: groups[1]), tabs[0])
        try layout.close(.node(groups[1]))
        XCTAssertEqual(layout.tree(in: region), .group(groups[0]))
        XCTAssertEqual(layout.activeGroup(for: .document), groups[0])
        try layout.close(.node(groups[0]))
        let remaining = layout.groups(in: region)
        XCTAssertEqual(remaining.count, 1)
        let empty = try XCTUnwrap(remaining.first)
        XCTAssertTrue(layout.openTabs.isEmpty)
        XCTAssertTrue(layout.tabs(in: empty).isEmpty)
        XCTAssertNil(layout.selected(in: empty))
        XCTAssertEqual(layout.activeGroup(for: .document), empty)
        let newTab = try layout.open(.document(5), at: .group(empty))
        XCTAssertEqual(layout.selected(in: empty), newTab)
    }

    func testExplicitEmptyGroupSurvivesUnrelatedEditsAndMayOnlyMoveWithinItsDomain() throws {
        var layout = F.studio()
        let docs = layout.groups(in: layout.regions[0])[0]
        let bottom = layout.groups(in: layout.regions[1])[0]
        let side = layout.groups(in: layout.regions[2])[0]
        let empty = try layout.split(bottom, toward: .top)
        _ = try layout.open(.document(3), at: .group(docs))
        XCTAssertEqual(layout.groups(in: layout.regions[1]), [empty, bottom])
        let before = layout
        XCTAssertThrowsError(try layout.move(.node(empty), to: .edge(of: docs, .end))) {
            XCTAssertEqual($0 as? SplitEditError, .incompatibleDomain)
        }
        XCTAssertEqual(layout, before)
        try layout.move(.node(empty), to: .edge(of: side, .end))
        XCTAssertEqual(layout.groups(in: layout.regions[1]), [bottom])
        XCTAssertEqual(layout.groups(in: layout.regions[2]), [side, empty])
        XCTAssertTrue(layout.tabs(in: empty).isEmpty)
        XCTAssertEqual(layout.activeGroup(for: .tool), empty)
    }
}
