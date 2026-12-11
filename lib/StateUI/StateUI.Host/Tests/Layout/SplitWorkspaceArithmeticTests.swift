// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost

@MainActor
final class SplitWorkspaceArithmeticTests: XCTestCase {
    private var nextElement = 0
    private var headers: [ElementID: (Double?) -> Size] = [:]
    private var contents: [ElementID: Size] = [:]

    private func node(_ raw: UInt64) -> SplitNodeID { SplitNodeID(memberValue: .numbers([0, Double(raw)]))! }

    private func element() -> ElementID {
        nextElement += 1
        return .numbered(nextElement)
    }

    private func group(_ raw: UInt64, header: Double = 0, headerWidth: Double = 0, content: Size? = nil) -> SplitWorkspaceNode {
        let top = element()
        headers[top] = { _ in Size(width: headerWidth, height: header) }
        let body = content.map { size -> ElementID in
            let id = element()
            contents[id] = size
            return id
        }
        return .group(SplitWorkspaceGroup(node: node(raw), frame: element(), header: top, tools: element(), menu: element(),
                                          tabIDs: [], tabs: [], selected: nil, content: body, ground: element(), edge: element()))
    }

    private func child(_ raw: UInt64, length: GridLength = .fill, min: Double = 0, max: Double? = nil,
                      adjusted: GridLength? = nil, _ content: SplitWorkspaceNode) -> SplitWorkspaceChild {
        SplitWorkspaceChild(node: node(raw), length: length, minimum: min, maximum: max, adjusted: adjusted, content: content)
    }

    private func branch(_ raw: UInt64, _ axis: Orientation, slack: Double = 0, betweenRegions: Bool = false,
                        _ children: [SplitWorkspaceChild]) -> SplitWorkspaceNode {
        .branch(SplitWorkspaceBranch(node: node(raw), orientation: axis, children: children,
                                   dividers: children.dropFirst().map { _ in element() }, slackWeight: slack,
                                   isBetweenRegions: betweenRegions))
    }

    private var measure: SplitWorkspaceArithmetic.Measure {
        let headers = headers, contents = contents
        return { id, width, _ in headers[id]?(width) ?? contents[id] ?? .zero }
    }

    private func place(_ root: SplitWorkspaceNode, width: Double, height: Double = 100, thickness: Double = 8, inset: Double = 0,
                       direction: LayoutDirection = .leftToRight, sizings: inout [SplitNodeID: SplitSizing]) -> SplitWorkspacePlacement {
        SplitWorkspaceArithmetic.places(of: SplitWorkspaceArrangement(root: root, inset: inset, preview: .named("preview")),
                                      in: Rect(x: 0, y: 0, width: width, height: height), padding: Insets(0),
                                      direction: direction, sizings: &sizings, dividerThickness: thickness, measure: measure)
    }

    private func widths(_ placement: SplitWorkspacePlacement, _ groups: [UInt64]) -> [Double] {
        groups.map { placement.groups[node($0)]?.width ?? -1 }
    }

    /// The room between a panel's header and its content: the content stands that much lower and shorter, the group
    /// asks that much more height, and none leaves every place where it stood.
    func testTheHeaderSpacingStandsBetweenAHeaderAndItsContent() throws {
        let root = group(1, header: 24, headerWidth: 60, content: Size(width: 100, height: 50))
        guard case .group(let parts) = root, let content = parts.content else { return XCTFail("a group with content") }
        let arrangement = SplitWorkspaceArrangement(root: root, inset: 0, preview: .named("preview"))
        func laid(_ spacing: Double) -> SplitWorkspacePlacement {
            var sizings: [SplitNodeID: SplitSizing] = [:]
            return SplitWorkspaceArithmetic.places(of: arrangement, in: Rect(x: 0, y: 0, width: 300, height: 200),
                                                   padding: Insets(0), direction: .leftToRight, sizings: &sizings,
                                                   dividerThickness: 8, headerSpacing: spacing, measure: measure)
        }
        func size(_ spacing: Double) -> Size {
            SplitWorkspaceArithmetic.size(of: arrangement, padding: Insets(0), width: nil, height: nil,
                                          dividerThickness: 8, headerSpacing: spacing, measure: measure)
        }
        let flush = try XCTUnwrap(laid(0).places[content]), spaced = try XCTUnwrap(laid(6).places[content])
        XCTAssertEqual(flush, Rect(x: 0, y: 24, width: 300, height: 176), "none: the content right under its header")
        XCTAssertEqual(spaced, Rect(x: 0, y: 30, width: 300, height: 170), "six points lower, six shorter")
        XCTAssertEqual(size(6).height, size(0).height + 6, "the group asks for the room too")
    }

