// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// An item a workspace can archive.
private enum Note: SplitItem, Codable, Hashable {
    case document(Int), tool(Int)

    var splitDomain: Kind {
        switch self {
        case .document: .document
        case .tool: .tool
        }
    }

    enum Kind: Hashable { case document, tool }
}

@MainActor
final class SplitLayoutArchiveTests: XCTestCase {
    private typealias Layout = SplitLayout<Note>

    private static let openings: [SplitInitialTab<Note>] = [
        .init("readme", .document(17)), .init("todo", .document(18)), .init("files", .tool(1)), .init("tasks", .tool(5)),
        .init("alerts", .tool(6)), .init("clock", .tool(4)),
    ]

    /// Documents beside tools across a wide room, the documents over the tools down a tall one; `notes` adds a
    /// region a newer declaration brings, holding `todo`.
    private static func studio(notes: Bool = false) -> Layout {
        let editors = SplitArrangement<Note.Kind>.region(
            "editors", title: "Editors", accepting: .document,
            content: .group("documents", tabs: notes ? ["readme"] : ["readme", "todo"]))
        let tools = SplitArrangement<Note.Kind>.region(
            "tools", title: "Tools", accepting: .tool, content: .group("tools", tabs: ["files", "tasks", "alerts", "clock"]))
            .size(.automatic, minimum: 120, maximum: 300)
        let landscape: SplitArrangement<Note.Kind> = notes
            ? .columns(editors, tools, .region("notes", title: "Notes", accepting: .document,
                                               content: .group("notes", tabs: ["todo"])))
            : .columns(editors, tools)
        return Layout(openings: openings, landscape: landscape, portrait: .rows(
            .region("editors", title: "Editors", accepting: .document, content: .group("documents", tabs: ["readme"])),
            .region("tools", title: "Tools", accepting: .tool, content: .group("tools", tabs: ["tasks"]))))
    }

    private func tab(_ item: Note, in layout: Layout) throws -> SplitTabID {
        try XCTUnwrap(layout.openTabs.first { $0.item == item }?.id)
    }

    /// What a reader sees of an arrangement: each region's groups, each group's tabs and the one it shows.
    private func seen(_ layout: Layout) -> [[String]] {
        layout.regions.map { region in
            layout.groups(in: region).map { group in
                layout.tabs(in: group).map { "\($0.id.rawValue)\(layout.selected(in: group) == $0.id ? "*" : "")" }
                    .joined(separator: ",")
            }
        }
    }

    func testAnArchiveBringsBackBothArrangementsOntoTheirDeclaration() throws {
        var layout = Self.studio()
        let tasks = try tab(.tool(5), in: layout), alerts = try tab(.tool(6), in: layout)
        let tools = try XCTUnwrap(layout.region(named: "tools"))
        try layout.move(.tab(tasks), to: .edge(of: layout.groups(in: tools)[0], .bottom))
        try layout.select(alerts)
        _ = try layout.open(.document(19), at: .group(layout.groups(in: try XCTUnwrap(layout.region(named: "editors")))[0]))
        try layout.maximize(alerts)
        layout.show(.portrait)
        let clock = try tab(.tool(4), in: layout)
        try layout.move(.tab(clock), to: .group(layout.groups(in: try XCTUnwrap(layout.region(named: "tools")))[0]))
        layout.show(.landscape)

        // What the user's hand made of the sizes: a slot between regions, a slot within a region's groups.
        let toolsBranch = try XCTUnwrap(layout.nodes.first { if case .branch = $0.value { true } else { false } }?.key)
        let regionSlot = try XCTUnwrap(layout.skeleton.first { if case .region(tools) = $0.value { true } else { false } }?.key)
        layout.sizes[regionSlot]?.adjusted = .fixed(222)
        layout.sizes[layout.nodes.keys.first { if case .group = layout.nodes[$0] { layout.region(of: $0) == tools } else { false } }!]?.adjusted = .proportional(2)
        layout.slack[toolsBranch] = 0.5
        layout.scopes.insert(toolsBranch)

        let kept = layout.archive()
        XCTAssertEqual(kept.arrangements.map(\.variant), ["landscape", "portrait"])
        var unarchived = Self.studio()
        let revision = unarchived.revision
        try unarchived.unarchive(kept)

        XCTAssertEqual(unarchived.revision, revision + 1, "one write")
        XCTAssertEqual(unarchived.openTabs.map(\.id), layout.openTabs.map(\.id), "the same openings, by the same numbers")
        XCTAssertEqual(unarchived.openTabs.map(\.item), layout.openTabs.map(\.item))
        XCTAssertEqual(seen(unarchived), seen(layout), "the wide arrangement")
        XCTAssertTrue(unarchived.maximized.isEmpty, "a maximization is this session's")
        XCTAssertEqual(unarchived.sizes, layout.sizes, "every slot as the hand left it")
        XCTAssertEqual(unarchived.slack, layout.slack)
        XCTAssertEqual(unarchived.scopes, layout.scopes, "a branch marked a maximization scope stays marked")
        unarchived.show(.portrait)
        layout.show(.portrait)
        XCTAssertEqual(seen(unarchived), seen(layout), "and the tall one")
        XCTAssertEqual(unarchived.archive().openings, kept.openings)
    }

