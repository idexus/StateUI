// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

@MainActor
final class SplitLayoutVariantTests: XCTestCase {
    private typealias F = SplitLayoutFixture

    /// The studio of the plan: eight openings, four groups across and two down.
    private func assigned(_ layout: F.Layout) -> [SplitTabID] {
        layout.allGroups.flatMap { layout.tabs(in: $0).map(\.id) }
    }

    func testOneSetOfOpeningsStandsInTwoArrangements() throws {
        var layout = F.twoArrangements()
        XCTAssertEqual(layout.variant, .landscape)
        XCTAssertEqual(layout.openTabs.count, 8)
        XCTAssertEqual(layout.allGroups.count, 4)
        XCTAssertEqual(assigned(layout).count, 8)
        let wide = Set(layout.nodes.keys).union(layout.skeleton.keys)
        let revision = layout.revision

        XCTAssertTrue(layout.show(.portrait))
        XCTAssertEqual(layout.variant, .portrait)
        XCTAssertEqual(layout.openTabs.count, 8, "the openings are one pool")
        XCTAssertEqual(layout.allGroups.count, 2)
        XCTAssertEqual(assigned(layout).count, 5)
        XCTAssertEqual(layout.regions.count, 2)
        XCTAssertNil(layout.region(named: "left"), "the portrait tree holds no left region")
        XCTAssertEqual(layout.region(named: "editors").flatMap { layout.regionTitles[$0] }, "Editors")
        XCTAssertTrue(Set(layout.nodes.keys).union(layout.skeleton.keys).isDisjoint(with: wide), "one allocator names both trees")
        XCTAssertEqual(layout.revision, revision, "showing another arrangement edits neither")
        XCTAssertFalse(layout.show(.portrait))

        let bottom = try XCTUnwrap(layout.region(named: "bottom")).self
        XCTAssertEqual(layout.tabs(in: layout.groups(in: bottom)[0]).map(\.item), [.tool(1), .tool(5), .tool(6)])
        XCTAssertTrue(layout.show(.landscape))
        XCTAssertEqual(assigned(layout).count, 8)
    }

    func testClosingAnOpeningTakesItFromBothArrangementsInOneRevision() throws {
        var layout = F.twoArrangements()
        let tasks = try XCTUnwrap(layout.openTabs.first { $0.item == .tool(5) }?.id)
        let revision = layout.revision
        try layout.close(.tab(tasks))
        XCTAssertEqual(layout.revision, revision + 1)
        XCTAssertFalse(assigned(layout).contains(tasks))
        layout.show(.portrait)
        XCTAssertFalse(assigned(layout).contains(tasks), "gone from the arrangement kept aside too")
        XCTAssertEqual(layout.openTabs.count, 7)

        let clock = try XCTUnwrap(layout.openTabs.first { $0.item == .tool(4) }?.id)
        XCTAssertFalse(assigned(layout).contains(clock))
        try layout.close(.tab(clock))
        layout.show(.landscape)
        XCTAssertFalse(assigned(layout).contains(clock), "an opening the shown tree leaves out still closes everywhere")
        XCTAssertEqual(layout.openTabs.count, 6)
    }

    func testUnplacingKeepsTheOpeningAndAMovePlacesItAgain() throws {
        var layout = F.twoArrangements()
        layout.show(.portrait)
        let todo = try XCTUnwrap(layout.openTabs.first { $0.item == .document(18) }?.id)
        try layout.unplace(todo)
        XCTAssertFalse(assigned(layout).contains(todo))
        XCTAssertEqual(layout.openTabs.count, 8)
        XCTAssertThrowsError(try layout.unplace(todo)) { XCTAssertEqual($0 as? SplitEditError, .missingSource) }
        let editors = try XCTUnwrap(layout.region(named: "editors"))
        try layout.move(.tab(todo), to: .group(layout.groups(in: editors)[0]))
        XCTAssertTrue(assigned(layout).contains(todo))
        XCTAssertEqual(layout.openTabs.count, 8, "placing it again opens nothing")
        layout.show(.landscape)
        XCTAssertTrue(assigned(layout).contains(todo), "the other arrangement kept its place")
    }

    func testAGrandchildMaximizesWithinItsMarkedRegionAndRestores() throws {
        var layout = F.twoArrangements()
        let bottom = try XCTUnwrap(layout.region(named: "bottom")), side = try XCTUnwrap(layout.region(named: "side"))
        let bottomGroup = layout.groups(in: bottom)[0]
        let alerts = try XCTUnwrap(layout.tabs(in: bottomGroup).last?.id)
        let clock = try XCTUnwrap(layout.tabs(in: layout.groups(in: side)[0]).last?.id)
        try layout.move(.tab(alerts), to: .edge(of: bottomGroup, .end))
        let alertsGroup = try XCTUnwrap(layout.group(of: alerts))
        try layout.move(.tab(clock), to: .edge(of: alertsGroup, .bottom))
        let clockGroup = try XCTUnwrap(layout.group(of: clock))
        let leaf = try XCTUnwrap(layout.skeleton.first { $0.value == .region(bottom) }?.key)
        XCTAssertEqual(layout.scope(of: clockGroup), leaf, "the bottom region is the nearest marked ancestor")

        let revision = layout.revision
        try layout.maximize(clock)
        XCTAssertTrue(layout.isMaximized(clock))
        XCTAssertTrue(layout.isMaximized(clockGroup))
        XCTAssertEqual(layout.revision, revision + 1)
        try layout.maximize(clock)
        XCTAssertEqual(layout.revision, revision + 1, "maximizing again changes nothing")
        try layout.restore(clockGroup)
        XCTAssertFalse(layout.isMaximized(clock))
        try layout.restore(clockGroup)
        XCTAssertEqual(layout.revision, revision + 2, "restoring what stands in place changes nothing")
        XCTAssertThrowsError(try layout.maximize(SplitNodeID(rawValue: 999))) { XCTAssertEqual($0 as? SplitEditError, .missingSource) }
    }