    /// A PANEL'S CONTENT REACHES UNDER ITS HEADER WHERE IT IGNORES THE TOP: it stands from the header's top, the whole
    /// panel's height, and keeps the header and the room under it clear - its first rows scroll out from under them;
    /// content that does not stands where it stood, keeping nothing clear.
    func testAContentIgnoringTheTopReachesUnderItsHeader() throws {
        let root = group(1, header: 24, headerWidth: 60, content: Size(width: 100, height: 50))
        guard case .group(let parts) = root, let content = parts.content else { return XCTFail("a group with content") }
        let arrangement = SplitWorkspaceArrangement(root: root, inset: 4, preview: .named("preview"))
        func laid(under: Set<ElementID>, edged: Set<ElementID> = []) -> SplitWorkspacePlacement {
            var sizings: [SplitNodeID: SplitSizing] = [:]
            return SplitWorkspaceArithmetic.places(of: arrangement, in: Rect(x: 0, y: 0, width: 300, height: 200),
                                                   padding: Insets(0), direction: .leftToRight, sizings: &sizings,
                                                   dividerThickness: 8, headerSpacing: 6, underHeader: under,
                                                   edged: edged, measure: measure)
        }
        let clear = laid(under: [])
        XCTAssertEqual(clear.places[content], Rect(x: 4, y: 34, width: 292, height: 162), "under its header, as it stood")
        XCTAssertNil(clear.clearances[content], "nothing kept clear")

        let under = laid(under: [content])
        XCTAssertEqual(under.places[content], Rect(x: 4, y: 4, width: 292, height: 192), "from the header's top")
        XCTAssertEqual(under.clearances[content], Clearance(top: 30, left: 0, bottom: 0, right: 0),
                       "the header and the room under it kept clear")
        XCTAssertEqual(under.places[parts.header!], clear.places[parts.header!], "the header where it stood")

        let ground = try XCTUnwrap(parts.ground)
        XCTAssertNil(clear.places[ground], "no ground where nothing stands under the header")
        XCTAssertEqual(under.places[ground], Rect(x: 4, y: 4, width: 292, height: 30),
                       "the header's ground as deep as what is kept clear")

        let edge = try XCTUnwrap(parts.edge)
        XCTAssertNil(under.places[edge], "no edge while nothing passes under the header")
        XCTAssertNil(laid(under: [], edged: [content]).places[edge], "nor for content standing below its header")
        XCTAssertEqual(laid(under: [content], edged: [content]).places[edge], Rect(x: 4, y: 33, width: 292, height: 1),
                       "a line at the ground's foot while rows pass under it")
    }

    func testTheFirstDividerTradesRoomWithItsNeighborAloneAndTheModelReproducesTheResult() throws {
        let root = branch(10, .horizontal, [child(1, group(1)), child(2, group(2)), child(3, group(3))])
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let before = place(root, width: 916, sizings: &sizings)
        XCTAssertEqual(widths(before, [1, 2, 3]), [300, 300, 300])
        let allocation = try XCTUnwrap(before.allocations[node(10)])
        XCTAssertTrue(sizings[node(10)]!.resize(allocation, at: 0, by: 40))
        XCTAssertEqual(widths(place(root, width: 916, sizings: &sizings), [1, 2, 3]), [340, 260, 300])

        // The committed record, read back by a surface that never saw the gesture, gives the same panels.
        let record = sizings[node(10)]!.adjustment(for: .horizontal)
        let values = Dictionary(uniqueKeysWithValues: record.sizes.map { ($0.element, $0.value) })
        let committed = branch(10, .horizontal, slack: record.slackWeight, (1...3).map { raw in
            child(raw, adjusted: values[SplitWorkspaceArithmetic.key(node(raw))], group(raw))
        })
        var fresh: [SplitNodeID: SplitSizing] = [:]
        SplitWorkspaceArithmetic.commit(SplitWorkspaceArrangement(root: committed, inset: 0, preview: .named("preview")), into: &fresh)
        XCTAssertEqual(widths(place(committed, width: 916, sizings: &fresh), [1, 2, 3]), [340, 260, 300])
    }