    func testAnArchiveThatDoesNotFitChangesNothing() throws {
        let layout = Self.studio()
        let good = layout.archive()
        let readme = try tab(.document(17), in: layout), files = try tab(.tool(1), in: layout)
        var cases: [(String, SplitLayoutArchive<Note>)] = []
        func spoiled(_ name: String, _ change: (inout SplitLayoutArchive<Note>) -> Void) {
            var archive = good
            change(&archive)
            cases.append((name, archive))
        }
        func landscape(_ change: @escaping (inout SplitLayoutArchive<Note>.Arrangement) -> Void) -> (inout SplitLayoutArchive<Note>) -> Void {
            { archive in
                if let index = archive.arrangements.firstIndex(where: { $0.variant == "landscape" }) { change(&archive.arrangements[index]) }
            }
        }
        spoiled("another version") { $0.version = 2 }
        spoiled("an opening twice") { $0.openings.append($0.openings[0]) }
        spoiled("a key twice") { $0.openings[1].key = $0.openings[0].key }
        spoiled("a closed key still open") { $0.closedKeys = ["readme"] }
        spoiled("a third arrangement") { $0.arrangements.append($0.arrangements[0]) }
        spoiled("an unknown region", landscape { $0.regions[0].key = "gone" })
        spoiled("a tab of nothing", landscape { arrangement in
            if let group = arrangement.nodes.firstIndex(where: { $0.tabs?.contains(readme) == true }) {
                arrangement.nodes[group].tabs?.append(SplitTabID(rawValue: 999))
            }
        })
        spoiled("a tab in two groups", landscape { arrangement in
            if let group = arrangement.nodes.firstIndex(where: { $0.tabs?.contains(files) == true }) {
                arrangement.nodes[group].tabs?.append(files)
            }
        })
        spoiled("a tool among the documents", landscape { arrangement in
            if let group = arrangement.nodes.firstIndex(where: { $0.tabs?.contains(readme) == true }) {
                arrangement.nodes[group].tabs?.append(files)
            }
        })
        spoiled("a selection it does not hold", landscape { arrangement in
            if let group = arrangement.nodes.firstIndex(where: { $0.tabs?.contains(readme) == true }) {
                arrangement.nodes[group].selected = files
            }
        })
        spoiled("a root of nothing", landscape { $0.regions[0].root = SplitNodeID(rawValue: 999) })
        spoiled("a group no region holds", landscape { arrangement in
            arrangement.nodes.append(.init(id: SplitNodeID(rawValue: 998), tabs: [], selected: nil, axis: nil, children: nil, size: nil))
        })
        spoiled("a length that is none", landscape { arrangement in
            if let index = arrangement.nodes.indices.first {
                arrangement.nodes[index].size = .init(kind: "fixed", value: -.infinity, minimum: 0, maximum: nil, adjusted: nil)
            }
        })
        spoiled("a branch of one", landscape { arrangement in
            let root = arrangement.regions[0].root
            arrangement.nodes.append(.init(id: SplitNodeID(rawValue: 997), tabs: nil, selected: nil, axis: "vertical",
                                           children: [root], size: nil))
            arrangement.regions[0].root = SplitNodeID(rawValue: 997)
        })
        spoiled("a branch holding itself", landscape { arrangement in
            let root = arrangement.regions[0].root
            arrangement.nodes.append(.init(id: SplitNodeID(rawValue: 996), tabs: nil, selected: nil, axis: "vertical",
                                           children: [root, SplitNodeID(rawValue: 996)], size: nil))
            arrangement.regions[0].root = SplitNodeID(rawValue: 996)
        })
        XCTAssertEqual(cases.count, 15)
        for (name, archive) in cases {
            var copy = layout
            XCTAssertThrowsError(try copy.unarchive(archive), name) {
                XCTAssertEqual($0 as? SplitEditError, .invalidArchive, name)
            }
            XCTAssertEqual(copy, layout, "\(name): the layout stays as it was")
        }
    }

