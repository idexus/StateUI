// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

private enum Sheet: SplitItem, Hashable {
    case a, b, c
}

/// A workspace laid out from its layout to its frames: what the model says stands where the host places it.
@MainActor
final class SplitWorkspacePresentationTests: XCTestCase {
    private var runtime: HostRuntime!
    private var holder: MountedElement!

    // A test case outlives its run: its runtime and what the desk showed go with the test.
    override func tearDown() async throws {
        runtime = nil
        holder = nil
        Desk.shown = []
    }

    /// Renders a workspace of `layout`, its dividers drawn by the application, and answers its presentation.
    private func presentation(_ layout: State<SplitLayout<Sheet>>) throws -> SplitPresentation {
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }
                .divider { _ in Rectangle() }
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        return try XCTUnwrap(holder.splitPresentation)
    }

    private var arrangement: SplitWorkspaceArrangement? {
        holder.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:))
    }

    private func element(_ id: ElementID?) throws -> MountedElement {
        try XCTUnwrap(holder.children.first { $0.id == id })
    }

    /// A sole region marked as a scope holds its maximized group across the whole room, though no slot shows it.
    func testAMaximizedGroupFillsTheSoleRegionMarkedAsItsScope() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(regions: .region(
            "only", title: "Only", accepting: .content, content: .columns(.group([.a]), .group([.b]))).maximizationScope()))
        let split = try presentation(layout)
        let second = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[1]
        try layout.wrappedValue.maximize(second)
        runtime.pump.turn()
        let room = Rect(x: 0, y: 0, width: 600, height: 400)
        _ = split.places(in: room)
        XCTAssertEqual(split.surface?.groups[second], room, "the whole room")
        XCTAssertEqual(split.surface?.groups.count, 1, "and the other group stands nowhere")
    }

    /// The preview stands where the drop leaves the carried tab: in a narrow room the active group shown alone, in a
    /// maximized group its whole room.
    func testAPreviewStandsWhereTheDropLeavesTheCarriedTab() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b, .c]))))
        let split = try presentation(layout)
        let second = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[1]
        let tabs = layout.wrappedValue.tabIDs(in: second)
        try layout.wrappedValue.activate(second)
        runtime.pump.turn()
        func preview(in room: Rect) throws -> Rect? {
            let drop = SplitDrop(source: .tab(tabs[1]), target: .group(second, before: tabs[0]))
            let place = try XCTUnwrap(arrangement?.group(second)?.tabs.last)
            let tab = try element(place)
            split.carrying = SplitPresentation.Carry(source: drop.source, mount: tab.mount, from: .zero, target: drop.target)
            holder.send(SplitWorkspaceContract.dropTargetChanged.token, [drop.memberValue], in: runtime)
            let frames = split.places(in: room)
            let index = try XCTUnwrap(holder.arrangedChildren.firstIndex { $0.id == arrangement?.preview })
            split.carrying = nil
            holder.send(SplitWorkspaceContract.dropTargetChanged.token, [.nothing], in: runtime)
            return frames[index]
        }
        func landed(in room: Rect) throws -> Rect? {
            var after = layout.wrappedValue
            try after.move(.tab(tabs[1]), to: .group(second, before: tabs[0]))
            let kept = layout.wrappedValue
            layout.wrappedValue = after
            runtime.pump.turn()
            _ = split.places(in: room)
            let frame = split.surface?.groups[second]
            XCTAssertEqual(split.surface?.isNarrow, room.width < 100, "a room as narrow as asked")
            layout.wrappedValue = kept
            runtime.pump.turn()
            return frame
        }
        let narrow = Rect(x: 0, y: 0, width: 4, height: 300)
        XCTAssertNotNil(try landed(in: narrow))
        XCTAssertEqual(try preview(in: narrow), try landed(in: narrow), "the active group alone in a narrow room")
        try layout.wrappedValue.maximize(second)
        runtime.pump.turn()
        let wide = Rect(x: 0, y: 0, width: 600, height: 300)
        XCTAssertEqual(try landed(in: wide), wide)
        XCTAssertEqual(try preview(in: wide), wide, "a maximized group's whole room")
    }

    /// The tree a carried tab's drop would leave names each group's button of tabs and its `…` listing them as the
    /// layout's own tree does, so a header stands its tabs the same way with a preview and without.
    func testAPreviewNamesEachGroupsChoicesOfTabsAsTheLayoutDoes() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a, .b]), .group([.c]))))
        _ = try presentation(layout)
        let groups = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])
        let tab = layout.wrappedValue.tabIDs(in: groups[0])[1]
        let drop = SplitDrop(source: .tab(tab), target: .group(groups[1], before: nil))
        holder.send(SplitWorkspaceContract.dropTargetChanged.token, [drop.memberValue], in: runtime)
        runtime.pump.turn()
        let preview = try XCTUnwrap(holder.value(SplitWorkspaceContract.preview.token).flatMap(SplitWorkspacePreview.init(memberValue:)))
        func choices(_ root: SplitWorkspaceNode?) -> [SplitNodeID: [ElementID?]] {
            var found: [SplitNodeID: [ElementID?]] = [:]
            func walk(_ node: SplitWorkspaceNode) {
                switch node {
                case .group(let group): found[group.node] = [group.tabPicker, group.menuWithTabs]
                case .branch(let branch): branch.children.forEach { walk($0.content) }
                }
            }
            root.map(walk)
            return found
        }
        let shown = choices(arrangement?.root), previewed = choices(preview.root)
        XCTAssertEqual(previewed[groups[0]], shown[groups[0]], "the group the tab leaves")
        XCTAssertEqual(previewed[groups[1]], shown[groups[1]], "and the one it comes to")
        XCTAssertTrue(previewed.values.allSatisfy { $0.allSatisfy { $0 != nil } }, "each holding tabs has both")
    }

    /// A resize the layout's owner refuses takes the panels back to where the layout keeps them.
    func testAResizeTheOwnerRefusesTakesThePanelsBack() async throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        let split = try presentation(layout)
        layout.storage.refuses = { _ in "Kept as it is." }
        let room = Rect(x: 0, y: 0, width: 608, height: 300)
        _ = split.places(in: room)
        let first = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0]
        let before = try XCTUnwrap(split.surface?.groups[first])
        let divider = try XCTUnwrap(holder.children.first { $0.type == SplitDividerContract.nodeType })
        XCTAssertTrue(split.hear(.drag(.began, x: 0, y: 0, from: .zero), on: divider, in: runtime))
        XCTAssertTrue(split.hear(.drag(.ended, x: 40, y: 0, from: .zero), on: divider, in: runtime))
        XCTAssertEqual(layout.wrappedValue.revision, 0, "refused")
        for _ in 0..<5 {
            runtime.pump.turn()
            await Task.yield()
        }
        _ = split.places(in: room)
        XCTAssertEqual(split.surface?.groups[first], before, "and the panel stands where the layout keeps it")
    }

    /// A resize the layout takes while the user's transaction holds its handler stands where the hand left it, with
    /// no step back before the write lands.
    func testAResizeTakenInTheUsersTransactionStandsWhereTheHandLeftIt() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        let split = try presentation(layout)
        let room = Rect(x: 0, y: 0, width: 608, height: 300)
        _ = split.places(in: room)
        let first = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0]
        let before = try XCTUnwrap(split.surface?.groups[first]?.width)
        let divider = try XCTUnwrap(holder.children.first { $0.type == SplitDividerContract.nodeType })
        XCTAssertTrue(split.hear(.drag(.began, x: 0, y: 0, from: .zero), on: divider, in: runtime))
        var during: Double?
        runtime.performUserTransaction {
            XCTAssertTrue(split.hear(.drag(.ended, x: 40, y: 0, from: .zero), on: divider, in: runtime))
            _ = split.places(in: room)
            during = split.surface?.groups[first]?.width
        }
        XCTAssertEqual(during, before + 40, "while the write is on its way")
        _ = split.places(in: room)
        XCTAssertEqual(split.surface?.groups[first]?.width, before + 40, "and once it landed")
        XCTAssertEqual(layout.wrappedValue.revision, 1, "one write")
    }

    /// The divider a carried tab would be inserted at, where the workspace takes it, is the drop target, and no other.
    func testTheDividerACarriedTabWouldEnterAtIsTheDropTarget() async throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]), .group([.c]))))
        let split = try presentation(layout)
        let room = Rect(x: 0, y: 0, width: 616, height: 300)
        let dividers = holder.children.filter { $0.type == SplitDividerContract.nodeType }
        XCTAssertEqual(dividers.count, 2)
        func targets() -> [ElementID] { dividers.filter { split.sent[$0.mount]?.isDropTarget == true }.map(\.id) }
        _ = split.places(in: room)
        let groups = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])
        let branch = try XCTUnwrap(layout.wrappedValue.parent(of: groups[0]))
        let c = try XCTUnwrap(layout.wrappedValue.tabIDs(in: groups[2]).first)
        let drop = SplitDrop(source: .tab(c), target: .between(split: branch, first: groups[0], second: groups[1]))
        let tab = try element(arrangement?.group(groups[2])?.tabs.first)
        split.carrying = SplitPresentation.Carry(source: drop.source, mount: tab.mount, from: .zero, target: drop.target)
        holder.send(SplitWorkspaceContract.dropTargetChanged.token, [drop.memberValue], in: runtime)
        _ = split.places(in: room)
        for _ in 0..<5 {
            runtime.pump.turn()
            await Task.yield()
        }
        let entered = try XCTUnwrap(split.surface?.dividers.first { $0.value.branch == branch && $0.value.index == 0 }?.key)
        XCTAssertEqual(targets(), [entered], "the divider it would enter at, and no other")
        split.carrying = nil
        holder.send(SplitWorkspaceContract.dropTargetChanged.token, [.nothing], in: runtime)
        _ = split.places(in: room)
        for _ in 0..<5 {
            runtime.pump.turn()
            await Task.yield()
        }
        XCTAssertEqual(targets(), [], "let go, none")
    }
}