    func testSharesRespectAMinimumAndAnAutomaticSidebarKeepsItsWidthAsTheWindowGrows() {
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let weighted = branch(10, .horizontal, [child(1, length: .proportional(2), group(1)), child(2, min: 380, group(2))])
        XCTAssertEqual(widths(place(weighted, width: 1000, sizings: &sizings), [1, 2]), [612, 380])

        let sidebar = branch(11, .horizontal, [child(1, length: .automatic, group(1, headerWidth: 260)), child(2, group(2))])
        XCTAssertEqual(widths(place(sidebar, width: 1000, sizings: &sizings), [1, 2]), [260, 732])
        XCTAssertEqual(widths(place(sidebar, width: 1200, sizings: &sizings), [1, 2]), [260, 932])
    }

    func testTheStudioRegionsTakeTheirAutomaticBoundsAndEachGroupStandsItsHeaderOverItsContent() throws {
        let editors = group(1, header: 30, headerWidth: 300, content: Size(width: 400, height: 300))
        let bottom = group(2, header: 30, headerWidth: 80, content: Size(width: 60, height: 50))
        let root = branch(10, .horizontal, [
            child(5, length: .automatic, min: 128, max: 260, group(3, header: 30, headerWidth: 80, content: Size(width: 60, height: 60))),
            child(6, branch(11, .vertical, [child(7, editors), child(8, length: .automatic, min: 96, max: 240, bottom)])),
            child(9, length: .automatic, min: 128, max: 260, group(4, header: 30, headerWidth: 400, content: Size(width: 60, height: 60))),
        ])
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let placed = place(root, width: 1000, height: 700, inset: 6, sizings: &sizings)
        XCTAssertEqual(placed.groups[node(3)], Rect(x: 0, y: 0, width: 128, height: 700), "a narrow panel takes its minimum")
        XCTAssertEqual(placed.groups[node(4)], Rect(x: 740, y: 0, width: 260, height: 700), "a wide header meets the maximum")
        XCTAssertEqual(placed.groups[node(1)], Rect(x: 136, y: 0, width: 596, height: 596))
        XCTAssertEqual(placed.groups[node(2)], Rect(x: 136, y: 604, width: 596, height: 96),
                       "the bottom panel's natural 92 rises to its minimum")
        guard case .group(let parts) = editors else { return XCTFail("Expected a group") }
        XCTAssertEqual(placed.places[try XCTUnwrap(parts.frame)], Rect(x: 136, y: 0, width: 596, height: 596))
        XCTAssertEqual(placed.places[try XCTUnwrap(parts.header)], Rect(x: 142, y: 6, width: 580, height: 30))
        XCTAssertEqual(placed.places[try XCTUnwrap(parts.content)], Rect(x: 142, y: 36, width: 584, height: 554))
        XCTAssertEqual(Set(placed.dividers.values.map(\.branch)), [node(10), node(11)])
        XCTAssertEqual(placed.dividers.count, 3)
    }

    func testAWrappingHeaderIsMeasuredAtThePanelsWidth() throws {
        let top = element()
        headers[top] = { width in Size(width: 150, height: (width ?? .infinity) < 150 ? 40 : 20) }
        let narrow = SplitWorkspaceNode.group(SplitWorkspaceGroup(node: node(1), frame: element(), header: top, tools: element(),
                                                                  menu: element(), tabIDs: [], tabs: [], selected: nil, content: nil))
        let root = branch(10, .horizontal, [child(1, length: .fixed(100), narrow), child(2, group(2))])
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let placed = place(root, width: 400, inset: 4, sizings: &sizings)
        XCTAssertEqual(placed.places[top]?.height, 40)
        XCTAssertEqual(placed.places[top]?.width, 88, "the strip's place ends a spacing before the menu")
    }

    func testPanelsOneUnitShortOfTheirMinimumsTurnTheRoomNarrowAndStandAtTheirSum() {
        let root = branch(10, .horizontal, [child(1, min: 300, group(1)), child(2, min: 300, group(2))])
        var sizings: [SplitNodeID: SplitSizing] = [:]
        XCTAssertTrue(place(root, width: 607, sizings: &sizings).isNarrow)
        XCTAssertFalse(place(root, width: 608, sizings: &sizings).isNarrow)
        XCTAssertEqual(widths(place(root, width: 608, sizings: &sizings), [1, 2]), [300, 300])
        let size = SplitWorkspaceArithmetic.size(
            of: SplitWorkspaceArrangement(root: branch(11, .vertical, [child(1, group(1, header: 30)), child(2, group(2, header: 30))]),
                                        inset: 6, preview: .named("preview")),
            padding: Insets(0), width: 300, height: 10, dividerThickness: 8, measure: measure)
        XCTAssertEqual(size, Size(width: 300, height: 92), "two headers and their insets are the least height")
    }

