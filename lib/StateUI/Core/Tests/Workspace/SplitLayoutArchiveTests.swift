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
    /// region a newer declaration brings, holding `todo`, and `tools` is the length the tools are declared at.
    private static func studio(notes: Bool = false, tools length: GridLength = .automatic) -> Layout {
        let editors = SplitArrangement<Note.Kind>.region(
            "editors", title: "Editors", accepting: .document,
            content: .group(notes ? ["readme"] : ["readme", "todo"]))
        let tools = SplitArrangement<Note.Kind>.region(
            "tools", title: "Tools", accepting: .tool, content: .group(["files", "tasks", "alerts", "clock"]))
            .size(length, minimum: 120, maximum: 300)
        let landscape: SplitArrangement<Note.Kind> = notes
            ? .columns(editors, tools, .region("notes", title: "Notes", accepting: .document,
                                               content: .group(["todo"])))
            : .columns(editors, tools)
        return Layout(openings: openings, landscape: landscape, portrait: .rows(
            .region("editors", title: "Editors", accepting: .document, content: .group(["readme"])),
            .region("tools", title: "Tools", accepting: .tool, content: .group(["tasks"]))))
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

    /// The skeleton node standing for the region named `key`.
    private func regionNode(_ key: String, in layout: Layout) throws -> SplitNodeID {
        let region = try XCTUnwrap(layout.region(named: key))
        return try XCTUnwrap(layout.skeleton.first { $0.value == .region(region) }?.key)
    }

    /// The editors and the tools beside a region a newer declaration puts before them both.
    private static func withNotesFirst() -> Layout {
        let notes = SplitArrangement<Note.Kind>.region(
            "notes", title: "Notes", accepting: .document, content: .group(["todo"]))
        let editors = SplitArrangement<Note.Kind>.region(
            "editors", title: "Editors", accepting: .document, content: .group(["readme"]))
        let tools = SplitArrangement<Note.Kind>.region(
            "tools", title: "Tools", accepting: .tool, content: .group(["files", "tasks", "alerts", "clock"]))
            .size(.automatic, minimum: 120, maximum: 300)
        return Layout(openings: openings, landscape: .columns(notes, editors, tools), portrait: .rows(
            .region("editors", title: "Editors", accepting: .document, content: .group(["readme"])),
            .region("tools", title: "Tools", accepting: .tool, content: .group(["tasks"]))))
    }

    /// An archive a later edit could not stand on is refused whole: a branch's child keeping no size, a last number
    /// past which no layout could give another; one that fits leaves every edit standing.
    func testAnArchiveALaterEditCouldNotStandOnIsRefused() throws {
        var layout = Self.studio()
        let documents = layout.groups(in: try XCTUnwrap(layout.region(named: "editors")))[0]
        _ = try layout.split(documents, toward: .end)
        let kept = layout.archive()
        var unsized = kept
        let index = try XCTUnwrap(unsized.arrangements.firstIndex { $0.variant == "landscape" })
        let child = try XCTUnwrap(unsized.arrangements[index].nodes.first { $0.children != nil }?.children?.first)
        let at = try XCTUnwrap(unsized.arrangements[index].nodes.firstIndex { $0.id == child })
        unsized.arrangements[index].nodes[at].size = nil
        var fresh = Self.studio()
        XCTAssertThrowsError(try fresh.unarchive(unsized), "a branch's child keeping no size")
        var lastTab = kept
        lastTab.lastTab = .max
        XCTAssertThrowsError(try fresh.unarchive(lastTab), "no tab number past the last")
        var lastNode = kept
        lastNode.lastNode = .max
        XCTAssertThrowsError(try fresh.unarchive(lastNode), "no node number past the last")
        try fresh.unarchive(kept)
        let branch = try XCTUnwrap(fresh.nodes.first { if case .branch = $0.value { true } else { false } }?.key)
        XCTAssertNoThrow(try fresh.equalize(branch), "an edit stands on what fits")
        XCTAssertNoThrow(try fresh.open(.document(40), at: .group(documents)), "and a new opening")
    }

    /// Restoring takes the regions back as they were kept: a divider between regions moved since stands as kept, and
    /// the share a branch of regions leaves unused comes back.
    func testRestoringTakesTheRegionsBackAsKept() throws {
        var layout = Self.studio()
        let kept = layout.archive()
        let tools = try regionNode("tools", in: layout)
        layout.sizes[tools]?.adjusted = .fixed(250)
        try layout.unarchive(kept)
        XCTAssertNil(layout.sizes[tools]?.adjusted, "a divider between regions moved since stands as kept")

        var slackened = Self.studio()
        slackened.slack[slackened.skeletonRoot] = 0.5
        var fresh = Self.studio()
        try fresh.unarchive(slackened.archive())
        XCTAssertEqual(fresh.slack[fresh.skeletonRoot], 0.5, "the share a branch of regions leaves unused")
    }

    /// A kept region size lands on its own region in a newer declaration, whatever region stands before it now.
    func testAKeptRegionSizeLandsOnItsOwnRegion() throws {
        var layout = Self.studio()
        layout.sizes[try regionNode("tools", in: layout)]?.adjusted = .fixed(250)
        var newer = Self.withNotesFirst()
        try newer.unarchive(layout.archive())
        XCTAssertEqual(newer.sizes[try regionNode("tools", in: newer)]?.adjusted, .fixed(250), "on the tools")
        XCTAssertNil(newer.sizes[try regionNode("editors", in: newer)]?.adjusted, "not on what stands at its old place")
    }

    /// An opening kept unplaced takes no region of another domain under a newer declaration naming its key there:
    /// the archive is refused whole.
    func testAnOpeningKeptUnplacedTakesNoRegionOfAnotherDomain() throws {
        var layout = Self.studio()
        try layout.unplace(try tab(.tool(1), in: layout))
        let kept = layout.archive()
        let notes = SplitArrangement<Note.Kind>.region(
            "notes", title: "Notes", accepting: .document, content: .group(["files"]))
        let editors = SplitArrangement<Note.Kind>.region(
            "editors", title: "Editors", accepting: .document, content: .group(["readme", "todo"]))
        let tools = SplitArrangement<Note.Kind>.region(
            "tools", title: "Tools", accepting: .tool, content: .group(["tasks", "alerts", "clock"]))
        var newer = Layout(openings: Self.openings.filter { $0.key != "files" } + [.init("files", .document(30))],
                           landscape: .columns(editors, tools, notes), portrait: .rows(editors, tools))
        let before = newer
        XCTAssertThrowsError(try newer.unarchive(kept))
        XCTAssertEqual(newer, before, "nothing installed")
    }

    /// A size kept is read by the rule a live one is: a share adjusted to nothing comes back; a share over a fixed
    /// length, which no divider records, does not.
    func testASizeKeptIsReadByTheRuleALiveOneIs() {
        let nothing = SplitSize(kind: "proportional", value: 1, minimum: 0, maximum: nil,
                                adjusted: .init(kind: "proportional", value: 0))
        XCTAssertNotNil(SplitLayoutSize(archived: nothing), "a share adjusted to nothing")
        let shareOverFixed = SplitSize(kind: "fixed", value: 100, minimum: 0, maximum: nil,
                                       adjusted: .init(kind: "proportional", value: 1))
        XCTAssertNil(SplitLayoutSize(archived: shareOverFixed), "a share over a fixed length")
    }

    /// Every layout edits make comes back from its archive: an edit nesting past the deepest an archive keeps - a
    /// split, an opening, a move or a bookmark at the region's edge - is refused whole.
    func testEveryLayoutEditsMakeComesBackFromItsArchive() throws {
        var layout = Self.studio()
        let editors = try XCTUnwrap(layout.region(named: "editors"))
        var group = layout.groups(in: editors)[0]
        var refused = 0
        for step in 0..<80 {
            do { group = try layout.split(group, toward: step.isMultiple(of: 2) ? .end : .bottom) } catch { refused += 1 }
        }
        XCTAssertGreaterThan(refused, 0, "a split past the deepest is refused")
        let deepest = layout
        let readme = try tab(.document(17), in: layout)
        let mark = try XCTUnwrap(layout.selection(of: .tab(readme))?.bookmark(mapping: { $0 }))
        XCTAssertThrowsError(try layout.open(.document(40), at: .regionEdge(editors, .start))) {
            XCTAssertEqual($0 as? SplitEditError, .tooDeep)
        }
        XCTAssertThrowsError(try layout.move(.tab(try tab(.document(18), in: layout)), to: .regionEdge(editors, .end)))
        XCTAssertThrowsError(try layout.open(mark, in: editors, resolving: { $0 }))
        XCTAssertEqual(layout, deepest, "each refused whole")
        var fresh = Self.studio()
        XCTAssertNoThrow(try fresh.unarchive(layout.archive()), "and what the edits made comes back")
    }

    /// A region size kept over a length the newer declaration no longer declares stays behind; the share of the
    /// branch around it comes back.
    func testARegionSizeKeptOverAnotherDeclaredLengthStaysBehind() throws {
        var layout = Self.studio()
        layout.sizes[try regionNode("tools", in: layout)]?.adjusted = .fixed(250)
        layout.slack[layout.skeletonRoot] = 0.5
        var newer = Self.studio(tools: .fill)
        try newer.unarchive(layout.archive())
        XCTAssertNil(newer.sizes[try regionNode("tools", in: newer)]?.adjusted, "a length declared otherwise now")
        XCTAssertEqual(newer.slack[newer.skeletonRoot], 0.5, "the branch around it keeps its share")
    }

    /// An archive naming what cannot stand is refused whole: a region size twice, a region keeping a share, an active
    /// group that is a branch or nothing, two last groups of one domain, a number past `Int64.max`. A layout gives
    /// numbers up to `Int64.max`, its archive coming back, and refuses an edit that would give one past it.
    func testAnArchiveNamingWhatCannotStandIsRefused() throws {
        var layout = Self.studio()
        let documents = layout.groups(in: try XCTUnwrap(layout.region(named: "editors")))[0]
        _ = try layout.split(documents, toward: .end)
        layout.sizes[try regionNode("tools", in: layout)]?.adjusted = .fixed(250)
        let kept = layout.archive()
        let at = try XCTUnwrap(kept.arrangements.firstIndex { $0.variant == "landscape" })
        var cases: [(String, SplitLayoutArchive<Note>)] = []
        func with(_ name: String, _ change: (inout SplitLayoutArchive<Note>) -> Void) {
            var archive = kept
            change(&archive)
            cases.append((name, archive))
        }
        with("a region size twice") { $0.arrangements[at].regionSizes += $0.arrangements[at].regionSizes }
        with("a region keeping a share") { $0.arrangements[at].regionSizes[0].slack = 0.2 }
        with("an active group that is a branch") {
            $0.arrangements[at].active = $0.arrangements[at].nodes.first { $0.children != nil }?.id
        }
        with("an active group that is nothing") { $0.arrangements[at].active = SplitNodeID(rawValue: 999) }
        with("two last groups of one domain") {
            $0.arrangements[at].activeGroups = $0.arrangements[at].nodes.filter { $0.tabs != nil }.map(\.id)
        }
        with("a number past Int64.max") { $0.lastTab = UInt64(Int64.max) + 1 }
        for (name, archive) in cases {
            var fresh = Self.studio()
            let before = fresh
            XCTAssertThrowsError(try fresh.unarchive(archive), name)
            XCTAssertEqual(fresh, before, name)
        }
        var last = kept
        last.lastTab = UInt64(Int64.max) - 1
        var fresh = Self.studio()
        try fresh.unarchive(last)
        let editors = fresh.groups(in: try XCTUnwrap(fresh.region(named: "editors")))[0]
        XCTAssertEqual(try fresh.open(.document(40), at: .group(editors)).rawValue, UInt64(Int64.max), "the last number")
        var again = Self.studio()
        XCTAssertNoThrow(try again.unarchive(fresh.archive()), "and the layout given it comes back")
        let full = fresh
        XCTAssertThrowsError(try fresh.open(.document(41), at: .group(editors))) {
            XCTAssertEqual($0 as? SplitEditError, .exhausted)
        }
        XCTAssertEqual(fresh, full, "no number past the last, and nothing changed")
    }

    /// One edit a user or a program could make: an opening, a close, a move, a split, a maximization or a restore,
    /// the other arrangement shown, a divider moved, equalized or reset, a tab selected, a group activated, a tab
    /// placed nowhere. One the layout refuses changes nothing.
    private func edit(_ layout: inout Layout, _ random: inout SplitMix) -> String {
        let groups = layout.allGroups
        guard let group = groups.randomElement(using: &random) else { return "none" }
        let tabs = layout.tabIDs(in: group), tab = tabs.randomElement(using: &random)
        let other = groups.randomElement(using: &random) ?? group
        let branches = (layout.nodes.filter { if case .branch = $0.value { true } else { false } }.map(\.key)
            + layout.skeleton.filter { if case .branch = $0.value { true } else { false } }.map(\.key))
            .sorted { $0.rawValue < $1.rawValue }
        let branch = branches.randomElement(using: &random)
        switch Int.random(in: 0..<14, using: &random) {
        case 0:
            let item: Note = Bool.random(using: &random) ? .document(Int.random(in: 40...90, using: &random)) : .tool(Int.random(in: 40...90, using: &random))
            _ = try? layout.open(item, at: .group(group, before: nil))
            return "open"
        case 1:
            if let tab { try? layout.close(.tab(tab)) }
            return "close a tab"
        case 2:
            try? layout.close(.node(group))
            return "close a panel"
        case 3:
            if let tab { try? layout.move(.tab(tab), to: .group(other, before: nil)) }
            return "move to a panel"
        case 4:
            if let tab { try? layout.move(.tab(tab), to: .edge(of: other, [.start, .end, .top, .bottom].randomElement(using: &random)!)) }
            return "move to an edge"
        case 5:
            _ = try? layout.split(group, toward: Bool.random(using: &random) ? .end : .bottom)
            return "split"
        case 6:
            try? layout.maximize(tab.map { _ in group } ?? group)
            return "maximize"
        case 7:
            try? layout.restore(group)
            return "restore"
        case 8:
            layout.show(layout.variant == .landscape ? .portrait : .landscape)
            return "turn"
        case 9:
            guard let branch, let (_, children) = layout.branch(branch) else { return "no branch" }
            let sizes = children.compactMap { child -> SplitNodeAdjustment? in
                guard let declared = layout.sizes[child]?.length else { return nil }
                switch declared {
                case .automatic: return SplitNodeAdjustment(node: child, declared: declared, value: .fixed(Double(Int.random(in: 0...400, using: &random))))
                case .proportional: return SplitNodeAdjustment(node: child, declared: declared, value: .proportional(Double(Int.random(in: 0...30, using: &random)) / 10))
                case .fixed: return nil
                }
            }
            try? layout.adjust(SplitBranchAdjustment(branch: branch, children: children, sizes: sizes,
                                                     slackWeight: Double(Int.random(in: 0...3, using: &random)) / 2))
            return "adjust"
        case 10:
            if let branch { try? layout.equalize(branch) }
            return "equalize"
        case 11:
            if let branch { try? layout.resetSize(branch) }
            return "reset"
        case 12:
            if let tab { try? layout.select(tab) }
            try? layout.activate(other)
            return "select and activate"
        default:
            if let tab { try? layout.unplace(tab) }
            return "place nowhere"
        }
    }

    /// Every layout the edits make comes back from its archive as itself, after every edit: its own archive is never
    /// refused, and a layout restored from it keeps that same archive.
    func testEveryLayoutTheEditsMakeComesBackAsItself() throws {
        var random = SplitMix(seed: 0x4152_4348)
        var written: UInt64 = 0
        for round in 0..<40 {
            var layout = Self.studio()
            defer { written += layout.revision }
            var done: [String] = []
            for _ in 0..<Int.random(in: 1...24, using: &random) {
                done.append(edit(&layout, &random))
                let kept = layout.archive()
                var fresh = Self.studio()
                XCTAssertNoThrow(try fresh.unarchive(kept), "round \(round) after \(done)")
                XCTAssertEqual(fresh.archive(), kept, "round \(round) after \(done)")
            }
        }
        XCTAssertGreaterThan(written, 150, "the rounds edited")
    }

    /// The regions' tree is its arrangement's: no edit changes it, a turn shows the other one's, and an archive comes
    /// back onto the same. Its regions are `regions` in their order; its branches are no region's own, and
    /// `resetSize(_:)` takes each.
    func testEveryEditKeepsEachArrangementsRegionTree() throws {
        func regions(_ tree: SplitRegionTreeView) -> [SplitRegionID] {
            switch tree {
            case .region(let region): [region]
            case let .branch(_, _, children): children.flatMap(regions)
            }
        }
        func branches(_ tree: SplitRegionTreeView) -> [SplitNodeID] {
            guard case let .branch(id, _, children) = tree else { return [] }
            return [id] + children.flatMap(branches)
        }
        func nodes(_ tree: SplitTreeView) -> [SplitNodeID] {
            switch tree {
            case .group(let id): [id]
            case let .branch(id, _, children): [id] + children.flatMap(nodes)
            }
        }
        let declared = Self.studio(notes: true)
        var turned = declared
        turned.show(.portrait)
        let trees = [SplitVariant.landscape: declared.regionTree, .portrait: turned.regionTree]
        XCTAssertNotEqual(trees[.landscape], trees[.portrait])
        var random = SplitMix(seed: 0x5245_4754)
        for round in 0..<30 {
            var layout = declared
            var done: [String] = []
            for _ in 0..<Int.random(in: 1...24, using: &random) {
                done.append(edit(&layout, &random))
                let tree = layout.regionTree, context = "round \(round) after \(done)"
                XCTAssertEqual(tree, trees[layout.variant], context)
                XCTAssertEqual(regions(tree), layout.regions, context)
                let inRegions = Set(layout.regions.compactMap(layout.tree(in:)).flatMap(nodes))
                for branch in branches(tree) {
                    XCTAssertFalse(inRegions.contains(branch), context)
                    var reset = layout
                    XCTAssertNoThrow(try reset.resetSize(branch), context)
                }
                var fresh = declared
                try fresh.unarchive(layout.archive())
                XCTAssertEqual(fresh.regionTree, trees[fresh.variant], context)
            }
        }
    }

    /// Restoring keeps the group last active in every domain, not the first of a domain the user had left.
    func testRestoringKeepsTheLastActiveGroupOfEveryDomain() throws {
        var layout = Self.studio()
        let editors = try XCTUnwrap(layout.region(named: "editors"))
        let second = try layout.split(layout.groups(in: editors)[0], toward: .end)
        let todo = try tab(.document(18), in: layout)
        try layout.move(.tab(todo), to: .group(second))
        try layout.select(try tab(.tool(5), in: layout))
        XCTAssertEqual(layout.tabIDs(in: try XCTUnwrap(layout.activeGroup(for: .document))), [todo])
        var fresh = Self.studio()
        try fresh.unarchive(layout.archive())
        XCTAssertEqual(fresh.tabIDs(in: try XCTUnwrap(fresh.activeGroup(for: .document))), [todo],
                       "the documents' last active group")
    }
}