    func testATabsMaximizationCrossesToTheOtherArrangementWhereItStandsSelectedInTheCorrespondingScope() throws {
        var layout = F.twoArrangements()
        func tab(_ item: F.Item) throws -> SplitTabID { try XCTUnwrap(layout.openTabs.first { $0.item == item }?.id) }
        let readme = try tab(.document(17)), clock = try tab(.tool(4)), tasks = try tab(.tool(5)), alerts = try tab(.tool(6))
        try layout.maximize(tasks)
        let revision = layout.revision
        layout.show(.portrait)
        XCTAssertTrue(layout.isMaximized(tasks), "the bottom region is marked in both: Tasks fills it in either")
        XCTAssertEqual(layout.revision, revision, "showing another arrangement edits neither")
        layout.show(.landscape)
        XCTAssertTrue(layout.isMaximized(tasks))

        try layout.maximize(readme)
        layout.show(.portrait)
        XCTAssertTrue(layout.isMaximized(readme), "the whole workspace answers for itself")
        XCTAssertEqual(layout.maximized.count, 1)
        layout.show(.landscape)

        try layout.maximize(alerts)
        layout.show(.portrait)
        XCTAssertFalse(layout.isMaximized(alerts), "a tab its group there does not select takes no maximization along")
        XCTAssertTrue(layout.maximized.isEmpty)
        layout.show(.landscape)
        XCTAssertFalse(layout.isMaximized(alerts), "and none comes back")

        try layout.maximize(clock)
        layout.show(.portrait)
        XCTAssertTrue(layout.maximized.isEmpty, "a tab the tall tree leaves out takes its maximization with it")
        layout.show(.landscape)

        let bottom = try XCTUnwrap(layout.region(named: "bottom"))
        try layout.maximize(layout.groups(in: bottom)[0])
        layout.show(.portrait)
        XCTAssertTrue(layout.maximized.isEmpty, "a group answers for no group in another tree")
    }

    func testScopesThatDoNotOverlapKeepOneMaximizationEachAndAnActivatedGroupIsRevealed() throws {
        var layout = F.twoArrangements()
        let editors = try XCTUnwrap(layout.region(named: "editors")), bottom = try XCTUnwrap(layout.region(named: "bottom"))
        let side = try XCTUnwrap(layout.region(named: "side"))
        let documents = layout.groups(in: editors)[0], tools = layout.groups(in: bottom)[0]
        let alerts = try XCTUnwrap(layout.tabs(in: tools).last?.id)
        try layout.move(.tab(alerts), to: .edge(of: tools, .end))
        let alertsGroup = try XCTUnwrap(layout.group(of: alerts))
        XCTAssertNil(layout.scope(of: documents), "the editors are under no mark: the whole workspace")

        try layout.maximize(alertsGroup)
        try layout.maximize(tools)
        XCTAssertFalse(layout.isMaximized(alertsGroup), "a new request in the same scope replaces the old")
        XCTAssertTrue(layout.isMaximized(tools))
        try layout.maximize(documents)
        XCTAssertTrue(layout.isMaximized(documents))
        XCTAssertFalse(layout.isMaximized(tools), "the whole workspace overlaps every scope")

        try layout.restore(documents)
        try layout.maximize(tools)
        let calendar = try XCTUnwrap(layout.tabs(in: layout.groups(in: side)[0]).first?.id)
        try layout.select(calendar)
        XCTAssertTrue(layout.isMaximized(tools), "a group outside the scope stays reachable as it stood")
        try layout.select(alerts)
        XCTAssertFalse(layout.isMaximized(tools), "activating a group the maximization covered reveals it")

        try layout.maximize(tools)
        let tasks = try XCTUnwrap(layout.selected(in: tools))
        try layout.close(.tab(tasks))
        XCTAssertFalse(layout.maximized.contains { $0.target == .node(tools) }, "a maximized group that left takes its maximization")
    }

    /// An opening made in the tree shown stands in the other tree's same region too, selected in its active group: a
    /// turn of the device shows what was just opened, and turning back shows it where it was opened.
    func testAnOpeningMadeInOneArrangementStandsInTheOther() throws {
        var layout = F.twoArrangements()
        let readme = try XCTUnwrap(layout.seeds.first { $0.value == "readme" }?.key)
        layout.show(.portrait)
        try layout.close(.tab(readme))
        let docs = try XCTUnwrap(layout.allGroups.first { layout.tabs(in: $0).contains { $0.item == .document(18) } })
        let opened = try layout.open(.document(17), at: .group(docs))
        layout.show(.landscape)
        let placed = layout.allGroups.filter { layout.tabIDs(in: $0).contains(opened) }
        XCTAssertEqual(placed.count, 1, "it stands in the other arrangement")
        XCTAssertEqual(placed.first.flatMap(layout.selected(in:)), opened, "selected there")
        layout.show(.portrait)
        XCTAssertEqual(layout.group(of: opened), docs, "and where it was opened when turned back")
    }
}