    /// A fixed panel asks its length of the room as its sizing gives it: two fixed columns need their sum and the
    /// divider, offered less or nothing, and nested across a branch alike; a room short of it is narrow.
    func testFixedPanelsAskTheRoomForTheLengthsTheyAreGiven() {
        let columns = branch(10, .horizontal, [child(1, length: .fixed(300), group(1)), child(2, length: .fixed(300), group(2))])
        func size(_ root: SplitWorkspaceNode, width: Double?) -> Size {
            SplitWorkspaceArithmetic.size(
                of: SplitWorkspaceArrangement(root: root, inset: 0, preview: .named("preview")),
                padding: Insets(0), width: width, height: 100, dividerThickness: 8, measure: measure)
        }
        XCTAssertEqual(size(columns, width: 400).width, 608, "offered less")
        XCTAssertEqual(size(columns, width: nil).width, 608, "offered nothing")
        let nested = branch(11, .vertical, [child(3, group(3)), child(12, columns)])
        XCTAssertEqual(size(nested, width: 400).width, 608, "nested across a branch")
        var sizings: [SplitNodeID: SplitSizing] = [:]
        XCTAssertTrue(place(columns, width: 607, sizings: &sizings).isNarrow)
        XCTAssertEqual(widths(place(columns, width: 608, sizings: &sizings), [1, 2]), [300, 300])
    }

    /// A maximization fills the scope it names wherever the scope stands: the root itself, or a region's own tree
    /// standing in the region's slot.
    func testAMaximizationFillsAScopeAtTheRootOrARegionsOwnTree() {
        let editors = group(1), tasks = group(2), alerts = group(3)
        let bottom = branch(11, .horizontal, [child(2, tasks), child(3, alerts)])
        let root = branch(10, .vertical, [child(1, editors), child(20, bottom)])
        var sizings: [SplitNodeID: SplitSizing] = [:]
        func placed(_ scope: UInt64, _ target: UInt64) -> SplitWorkspacePlacement {
            SplitWorkspaceArithmetic.places(
                of: SplitWorkspaceArrangement(root: root, inset: 0, preview: .named("preview"),
                                              maximized: [SplitWorkspaceMaximized(scope: node(scope), target: node(target))]),
                in: Rect(x: 0, y: 0, width: 800, height: 600), padding: Insets(0), direction: .leftToRight,
                sizings: &sizings, dividerThickness: 0, measure: measure)
        }
        let atRoot = placed(10, 3)
        XCTAssertEqual(atRoot.groups[node(3)], Rect(x: 0, y: 0, width: 800, height: 600), "the root's whole room")
        XCTAssertEqual(atRoot.groups.count, 1)
        let inRegion = placed(11, 3)
        XCTAssertEqual(inRegion.groups[node(3)], Rect(x: 0, y: 300, width: 800, height: 300), "the region's whole room")
        XCTAssertNil(inRegion.groups[node(2)])
        XCTAssertEqual(inRegion.groups[node(1)], Rect(x: 0, y: 0, width: 800, height: 300))
    }

    func testRightToLeftMirrorsTheColumnsAndAPairOfFixedSlotsHasNoRange() throws {
        let root = branch(10, .horizontal, [child(1, length: .fixed(100), group(1)), child(2, length: .fixed(150), group(2)), child(3, group(3))])
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let placed = place(root, width: 400, direction: .rightToLeft, sizings: &sizings)
        XCTAssertEqual(placed.groups[node(1)]?.x, 300)
        XCTAssertEqual(placed.groups[node(2)]?.x, 142)
        let allocation = try XCTUnwrap(placed.allocations[node(10)])
        XCTAssertEqual(allocation.deltaRange(at: 0), 0...0)
        XCTAssertEqual(allocation.deltaRange(at: 1), 0...0, "a fixed slot gives its neighbor no room")
    }