private enum Panel: String, SplitItem, Codable { case intro, guide }

extension SceneKey where Value == SplitLayout<Panel> {
    fileprivate static var desk: Self { Self("desk") }
}

/// The handbook's desk, its layout a state under its scene's key; what it shows, as it is made and as it changes.
private struct Desk: View {
    static var shown: [SplitLayout<Panel>] = []

    @State(sceneKey: .desk) private var layout = Desk.declared()

    static func declared() -> SplitLayout<Panel> {
        SplitLayout(openings: [.init("intro", .intro), .init("guide", .guide)],
                    landscape: .columns(.region("a", title: "A", accepting: .content, content: .group(["intro"])),
                                        .region("b", title: "B", accepting: .content, content: .group(["guide"]))),
                    portrait: .region("a", title: "A", accepting: .content, content: .group(["intro", "guide"])))
    }

    var body: some View {
        SplitWorkspace($layout) { tab in SplitTab(tab.item.rawValue) { Rectangle() } }
            .onCreated { Desk.shown.append(layout) }
            .onChanged(layout) { Desk.shown.append(layout) }
    }
}

extension SplitWorkspacePresentationTests {
    /// A TAB'S CONTENT IGNORING THE TOP REACHES UNDER ITS PANEL'S HEADER, read from the content the author wrote: its
    /// place keeps the header clear; a content saying nothing keeps nothing clear.
    func testATabsContentIgnoringTheTopReachesUnderItsHeader() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab("\(tab.item)") {
                    if tab.item == .a { VStack { Rectangle() }.ignoresSafeArea(.top) } else { VStack { Rectangle() } }
                }
            }
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let split = try XCTUnwrap(holder.splitPresentation)
        _ = split.places(in: Rect(x: 0, y: 0, width: 600, height: 400))
        let surface = try XCTUnwrap(split.surface)
        func groups(_ node: SplitWorkspaceNode) -> [SplitWorkspaceGroup] {
            switch node {
            case .group(let group): [group]
            case .branch(let branch): branch.children.flatMap { groups($0.content) }
            }
        }
        let shown = try XCTUnwrap(arrangement), parts = groups(shown.root)
        XCTAssertEqual(parts.count, 2)
        let (under, clear) = (try XCTUnwrap(parts[0].content), try XCTUnwrap(parts[1].content))
        let (first, second) = (try XCTUnwrap(surface.groups[parts[0].node]), try XCTUnwrap(surface.groups[parts[1].node]))
        // A header here measures nothing (no native view); the depth kept clear is the arithmetic's own test's.
        XCTAssertEqual(surface.places[under]?.y, first.y + shown.inset, "from its panel's top")
        XCTAssertNotNil(surface.clearances[under], "its header kept clear")
        XCTAssertEqual(surface.places[clear]?.y, second.y + shown.inset, "under a header of no height")
        XCTAssertNil(surface.clearances[clear], "a content saying nothing keeps nothing clear")
    }

    /// EACH CONTENT'S SCROLLER IS HANDED WHAT IT KEEPS CLEAR: the header's depth where its content reaches under it,
    /// nothing where it does not - so a content turning back clears its scroller.
    func testEachContentsScrollerIsHandedWhatItKeepsClear() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab("\(tab.item)") {
                    if tab.item == .a {
                        VStack { ScrollView { Rectangle() } }.ignoresSafeArea(.top)
                    } else {
                        VStack { ScrollView { Rectangle() } }
                    }
                }
            }
            // A header here measures nothing (no native view): the room under it is the depth kept clear.
            .headerSpacing(8)
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let split = try XCTUnwrap(holder.splitPresentation)
        _ = split.places(in: Rect(x: 0, y: 0, width: 600, height: 400))
        let handed = split.takeClearances()
        XCTAssertEqual(handed.count, 2, "one scroller for each content")
        XCTAssertTrue(handed.allSatisfy { $0.scroller.type == ScrollViewContract.nodeType })
        XCTAssertEqual(handed.filter { $0.clearance.top == 8 }.count, 1, "the one under its header keeps it clear")
        XCTAssertEqual(handed.filter { $0.clearance == .none }.count, 1, "the other keeps nothing")
    }

    /// A panel's content names the workspace whose header it stands under - which places it again as its safe area
    /// edges change - and nothing within it, nor the workspace, names one.
    func testAPanelsContentNamesTheWorkspaceItStandsUnder() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab("\(tab.item)") { VStack { Rectangle() }.id("content-\(tab.item)") }
            }
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let content = try XCTUnwrap(holder.first(id: .named("content-a")))
        XCTAssertTrue(content.headerWorkspace === holder)
        XCTAssertNil(content.arrangedChildren.first?.headerWorkspace, "a view within the content")
        XCTAssertNil(holder.headerWorkspace, "the workspace")
    }

    /// A page holding a workspace of one group alone seeks no scroller in it - the workspace holds its header beside
    /// its content - so the page's bars and a panel's header never both pad one scroller.
    func testAPageHoldingOneGroupSeeksNoScrollerInIt() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.group([.a])))
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { ScrollView { Rectangle() } } }
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let page = try XCTUnwrap(runtime.tree.root?.first(type: .page))
        XCTAssertNil(page.pageScroller)
    }

    /// A header's edge stands while its content's rows pass under the header - its scroller past its start, as its
    /// host reads it - and the presentation says when that turns, so the host lays the panels out again then alone.
    func testAHeadersEdgeStandsWhileRowsPassUnderIt() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab("\(tab.item)") { VStack { ScrollView { Rectangle() } }.ignoresSafeArea(.top) }
            }
            .headerSpacing(8)
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let split = try XCTUnwrap(holder.splitPresentation)
        var offsets: [ElementID: Double] = [:]
        split.scrollerStanding = { scroller in (Point(x: 0, y: offsets[scroller.id] ?? 0), Point(x: 0, y: 500)) }
        let room = Rect(x: 0, y: 0, width: 600, height: 400)
        let scrollers = holder.arrangedChildren.compactMap(\.pageScroller)
        XCTAssertEqual(scrollers.count, 2)
        @MainActor func edges() -> Int {
            let frames = split.places(in: room)
            return zip(holder.arrangedChildren, frames).filter { $0.0.type == SurfaceContract.nodeType && $0.1?.height == 1 }.count
        }
        XCTAssertEqual(edges(), 0, "at rest no rows pass under a header")
        XCTAssertFalse(split.edgeTurned())

        offsets[scrollers[0].id] = 10
        XCTAssertTrue(split.edgeTurned(), "one turned")
        XCTAssertEqual(edges(), 1, "its header's edge stands")
        XCTAssertFalse(split.edgeTurned(), "and nothing turns while it stays past its start")
        offsets[scrollers[0].id] = 40
        XCTAssertFalse(split.edgeTurned())

        offsets[scrollers[0].id] = 0
        XCTAssertTrue(split.edgeTurned(), "back at its start")
        XCTAssertEqual(edges(), 0)

        // Each scroller under its header is handed a follower its moves call: the panels are laid out again as an
        // edge turns, and only then.
        var follows: [ElementID: @MainActor () -> Void] = [:]
        var laidOut = 0
        split.handClearances({ scroller, _, follow in follows[scroller.id] = follow }, layOut: { laidOut += 1 })
        XCTAssertEqual(follows.count, 2)
        offsets[scrollers[1].id] = 20
        follows[scrollers[1].id]?()
        XCTAssertEqual(laidOut, 1, "its edge turned")
        _ = split.places(in: room)
        follows[scrollers[1].id]?()
        XCTAssertEqual(laidOut, 1, "nothing turned since")
    }

    /// A scroller that kept its header clear and is no longer its content's scroller - the content holds more beside
    /// it - is handed nothing to keep clear once, and then no more.
    func testAScrollerNoLongerAContentsIsHandedNothingToKeepClear() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        let more = State(wrappedValue: false)
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab("\(tab.item)") {
                    VStack {
                        ScrollView { Rectangle() }
                        if more.wrappedValue { Rectangle() }
                    }
                    .ignoresSafeArea(.top)
                }
            }
            .headerSpacing(8)
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let split = try XCTUnwrap(holder.splitPresentation)
        let room = Rect(x: 0, y: 0, width: 600, height: 400)
        _ = split.places(in: room)
        let first = split.takeClearances()
        XCTAssertEqual(first.map(\.clearance.top), [8, 8], "both under their headers")

        more.wrappedValue = true
        runtime.pump.turn()
        _ = split.places(in: room)
        let then = split.takeClearances()
        XCTAssertEqual(then.count, 2, "each scroller once more")
        XCTAssertTrue(then.allSatisfy { $0.clearance == .none }, "with nothing to keep clear")
        XCTAssertEqual(Set(then.map { ObjectIdentifier($0.scroller) }), Set(first.map { ObjectIdentifier($0.scroller) }))

        _ = split.places(in: room)
        XCTAssertTrue(split.takeClearances().isEmpty, "and then no more")
    }

    /// A workspace's header spacing reaches its presentation, followed from a state through the host's channel:
    /// a write of the state is the presentation's next value, with no body described again.
    func testTheHeaderSpacingFollowsItsStateThroughTheChannel() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        let spacing = State(wrappedValue: 4.0)
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }
                .headerSpacing(spacing.projectedValue)
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let split = try XCTUnwrap(holder.splitPresentation)
        XCTAssertEqual(split.headerSpacing, 4)
        XCTAssertNotNil(holder.driven[SplitWorkspaceContract.headerSpacing.token], "a channel follows the state")
        let arrangement = self.arrangement
        spacing.wrappedValue = 10
        runtime.pump.turn()
        XCTAssertEqual(split.headerSpacing, 10, "the state's write reaches the host")
        XCTAssertEqual(self.arrangement, arrangement, "with no panel described again")
    }

    /// The room between panels, a workspace's 8 unless set, follows a bound state through the channel as a split
    /// view's does: the host reads the new thickness with no panel described again.
    func testTheDividerThicknessFollowsItsStateThroughTheChannel() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        let split = try presentation(layout)
        XCTAssertEqual(split.thickness, 8, "a workspace's own unless set")

        let thickness = State(wrappedValue: 4.0)
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }
                .dividerThickness(thickness.projectedValue)
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let bound = try XCTUnwrap(holder.splitPresentation)
        XCTAssertEqual(bound.thickness, 4)
        XCTAssertNotNil(holder.driven[DividedElementContract.dividerThickness.token], "a channel follows the state")
        let arrangement = self.arrangement
        thickness.wrappedValue = 10
        runtime.pump.turn()
        XCTAssertEqual(bound.thickness, 10, "the state's write reaches the host")
        XCTAssertEqual(self.arrangement, arrangement, "with no panel described again")
    }

    /// Dots take a narrower room of their own where no thickness is written; a written one stands over it.
    func testTheDotsTakeANarrowerRoomOfTheirOwn() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        let thickness = State(wrappedValue: Double?.none)
        Renderer.shared.setApplication(OneWindowApplication {
            let dotted = SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }
                .dividerStyle(.dots)
            if let written = thickness.wrappedValue { dotted.dividerThickness(written) } else { dotted }
        })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let split = try XCTUnwrap(holder.splitPresentation)
        XCTAssertEqual(split.thickness, 4, "the dots' own")
        thickness.wrappedValue = 10
        runtime.pump.turn()
        let written = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType)?.splitPresentation)
        XCTAssertEqual(written.thickness, 10, "a written one over it")
    }

    /// The focus coming into a group's content activates that group with one write, so the group typed in is the one
    /// a narrow room shows. Only a change of the group holding it counts: the same holder told again undoes no
    /// choice made since, and the focus leaving, or standing in the active group, writes nothing.
    func testTheFocusComingIntoAGroupsContentActivatesIt() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.a]), .group([.b]))))
        let split = try presentation(layout)
        let groups = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])
        try layout.wrappedValue.activate(groups[0])
        runtime.pump.turn()
        func focus(in group: SplitNodeID?) throws {
            let holder = try group.map { try XCTUnwrap(arrangement?.group($0)?.content) }
            split.focusMoved { $0.id == holder }
            runtime.pump.turn()
        }
        let revision = layout.wrappedValue.revision
        try focus(in: groups[0])
        XCTAssertEqual(layout.wrappedValue.revision, revision, "the active group's own content writes nothing")
        try focus(in: groups[1])
        XCTAssertEqual(layout.wrappedValue.active, groups[1], "the focus activates the group it came into")
        XCTAssertEqual(layout.wrappedValue.revision, revision + 1, "with one write")
        try layout.wrappedValue.activate(groups[0])
        runtime.pump.turn()
        try focus(in: groups[1])
        XCTAssertEqual(layout.wrappedValue.active, groups[0], "the same holder told again undoes no choice")
        try focus(in: nil)
        XCTAssertEqual(layout.wrappedValue.revision, revision + 2, "the focus leaving writes nothing")
        try focus(in: groups[1])
        XCTAssertEqual(layout.wrappedValue.active, groups[1], "coming back activates again")
    }

    /// The focus coming into a maximized group's own content ends no maximization.
    func testTheFocusInAMaximizedGroupKeepsItMaximized() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(regions: .columns(
            .region("one", title: "One", accepting: .content, content: .group([.a])),
            .region("two", title: "Two", accepting: .content, content: .columns(.group([.b]), .group([.c])))
                .maximizationScope())))
        let split = try presentation(layout)
        let one = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0]
        let maximized = layout.wrappedValue.groups(in: layout.wrappedValue.regions[1])[0]
        try layout.wrappedValue.maximize(maximized)
        try layout.wrappedValue.activate(one)
        runtime.pump.turn()
        XCTAssertTrue(layout.wrappedValue.isMaximized(maximized), "a group in a region apart stands beside it")
        let holder = try XCTUnwrap(arrangement?.group(maximized)?.content)
        split.focusMoved { $0.id == holder }
        runtime.pump.turn()
        XCTAssertEqual(layout.wrappedValue.active, maximized)
        XCTAssertTrue(layout.wrappedValue.isMaximized(maximized), "its own content's focus ends nothing")
    }

    /// An on-screen keyboard is no part of the room's proportion: a room it leaves wider than tall keeps the
    /// arrangement shown, and once it goes the room picks again.
    func testTheArrangementStaysWhileAnOnScreenKeyboardStands() async throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(
            openings: [.init("a", .a), .init("b", .b)],
            landscape: .columns(.region("one", title: "One", accepting: .content, content: .group(["a"])),
                                .region("two", title: "Two", accepting: .content, content: .group(["b"]))),
            portrait: .rows(.region("one", title: "One", accepting: .content, content: .group(["a"])),
                            .region("two", title: "Two", accepting: .content, content: .group(["b"])))))
        let split = try presentation(layout)
        // As a host lays the room out: once, and again after what it asked for has landed.
        func settle(in room: Rect) async {
            _ = split.places(in: room)
            for _ in 0..<5 {
                await Task.yield()
                runtime.pump.turn()
            }
            _ = split.places(in: room)
        }
        await settle(in: Rect(x: 0, y: 0, width: 300, height: 600))
        XCTAssertEqual(layout.wrappedValue.variant, .portrait, "a tall room picks the portrait arrangement")
        var keyboard = true
        split.onScreenKeyboardStands = { keyboard }
        await settle(in: Rect(x: 0, y: 0, width: 300, height: 200))
        XCTAssertEqual(layout.wrappedValue.variant, .portrait, "the keyboard's cover turns nothing")
        keyboard = false
        await settle(in: Rect(x: 0, y: 0, width: 300, height: 200))
        XCTAssertEqual(layout.wrappedValue.variant, .landscape, "with the keyboard gone the room picks again")
    }

    /// The handbook's desk keeps its layout under its scene's key: the layout kept comes back laid over today's
    /// declaration as the desk is made, and the room's first pick of an arrangement keeps the same text.
    func testTheHandbooksDeskKeepsItsLayoutForItsScene() async throws {
        var edited = Desk.declared()
        let a = try XCTUnwrap(edited.region(named: "a"))
        let guide = try XCTUnwrap(edited.openTabs.first { $0.item == .guide }?.id)
        try edited.move(.tab(guide), to: .group(edited.groups(in: a)[0]))
        let text = try JSONText.write(edited)
        Desk.shown = []
        _ = OpenScenes.shared.takeSaves()
        Renderer.shared.setApplication(OneWindowApplication { Desk() })
        runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow(restoring: ["desk": .string(text)])
        runtime.pump.turn()
        holder = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let split = try XCTUnwrap(holder.splitPresentation)
        _ = split.places(in: Rect(x: 0, y: 0, width: 800, height: 300))
        for _ in 0..<5 {
            await Task.yield()
            runtime.pump.turn()
        }

        let first = try XCTUnwrap(Desk.shown.first)
        let region = try XCTUnwrap(first.region(named: "a"))
        XCTAssertEqual(first.groups(in: region).map { first.tabs(in: $0).map(\.item) }, [[.intro, .guide]], "as kept")
        let saved = OpenScenes.shared.takeSaves().compactMap { $0.arguments.last?.string }
        XCTAssertTrue(saved.allSatisfy { $0 == text }, "the room's pick keeps the text kept: \(saved.count)")
    }
}

private extension SplitWorkspaceArrangement {
    func group(_ id: SplitNodeID) -> SplitWorkspaceGroup? {
        func find(_ node: SplitWorkspaceNode) -> SplitWorkspaceGroup? {
            switch node {
            case .group(let group): group.node == id ? group : nil
            case .branch(let branch): branch.children.lazy.compactMap { find($0.content) }.first
            }
        }
        return find(root)
    }
}