    func testAnUnarchivedLayoutNeverGivesANumberItGaveBefore() throws {
        var layout = Self.studio()
        let editors = try XCTUnwrap(layout.region(named: "editors"))
        let opened = try layout.open(.document(30), at: .group(layout.groups(in: editors)[0]))
        try layout.close(.tab(opened))
        let split = try layout.split(layout.groups(in: editors)[0], toward: .end)
        try layout.close(.node(split))
        var unarchived = Self.studio()
        try unarchived.unarchive(layout.archive())
        let again = try unarchived.open(.document(31), at: .group(unarchived.groups(in: editors)[0]))
        XCTAssertGreaterThan(again.rawValue, opened.rawValue, "a tab number once given stays given")
        let group = try unarchived.split(unarchived.groups(in: editors)[0], toward: .end)
        XCTAssertGreaterThan(group.rawValue, split.rawValue, "and a group number")
    }

    func testAnOpeningClosedStaysClosedUnderANewerDeclarationNamingIt() throws {
        var layout = Self.studio()
        try layout.close(.tab(try tab(.document(18), in: layout)))
        let kept = layout.archive()
        XCTAssertEqual(kept.closedKeys, ["todo"])

        var newer = Self.studio(notes: true)
        try newer.unarchive(kept)
        XCTAssertEqual(newer.openTabs.count, 5, "the closed note does not open again")
        XCTAssertFalse(newer.openTabs.contains { $0.item == .document(18) })
        let notes = try XCTUnwrap(newer.region(named: "notes"))
        XCTAssertEqual(newer.groups(in: notes).flatMap { newer.tabs(in: $0) }.count, 0, "the new region stands empty")
        XCTAssertEqual(newer.archive().closedKeys, ["todo"], "and stays closed in the next archive")
    }

    func testTheArrangementShownIsNoPartOfAnArchive() throws {
        var layout = Self.studio()
        let wide = layout.archive()
        layout.show(.portrait)
        XCTAssertEqual(layout.archive(), wide, "showing the other arrangement edits nothing kept")
        var unarchived = Self.studio()
        unarchived.show(.portrait)
        try unarchived.unarchive(wide)
        XCTAssertEqual(unarchived.variant, .portrait, "a unarchived layout shows what its room asks for")
    }

    /// Which layout a value is reaches nothing outside it: two layouts declared alike are two layouts, yet equal, and
    /// keep the same archive, the same bookmark and the same arrangement in the patch.
    func testWhichLayoutAValueIsReachesNoArchiveBookmarkOrPatch() throws {
        let first = Self.studio(notes: true), second = Self.studio(notes: true)
        XCTAssertNotEqual(first.instance.number, second.instance.number, "two layouts")
        XCTAssertEqual(first, second, "equal values")
        XCTAssertEqual(first.archive(), second.archive(), "one archive")
        let group = try XCTUnwrap(first.allGroups.first)
        let mark = { (layout: Layout) in layout.selection(of: .node(group))?.bookmark(mapping: { "\($0)" }) }
        XCTAssertEqual(mark(first), mark(second), "one bookmark")
        let arranged = { (layout: Layout) throws -> MemberValue? in
            let shown = ZStack { SplitWorkspace(State(wrappedValue: layout).projectedValue) { tab in SplitTab("\(tab.item)") { Text("") } } }.node
            return try XCTUnwrap(Renders().render(shown).children.first { $0.type == SplitWorkspaceContract.nodeType })
                .properties[.arrangement]
        }
        XCTAssertEqual(try arranged(first), try arranged(second), "one arrangement in the patch")
    }
}