    func testPanelsAndDividersMeetOnTheSamePixelAtTwoDensities() throws {
        let root = branch(10, .horizontal, [child(1, group(1)), child(2, length: .proportional(1.3), group(2)), child(3, group(3))])
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let placed = place(root, width: 917.5, thickness: 7.25, sizings: &sizings)
        let dividers = placed.dividers.values.sorted { $0.slot.x < $1.slot.x }
        XCTAssertEqual(dividers.count, 2)
        for density in [2.0, 2.625] {
            func pixel(_ points: Double) throws -> Int32 { try XCTUnwrap(GeometryArithmetic.pixels(points, density: density)) }
            var edge = try pixel(0)
            for (index, group) in [1, 2, 3].map({ placed.groups[node(UInt64($0))]! }).enumerated() {
                XCTAssertEqual(try pixel(group.x), edge, "panel \(index) starts where the room or its divider ends at \(density)x")
                edge = try pixel(group.x + group.width)
                if index < dividers.count {
                    XCTAssertEqual(try pixel(dividers[index].slot.x), edge, "divider \(index) starts where its panel ends at \(density)x")
                    edge = try pixel(dividers[index].slot.x + dividers[index].slot.width)
                }
            }
            XCTAssertEqual(edge, try pixel(917.5))
        }
    }

    /// Every tab stands where all fit; else their button, at its own width - a platform's button narrowed breaks its
    /// words; else nothing, and the menu lists them.
    func testTheTabsStandWholeElseTheirButtonElseTheMenuListsThem() {
        XCTAssertEqual(SplitTabStrip.form([60, 60, 60], button: 80, room: 188, spacing: 4), .tabs)
        XCTAssertEqual(SplitTabStrip.form([60, 60, 60], button: 80, room: 187, spacing: 4), .button,
                       "one tab short of room: the button")
        XCTAssertEqual(SplitTabStrip.form([60, 60, 60], button: 80, room: 80, spacing: 4), .button, "just its width")
        XCTAssertEqual(SplitTabStrip.form([60, 60, 60], button: 80, room: 79, spacing: 4), .menu,
                       "short of its own width, nothing stands: the menu lists the tabs")
        XCTAssertEqual(SplitTabStrip.form([60, 60, 60], button: 0, room: 100, spacing: 4), .menu, "no button, the menu")
        XCTAssertEqual(SplitTabStrip.form([], button: 0, room: 0, spacing: 4), .tabs, "no tab, nothing to list")
    }

    /// A header of two tabs, its tools, its button of the tabs and its two menus at the widths each form takes.
    private func header() -> (group: SplitWorkspaceNode, tabs: [ElementID], header: ElementID, tools: ElementID,
                              menu: ElementID, listing: ElementID, button: ElementID) {
        let tabs = [50.0, 70.0].map { width -> ElementID in
            let id = element()
            headers[id] = { _ in Size(width: width, height: 24) }
            return id
        }
        let header = element(), tools = element(), menu = element(), listing = element(), button = element()
        headers[header] = { _ in Size(width: 0, height: 20) }
        headers[tools] = { _ in Size(width: 40, height: 22) }
        headers[menu] = { _ in Size(width: 20, height: 22) }
        headers[listing] = { _ in Size(width: 20, height: 22) }
        headers[button] = { _ in Size(width: 64, height: 22) }
        let group = SplitWorkspaceNode.group(SplitWorkspaceGroup(
            node: node(1), frame: element(), header: header, tools: tools, menu: menu,
            tabIDs: tabs.map { _ in SplitTabID(memberValue: .numbers([0, 1]))! }, tabs: tabs, selected: 1, content: nil,
            tabPicker: button, menuWithTabs: listing))
        return (group, tabs, header, tools, menu, listing, button)
    }

    func testAHeaderStandsItsTabsFirstAndItsToolsAndMenuAtTheEndMirroredRightToLeft() throws {
        let parts = header()
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let wide = place(parts.group, width: 300, inset: 5, sizings: &sizings)
        XCTAssertEqual(wide.places[parts.tabs[0]], Rect(x: 5, y: 5, width: 50, height: 24), "the strip is its tallest part high")
        XCTAssertEqual(wide.places[parts.tabs[1]]?.x, 59)
        XCTAssertEqual(wide.places[parts.menu], Rect(x: 275, y: 5, width: 20, height: 24))
        XCTAssertEqual(wide.places[parts.tools]?.x, 231, "the tools stand before the menu where every tab fits")
        XCTAssertEqual(wide.places[parts.header], Rect(x: 5, y: 5, width: 222, height: 24),
                       "the strip's place stops where the tools begin")
        XCTAssertNil(wide.places[parts.button], "every tab stands: no button of them")
        XCTAssertNil(wide.places[parts.listing], "and the menu lists none")

        let mirrored = place(parts.group, width: 300, inset: 5, direction: .rightToLeft, sizings: &sizings)
        XCTAssertEqual(mirrored.places[parts.tabs[0]]?.x, 245, "the first tab stands at the start of a right-to-left strip")
        XCTAssertEqual(mirrored.places[parts.menu]?.x, 5, "the menu at its end")
    }

    /// As the room narrows the header gives up its tools, then its tabs for their button, then the button for the
    /// menu listing the tabs - in that order and never back: a narrower room shows no more than a wider one.
    func testAHeaderGivesUpToolsThenTabsThenTheirButtonAsTheRoomNarrows() throws {
        let parts = header()
        var sizings: [SplitNodeID: SplitSizing] = [:]
        // 2 inset + 20 menu + 4 spacing around the 124 the tabs take, the 40 tools and their 4 spacing.
        let tabsAlone = place(parts.group, width: 160, inset: 5, sizings: &sizings)
        XCTAssertNil(tabsAlone.places[parts.tools], "the tools give way first: the menu names them")
        XCTAssertEqual(tabsAlone.places[parts.tabs.map { $0 }.last!]?.x, 59, "every tab still stands")

        let button = place(parts.group, width: 150, inset: 5, sizings: &sizings)
        XCTAssertNil(button.places[parts.tabs[0]], "a tab short of room, no tab stands")
        XCTAssertEqual(button.places[parts.button], Rect(x: 5, y: 5, width: 64, height: 24), "their button does")
        XCTAssertNotNil(button.places[parts.menu], "beside the menu that lists no tab")
        XCTAssertNil(button.places[parts.listing])
        XCTAssertNil(button.places[parts.tools], "the tools stand only beside every tab")
        XCTAssertEqual(button.places[parts.header]?.x, 5, "the strip's place stands under the button")

        let exact = place(parts.group, width: 98, inset: 5, sizings: &sizings)
        XCTAssertEqual(exact.places[parts.button]?.width, 64, "the button where its own width is the room")

        let menu = place(parts.group, width: 97, inset: 5, sizings: &sizings)
        XCTAssertNil(menu.places[parts.button], "short of its own width the button gives way, never narrowed")
        XCTAssertNil(menu.places[parts.menu], "and the menu stands as its twin")
        XCTAssertEqual(menu.places[parts.listing]?.x, 72, "the one listing the tabs, at the strip's end")

        func shown(_ width: Double) -> Int {
            let plan = place(parts.group, width: width, inset: 5, sizings: &sizings)
            let tabs = parts.tabs.allSatisfy { plan.places[$0] != nil }
            return plan.places[parts.tools] != nil ? 3 : tabs ? 2 : plan.places[parts.button] != nil ? 1 : 0
        }
        var last = Int.max
        for width in stride(from: 320.0, through: 20, by: -1) {
            let now = shown(width)
            XCTAssertLessThanOrEqual(now, last, "at \(width) the header shows no more than wider")
            last = now
        }
    }

    /// A carried tab let go over a header showing the button of its tabs lands in the group, after its tabs.
    func testADropOverAHeadersButtonLandsAtTheGroupsEnd() throws {
        let parts = header()
        let arrangement = SplitWorkspaceArrangement(root: parts.group, inset: 5, preview: element())
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let plan = SplitWorkspaceArithmetic.places(of: arrangement, in: Rect(x: 0, y: 0, width: 150, height: 200),
                                                   padding: Insets(0), direction: .leftToRight, sizings: &sizings,
                                                   dividerThickness: 8, measure: measure)
        XCTAssertNotNil(plan.places[parts.button], "the button stands")
        let target = SplitWorkspaceDrop.target(at: Point(x: 20, y: 10), in: plan, arrangement: arrangement, direction: .leftToRight)
        XCTAssertEqual(target, .group(node(1), before: nil))
    }

    func testADropTargetsAStripPositionAPanelsMiddleOrEdgeAndADivider() throws {
        func tab(_ raw: UInt64) -> SplitTabID { SplitTabID(memberValue: .numbers([0, Double(raw)]))! }
        func strip(_ raw: UInt64, _ tabs: [UInt64]) -> SplitWorkspaceNode {
            let header = element()
            headers[header] = { _ in Size(width: 0, height: 24) }
            let places = tabs.map { _ -> ElementID in
                let id = element()
                headers[id] = { _ in Size(width: 60, height: 24) }
                return id
            }
            return .group(SplitWorkspaceGroup(node: node(raw), frame: element(), header: header, tools: element(), menu: element(),
                                              tabIDs: tabs.map(tab), tabs: places, selected: 0, content: nil))
        }
        let root = branch(10, .horizontal, [child(1, strip(1, [11, 12])), child(2, strip(2, [21]))])
        let arrangement = SplitWorkspaceArrangement(root: root, inset: 0, preview: element())
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let plan = SplitWorkspaceArithmetic.places(of: arrangement, in: Rect(x: 0, y: 0, width: 408, height: 200),
                                                   padding: Insets(0), direction: .leftToRight, sizings: &sizings,
                                                   dividerThickness: 8, measure: measure)
        func target(_ x: Double, _ y: Double, _ direction: LayoutDirection = .leftToRight) -> SplitTarget? {
            SplitWorkspaceDrop.target(at: Point(x: x, y: y), in: plan, arrangement: arrangement, direction: direction)
        }
        XCTAssertEqual(target(70, 10), .group(node(1), before: tab(12)), "past the first tab's middle, before the second")
        XCTAssertEqual(target(10, 10), .group(node(1), before: tab(11)))
        XCTAssertEqual(target(180, 10), .group(node(1), before: nil), "past the last tab, at the end")
        XCTAssertEqual(target(100, 110), .group(node(1)), "the middle of the content")
        XCTAssertEqual(target(190, 110), .edge(of: node(1), .end), "near the panel's right edge")
        XCTAssertEqual(target(100, 195), .edge(of: node(1), .bottom))
        XCTAssertEqual(target(190, 110, .rightToLeft), .edge(of: node(1), .start), "the right edge starts a right-to-left row")
        XCTAssertEqual(target(203, 110), .between(split: node(10), first: node(1), second: node(2)), "over the divider")
        XCTAssertNil(target(500, 110))
    }

    /// A divider between two regions takes no drop, so the panel edges beside it do: over it, near a panel, the
    /// hand stands at that panel's edge.
    func testADividerBetweenRegionsLeavesItsNeighborsEdgesTheDrop() throws {
        let root = branch(10, .horizontal, betweenRegions: true, [child(1, group(1)), child(2, group(2))])
        let arrangement = SplitWorkspaceArrangement(root: root, inset: 0, preview: element())
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let plan = SplitWorkspaceArithmetic.places(of: arrangement, in: Rect(x: 0, y: 0, width: 408, height: 200),
                                                   padding: Insets(0), direction: .leftToRight, sizings: &sizings,
                                                   dividerThickness: 8, measure: measure)
        func target(_ x: Double) -> SplitTarget? {
            SplitWorkspaceDrop.target(at: Point(x: x, y: 110), in: plan, arrangement: arrangement, direction: .leftToRight)
        }
        XCTAssertEqual(target(198), .edge(of: node(1), .end), "near the first panel's edge")
        XCTAssertEqual(target(210), .edge(of: node(2), .start), "near the second's")
        XCTAssertNil(target(204), "on the divider itself, nothing")
    }

    /// A room short of the panels' minimums shows the active group alone over the whole room, its picker before its
    /// tabs; a room that fits them shows every panel again and the picker nowhere. One group keeps its minimums.
    func testARoomShortOfThePanelsMinimumsShowsTheActiveGroupAloneWithItsPicker() throws {
        let second = group(2, header: 20)
        let root = branch(10, .horizontal, [child(1, min: 120, group(1, header: 20)), child(2, min: 120, second)])
        let picker = element()
        contents[picker] = Size(width: 30, height: 20)
        guard case .group(let shown) = second else { return XCTFail("a group") }
        func placed(_ root: SplitWorkspaceNode, width: Double, active: UInt64?) -> SplitWorkspacePlacement {
            var sizings: [SplitNodeID: SplitSizing] = [:]
            let arrangement = SplitWorkspaceArrangement(root: root, inset: 0, preview: .named("preview"),
                                                        active: active.map { node($0) }, picker: picker)
            return SplitWorkspaceArithmetic.places(of: arrangement, in: Rect(x: 0, y: 0, width: width, height: width == 0 ? 0 : 100),
                                                   padding: Insets(0), direction: .leftToRight, sizings: &sizings,
                                                   dividerThickness: 8, measure: measure)
        }
        let narrow = placed(root, width: 200, active: 2)
        XCTAssertTrue(narrow.isNarrow)
        XCTAssertEqual(narrow.groups[node(2)], Rect(x: 0, y: 0, width: 200, height: 100), "the active group takes the room")
        XCTAssertNil(narrow.groups[node(1)], "the other stands nowhere")
        XCTAssertTrue(narrow.dividers.isEmpty)
        XCTAssertEqual(narrow.places[picker], Rect(x: 0, y: 0, width: 30, height: 20), "the picker first in the strip")
        XCTAssertEqual(try XCTUnwrap(shown.header.flatMap { narrow.places[$0] }).x, 34, "the tabs after it")
        XCTAssertEqual(narrow.extent, Size(width: 200, height: 100), "nothing past the room")
        XCTAssertNotNil(placed(root, width: 200, active: nil).groups[node(1)], "none active: the first")

        let wide = placed(root, width: 300, active: 2)
        XCTAssertFalse(wide.isNarrow)
        XCTAssertNil(wide.places[picker], "a room fitting every panel shows no picker")
        XCTAssertNotNil(wide.groups[node(1)])
        XCTAssertNotNil(wide.groups[node(2)])

        let unmeasured = placed(root, width: 0, active: 2)
        XCTAssertFalse(unmeasured.isNarrow, "a room not measured yet is no narrow room")
        XCTAssertNotNil(unmeasured.dividers.first, "and keeps its dividers for a hand that comes before the next pass")

        let alone = placed(branch(11, .horizontal, [child(3, min: 250, group(3, header: 20))]), width: 200, active: 3)
        XCTAssertFalse(alone.isNarrow, "one group has nothing to choose between")
        XCTAssertEqual(alone.extent.width, 250, "and keeps its minimum past the room")
    }

    func testAMaximizedGrandchildFillsItsScopeAndTheRestOfTheScopeStandsNowhere() {
        let editors = group(1), tasks = group(2), alerts = group(3), clock = group(4)
        let bottom = branch(11, .horizontal, [child(2, tasks), child(12, branch(12, .vertical, [child(3, alerts), child(4, clock)]))])
        let root = branch(10, .vertical, [child(1, editors), child(20, bottom)])
        var sizings: [SplitNodeID: SplitSizing] = [:]
        func placed(_ maximized: [SplitWorkspaceMaximized]) -> SplitWorkspacePlacement {
            SplitWorkspaceArithmetic.places(
                of: SplitWorkspaceArrangement(root: root, inset: 0, preview: .named("preview"), maximized: maximized),
                in: Rect(x: 0, y: 0, width: 800, height: 600), padding: Insets(0), direction: .leftToRight,
                sizings: &sizings, dividerThickness: 0, measure: measure)
        }
        let plain = placed([])
        XCTAssertEqual(plain.groups[node(4)], Rect(x: 400, y: 450, width: 400, height: 150))
        let scoped = placed([SplitWorkspaceMaximized(scope: node(20), target: node(4))])
        XCTAssertEqual(scoped.groups[node(4)], Rect(x: 0, y: 300, width: 800, height: 300), "the bottom region's whole room")
        XCTAssertNil(scoped.groups[node(2)], "the rest of the scope stands nowhere")
        XCTAssertNil(scoped.groups[node(3)])
        XCTAssertEqual(scoped.groups[node(1)], Rect(x: 0, y: 0, width: 800, height: 300), "outside the scope nothing moves")
        let whole = placed([SplitWorkspaceMaximized(scope: nil, target: node(4))])
        XCTAssertEqual(whole.groups[node(4)], Rect(x: 0, y: 0, width: 800, height: 600))
        XCTAssertEqual(whole.groups.count, 1)
        let twice = placed([SplitWorkspaceMaximized(scope: node(20), target: node(12))])
        XCTAssertEqual(twice.groups[node(3)], Rect(x: 0, y: 300, width: 800, height: 150), "a branch keeps its inside")
        XCTAssertEqual(twice.groups[node(4)], Rect(x: 0, y: 450, width: 800, height: 150))
    }
}

