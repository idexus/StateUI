// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A workspace's groups stand side by side in its panels; a divider gives one neighbor the other's room and the layout
/// records it once.
@_spi(Host) public enum SplitWorkspaceFamily: ConformanceFamily {
    public static let name = "SplitWorkspace"

    public static var cases: [ConformanceCase] {
        [MemberCases.standsAlone(name), arrangesTheGroups, recordsTheDrag, carriesATab, picksTheArrangement, narrowsTheRoom,
         followsTheFocus, choosesATab, spacesTheHeader, groundsTheHeader, edgesTheHeader(list: false),
         edgesTheHeader(list: true), edgesAStillContent, keepsItsHeight, movesByTheMenu,
         standsTheTools,
         mirrorsAToggle]
    }

    /// A workspace of two groups side by side, each tab's content a rectangle reporting its frame.
    @MainActor
    private static func workspace(_ layout: State<SplitLayout<WorkspaceSpecimen>>,
                                  frames: [WorkspaceSpecimen: Received<[Double]>]) -> some View {
        VStack {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab(tab.item.rawValue) {
                    Rectangle().onEvent(ViewContract.presentationFrameChanged) { frames[tab.item]?.values.append($0) }
                }
            }
            .dividerThickness(8)
            .width(316).height(200)
        }
    }

    @MainActor
    private static var arrangesTheGroups: ConformanceCase {
        ConformanceCase("theGroupsStandSideBySideInTheirPanels", proves: [
            VerdictSubject(SplitWorkspaceContract.self), VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self)]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.columns(.group([.one]), .group([.two]))))
            let frames: [WorkspaceSpecimen: Received<[Double]>] = [.one: Received(), .two: Received()]
            s.start { workspace(layout, frames: frames) }
            let reads = {
                (frames[.one]?.values.last.map(ViewFrameReport.inWindow), frames[.two]?.values.last.map(ViewFrameReport.inWindow),
                 frames[.one]?.values.last.map(ViewFrameReport.size), frames[.two]?.values.last.map(ViewFrameReport.size))
            }
            let apart = { () -> Double? in
                guard let first = reads().0, let second = reads().1 else { return nil }
                return second[0] - first[0]
            }
            s.settle { apart() == 162 && reads().2?.first == 152 }
            s.expect(apart(), 162, "the second panel's content stands a panel and a divider after the first's")
            s.expect(reads().2?.first, 152, "each content fills its panel inside the outline")
            s.expect(reads().3?.first, 152, "and so does the other")
        }
    }

    @MainActor
    private static var recordsTheDrag: ConformanceCase {
        ConformanceCase("aDividerTradesRoomAndTheLayoutRecordsItOnce", proves: [
            VerdictSubject(SplitWorkspaceContract.branchResized),
        ], needs: [
            VerdictSubject(SplitDividerContract.self), VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self),
        ]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.columns(.group([.one]), .group([.two]))))
            let frames: [WorkspaceSpecimen: Received<[Double]>] = [.one: Received(), .two: Received()]
            s.start(clock: DriverClock()) { workspace(layout, frames: frames) }
            let widths = { [frames[.one], frames[.two]].map { $0?.values.last.map(ViewFrameReport.size)?.first } }
            s.settle { widths() == [152, 152] }
            s.expect(widths(), [152, 152], "two equal panels")
            let revision = layout.wrappedValue.revision
            let divider = try s.element(ofType: .splitDivider)
            try s.perform(.pan(by: Point(x: 24, y: 0)), on: divider)
            s.settle { widths() == [176, 128] }
            s.expect(widths(), [176, 128], "the first panel took the room the second gave")
            s.expect(layout.wrappedValue.revision, revision + 1, "one write records the adjustment")
        }
    }
}

extension SplitWorkspaceFamily {
    @MainActor
    private static var carriesATab: ConformanceCase {
        ConformanceCase("aCarriedTabShowsWhereItWouldLandAndLandsThere", proves: [
            VerdictSubject(SplitWorkspaceContract.dropTargetChanged), VerdictSubject(SplitWorkspaceContract.preview),
            VerdictSubject(SplitWorkspaceContract.dropped),
        ], needs: [VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self)]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.columns(.group([.one]), .group([.two]))))
            let frames: [WorkspaceSpecimen: Received<[Double]>] = [.one: Received(), .two: Received()]
            s.start(clock: DriverClock()) { workspace(layout, frames: frames) }
            let widths = { [frames[.one], frames[.two]].map { $0?.values.last.map(ViewFrameReport.size)?.first } }
            s.settle { widths() == [152, 152] }
            let holder = try s.element(ofType: SplitWorkspaceContract.nodeType)
            let arrangement = holder.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:))
            guard case .branch(let columns)? = arrangement?.root, case .group(let first) = columns.children[0].content,
                  case .group(let second) = columns.children[1].content, let place = first.tabs.first,
                  let tab = holder.children.first(where: { $0.id == place }) else { throw CaseHarness.Missing(id: "the first group's tab") }
            let revision = layout.wrappedValue.revision
            try s.perform(.pressDown(at: Point(x: 8, y: 8)), on: tab)
            try s.perform(.drag(to: Point(x: 120, y: 60)), on: tab)
            try s.perform(.drag(to: Point(x: 240, y: 100)), on: tab)
            let focus = { holder.value(SplitWorkspaceContract.preview.token).flatMap(SplitWorkspacePreview.init(memberValue:))?.focus }
            s.settle { focus() == second.node }
            s.expect(focus(), second.node, "while carried, the tab would land in the other group")
            s.expect(layout.wrappedValue.revision, revision, "carrying writes nothing")
            try s.perform(.lift(at: Point(x: 240, y: 100)), on: tab)
            s.settle { widths().first == 314 }
            s.expect(widths().first, 314, "let go, the tab's content fills the one group left")
            s.expect(layout.wrappedValue.revision, revision + 1, "one write moved it")
        }
    }
}

extension SplitWorkspaceFamily {
    @MainActor
    private static var picksTheArrangement: ConformanceCase {
        ConformanceCase("aTallRoomShowsTheLayoutsPortraitArrangement", proves: [
            VerdictSubject(SplitWorkspaceContract.variantChanged),
        ], needs: [VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self)]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(
                openings: [.init("one", .one), .init("two", .two)],
                landscape: .columns(.region("a", title: "A", accepting: .content, content: .group(["one"])),
                                    .region("b", title: "B", accepting: .content, content: .group(["two"]))),
                portrait: .region("a", title: "A", accepting: .content, content: .group(["one", "two"], selected: "two"))))
            let frames: [WorkspaceSpecimen: Received<[Double]>] = [.one: Received(), .two: Received()]
            s.start {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            Rectangle().onEvent(ViewContract.presentationFrameChanged) { frames[tab.item]?.values.append($0) }
                        }
                    }
                    .width(200).height(400)
                }
            }
            let width = { frames[.two]?.values.last.map(ViewFrameReport.size)?.first }
            s.settle { layout.wrappedValue.variant == .portrait && width() == 198 }
            s.expect(layout.wrappedValue.variant, .portrait, "a room taller than wide shows the portrait tree")
            s.expect(width(), 198, "its one group holds the selected tab across the room")
            s.expect(layout.wrappedValue.revision, 0, "showing the other tree edits neither")
        }
    }
}

/// The items a workspace specimen opens.
@_spi(Host) public enum WorkspaceSpecimen: String, SplitItem {
    case one, two
}

extension SplitWorkspaceFamily {
    /// The element of `kind` under `holder` whose words begin with `words`.
    @MainActor
    private static func entry(_ kind: NodeType, _ words: String, under holder: MountedElement?) -> MountedElement? {
        func find(_ element: MountedElement) -> MountedElement? {
            if element.type == kind, case .string(let text)? = element.value(TextElementContract.text.token), text.hasPrefix(words) {
                return element
            }
            return element.children.lazy.compactMap(find).first
        }
        return holder.flatMap(find)
    }

    @MainActor
    private static var narrowsTheRoom: ConformanceCase {
        ConformanceCase("aNarrowRoomShowsTheActivePanelAndChoosesAnother", proves: [
            VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [
            VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self),
            VerdictSubject(ClickElementContract.clicked, on: "MenuItem"),
        ]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.columns(
                .group([.one]).size(.fill, minimum: 150), .group([.two]).size(.fill, minimum: 150))))
            let frames: [WorkspaceSpecimen: Received<[Double]>] = [.one: Received(), .two: Received()]
            s.start {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            Rectangle().onEvent(ViewContract.presentationFrameChanged) { frames[tab.item]?.values.append($0) }
                        }
                    }
                    .width(200).height(200)
                }
            }
            let width = { (item: WorkspaceSpecimen) in frames[item]?.values.last.map(ViewFrameReport.size)?.first }
            s.settle { width(.one) == 198 }
            s.expect(width(.one), 198, "short of two panels' minimums, the active panel takes the room")
            s.expect(layout.wrappedValue.revision, 0, "a narrow room edits nothing")

            let holder = try s.element(ofType: SplitWorkspaceContract.nodeType)
            let arrangement = holder.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:))
            let picker = holder.children.first { $0.id == arrangement?.picker }
            guard let other = entry(MenuItemContract.nodeType, "two", under: picker) else {
                throw CaseHarness.Missing(id: "the picker's entry for the second panel")
            }
            try s.perform(.activate, on: other)
            s.settle { width(.two) == 198 }
            s.expect(width(.two), 198, "the panel chosen takes the room")
            s.expect(layout.wrappedValue.revision, 1, "one write chose it")
        }
    }

    /// The keyboard's focus coming into a field of one panel activates that panel, and moving to the other panel's
    /// field activates that one: the host hears the focus move between two panels of one workspace, both ways.
    @MainActor
    private static var followsTheFocus: ConformanceCase {
        ConformanceCase("theFocusComingIntoAPanelActivatesIt", proves: [
            VerdictSubject(SplitWorkspaceContract.focusEntered),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(FocusElementContract.focus, on: "TextField"),
        ]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.columns(.group([.one]), .group([.two]))))
            let handles: [WorkspaceSpecimen: FocusHandle] = [.one: FocusHandle(), .two: FocusHandle()]
            let typed: [WorkspaceSpecimen: State<String>] = [.one: State(wrappedValue: ""), .two: State(wrappedValue: "")]
            s.start {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            ViewDressing.wearing(TextField(typed[tab.item]!.projectedValue).placeholder(tab.item.rawValue),
                                                 handles[tab.item]!)
                        }
                    }
                    .width(316).height(200)
                    // A button a step, so no run still waiting on its act keeps the next press out.
                    ForEach([("two", WorkspaceSpecimen.two), ("one", .one), ("again", .two)], id: \.0) { step in
                        Button("Focus \(step.0)", policy: .ignoreWhileRunning) { _ = try await handles[step.1]!.focus() }
                            .id(step.0)
                    }
                }
            }
            let groups = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])
            s.expect(layout.wrappedValue.activeGroup(for: .content), groups[0], "the first panel stands active")
            for (button, group) in [("two", groups[1]), ("one", groups[0]), ("again", groups[1])] {
                try s.perform(.activate, on: s.element(button))
                s.settle { layout.wrappedValue.activeGroup(for: .content) == group }
                s.expect(layout.wrappedValue.activeGroup(for: .content), group, "the panel the focus came into is the active one")
            }
            s.expect(layout.wrappedValue.revision, 3, "one write each time")
        }
    }

    /// A panel whose tabs do not all fit its header chooses its tab from their button, standing at a width short of
    /// both tabs, and from the `…` that lists them at a width short of the button too: each choice is one write.
    @MainActor
    private static var choosesATab: ConformanceCase {
        ConformanceCase("aPanelsTabIsChosenFromItsButtonOrItsMenu", proves: [
            VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: "MenuItem"),
            VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self),
        ]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one, .two])))
            let width = State(wrappedValue: 240.0)
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab("A tab named \(tab.item.rawValue)") {
                            Rectangle().onEvent(ViewContract.presentationFrameChanged) { frames.values.append($0) }
                        }
                    }
                    .width(width.projectedValue).height(200)
                }
            }
            let holder = try s.element(ofType: SplitWorkspaceContract.nodeType)
            @MainActor func group() -> SplitWorkspaceGroup? {
                guard case .group(let group)? = holder.value(SplitWorkspaceContract.arrangement.token)
                    .flatMap(SplitWorkspaceArrangement.init(memberValue:))?.root else { return nil }
                return group
            }
            @MainActor func shown() -> WorkspaceSpecimen? {
                layout.wrappedValue.selected(in: layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0])
                    .flatMap { id in layout.wrappedValue.openTabs.first { $0.id == id }?.item }
            }
            @MainActor func room() -> Double { frames.values.last.map(ViewFrameReport.size)?.first ?? 0 }
            s.settle { room() > 200 }
            s.expect(shown(), .one, "the first tab shows")
            for (wide, item) in [(240.0, WorkspaceSpecimen.two), (80.0, .one)] {
                width.wrappedValue = wide
                s.settle { abs(room() - (wide - 2)) < 8 }
                let chooser = wide > 100 ? group()?.tabPicker : group()?.menuWithTabs
                let name = "A tab named \(item.rawValue)"
                guard let entry = entry(MenuItemContract.nodeType, name, under: holder.children.first { $0.id == chooser }) else {
                    throw CaseHarness.Missing(id: "the entry \(name) of a panel's choice of tabs")
                }
                try s.perform(.activate, on: entry)
                s.settle { shown() == item }
                s.expect(shown(), item, "the tab chosen shows")
            }
            s.expect(layout.wrappedValue.revision, 2, "one write each")
        }
    }

    /// The room between a panel's header and its content, followed from a state: the content stands that much lower.
    @MainActor
    private static var spacesTheHeader: ConformanceCase {
        ConformanceCase("theHeaderSpacingStandsBetweenAHeaderAndItsContent", proves: [
            VerdictSubject(SplitWorkspaceContract.headerSpacing),
        ], needs: [VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self)]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            let spacing = State(wrappedValue: 0.0)
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            Rectangle().onEvent(ViewContract.presentationFrameChanged) { frames.values.append($0) }
                        }
                    }
                    .headerSpacing(spacing.projectedValue)
                    .width(240).height(200)
                }
            }
            @MainActor func top() -> Double? { frames.values.last.map(ViewFrameReport.inWindow)?[1] }
            s.settle { top() != nil }
            let flush = top() ?? 0
            spacing.wrappedValue = 12
            s.settle { (top() ?? 0) >= flush + 12 - 0.5 }
            s.expect((top() ?? 0) - flush, 12, "twelve points between the header and its content")
        }
    }

    /// A header's ground stands under its header while the panel's content reaches under it - from the panel's top as
    /// deep as the content keeps clear - and a press on it reaches nothing of the content under it; below it, the
    /// content takes it.
    @MainActor
    private static var groundsTheHeader: ConformanceCase {
        ConformanceCase("aHeadersGroundStandsOverTheContentUnderIt", proves: [
            VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [VerdictSubject(LayoutContract.ignoresSafeArea, on: "Grid")]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            // The panels stand at once where they are placed: what is read is where they rest.
            s.start(reducesMotion: true) {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            Grid {
                                // A row's column: a toolkit gives it a view of its own to place.
                                ScrollView { VStack { ForEach(0..<20) { row in VStack { Rectangle().fill(.blue).height(40) }.id("row-\(row)") } } }
                                    .id("scroller")
                            }
                            .ignoresSafeArea(.top)
                            .id("column")
                        }
                    }
                    .headerSpacing(8)
                    .width(240).height(300)
                }
            }
            let near = { (one: Double, other: Double) in abs(one - other) <= 1 }
            let top = { (name: String) -> Double? in (try? s.element(name)).flatMap { try? s.place(of: $0).y } }
            s.settle { (top("row-0") ?? 0) > (top("column") ?? .infinity) + 8 }
            let (panel, first) = (top("column") ?? 0, top("row-0") ?? 0)
            // The panel's ground stands under the whole panel; the header's, in the band over the content.
            let surfaces = s.elements(ofType: SurfaceContract.nodeType).compactMap { try? s.place(of: $0) }
            s.expect(surfaces.contains { near($0.y, panel) && near($0.height, first - panel) }, true,
                     "a ground from the panel's top to its first row: \(surfaces) for \(panel)...\(first)")

            // The scroller stands from the panel's top: the ground over its top, its rows below.
            let scroller = try s.element("scroller")
            let under = try s.place(of: scroller).y
            s.expect(try s.reaches(scroller, at: Point(x: 20, y: first - under - 4)), false,
                     "a press on the ground reaches nothing under it")
            s.expect(try s.reaches(scroller, at: Point(x: 20, y: first - under + 10)), true, "just below it, the content takes it")
        }
    }

    /// A header's edge stands at the foot of its ground while the content's rows pass under the header - a
    /// ScrollView's or a list's - and not while they stand at their start.
    @MainActor
    private static func edgesTheHeader(list: Bool) -> ConformanceCase {
        ConformanceCase(list ? "aHeadersEdgeStandsWhileAListsRowsPassUnderIt" : "aHeadersEdgeStandsWhileRowsPassUnderIt", proves: [
            VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [
            VerdictSubject(LayoutContract.ignoresSafeArea, on: "Grid"),
            list ? VerdictSubject(ItemsViewContract.self) : VerdictSubject(ScrollViewContract.self),
        ]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            // The panels stand at once where they are placed: what is read is where they rest.
            s.start(reducesMotion: true) {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            Grid {
                                // A row's column: a toolkit gives it a view of its own to place; a list's entry takes
                                // its item's identity, so the row it is found by stands within it.
                                if list {
                                    ItemsView(0..<20) { row in VStack { VStack { Rectangle().fill(.blue).height(40) }.id("row-\(row)") } }
                                        .id("scroller")
                                } else {
                                    ScrollView { VStack { ForEach(0..<20) { row in VStack { Rectangle().fill(.blue).height(40) }.id("row-\(row)") } } }
                                        .id("scroller")
                                }
                            }
                            .ignoresSafeArea(.top)
                            .id("column")
                        }
                    }
                    .headerSpacing(8)
                    .width(240).height(300)
                }
            }
            let near = { (one: Double, other: Double) in abs(one - other) <= 1 }
            let top = { (name: String) -> Double? in (try? s.element(name)).flatMap { try? s.place(of: $0).y } }
            s.settle { (top("row-0") ?? 0) > (top("column") ?? .infinity) + 8 }
            let foot = top("row-0") ?? 0
            // A line standing shown at the ground's foot.
            let edged = {
                s.elements(ofType: SurfaceContract.nodeType).contains { surface in
                    guard let place = try? s.place(of: surface), place.height < 2, near(place.y + place.height, foot) else {
                        return false
                    }
                    return (try? s.held(VisualElementContract.isVisible, on: surface)) != false
                }
            }
            s.expect(edged(), false, "no edge while the rows stand at their start")

            let scroller = try s.element("scroller")
            try s.perform(.scroll(to: Point(x: 0, y: 30)), on: scroller)
            s.settle { edged() }
            s.expect(edged(), true, "an edge as they pass under the header")

            try s.perform(.scroll(to: Point(x: 0, y: 0)), on: scroller)
            s.settle { !edged() }
            s.expect(edged(), false, "and none back at their start")
        }
    }

    /// Content under its header that scrolls nothing stands under it always, so the header's edge stands from the
    /// start.
    @MainActor
    private static var edgesAStillContent: ConformanceCase {
        ConformanceCase("aHeadersEdgeStandsOverContentScrollingNothing", proves: [
            VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [VerdictSubject(LayoutContract.ignoresSafeArea, on: "Grid")]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            let edges = State<SafeAreaEdges>(wrappedValue: [])
            // The panels stand at once where they are placed: what is read is where they rest.
            s.start(reducesMotion: true) {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            Grid { Rectangle().fill(.blue) }.ignoresSafeArea(edges.wrappedValue).id("column")
                        }
                    }
                    .headerSpacing(8)
                    .width(240).height(300)
                }
            }
            let thin = {
                s.elements(ofType: SurfaceContract.nodeType).contains { surface in
                    guard let place = try? s.place(of: surface), place.height > 0, place.height < 2 else { return false }
                    return (try? s.held(VisualElementContract.isVisible, on: surface)) != false
                }
            }
            s.settle { (try? s.element("column")).flatMap { try? s.place(of: $0) } != nil }
            s.expect(thin(), false, "no edge while the content stands below its header")
            edges.wrappedValue = [.top]
            s.settle { thin() }
            s.expect(thin(), true, "an edge once it stands under it")
        }
    }

    /// A workspace standing as tall as its panels ask stands as tall with its content under its header: what the content
    /// keeps clear of the header is room it already has.
    @MainActor
    private static var keepsItsHeight: ConformanceCase {
        ConformanceCase("aWorkspaceStandsAsTallWithItsContentUnderItsHeader", proves: [
            VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [
            VerdictSubject(LayoutContract.ignoresSafeArea, on: "Stack"),
            VerdictSubject(ViewContract.presentationFrameChanged, on: SplitWorkspaceContract.self),
            VerdictSubject(ViewContract.layoutFrameChanged, on: "Stack"),
        ]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            let edges = State<SafeAreaEdges>(wrappedValue: [])
            let frames = Received<[Double]>()
            let rooms = Received<[Double]>()
            // The panels stand at once where they are placed: what is read is where they rest.
            s.start(reducesMotion: true) {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            VStack { ScrollView { VStack { ForEach(0..<3) { _ in Rectangle().fill(.blue).height(40) } } } }
                                .ignoresSafeArea(edges.wrappedValue)
                                .onEvent(ViewContract.layoutFrameChanged) { rooms.values.append($0) }
                        }
                    }
                    .headerSpacing(8)
                    .width(240)
                    .onEvent(ViewContract.presentationFrameChanged) { frames.values.append($0) }
                }
                .verticalAlignment(.start)
            }
            let tall = { frames.values.last.map { ViewFrameReport.size($0)[1] } }
            let top = { rooms.values.last.map { ViewFrameReport.inWindow($0)[1] } }
            s.settle { (tall() ?? 0) > 0 && top() != nil }
            let (clear, below) = (tall() ?? 0, top() ?? 0)
            edges.wrappedValue = [.top]
            // Its content under its header, the workspace as it then stands.
            s.settle { (top() ?? below) < below - 8 }
            s.frame()
            s.expect(tall().map { abs($0 - clear) <= 1 } ?? false, true, "as tall: \(tall() ?? 0) beside \(clear)")
        }
    }

    @MainActor
    private static var movesByTheMenu: ConformanceCase {
        ConformanceCase("aPanelsMenuMovesItsTabAsADropDoes", proves: [
            VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [
            VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self),
            VerdictSubject(ClickElementContract.clicked, on: "MenuItem"),
        ]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.columns(.group([.one]), .group([.two]))))
            let frames: [WorkspaceSpecimen: Received<[Double]>] = [.one: Received(), .two: Received()]
            s.start { workspace(layout, frames: frames) }
            let widths = { [frames[.one], frames[.two]].map { $0?.values.last.map(ViewFrameReport.size)?.first } }
            s.settle { widths() == [152, 152] }
            var expected = layout.wrappedValue
            let groups = expected.regions.flatMap { expected.groups(in: $0) }
            guard let one = expected.tabs(in: groups[0]).first?.id else { throw CaseHarness.Missing(id: "the first tab") }
            try expected.move(.tab(one), to: .group(groups[1]))

            let holder = try s.element(ofType: SplitWorkspaceContract.nodeType)
            let arrangement = holder.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:))
            guard case .branch(let columns)? = arrangement?.root, case .group(let first) = columns.children[0].content,
                  let submenu = entry(MenuContract.nodeType, "", under: holder.children.first { $0.id == first.menu }),
                  let target = entry(MenuItemContract.nodeType, "", under: submenu) else {
                throw CaseHarness.Missing(id: "the first panel's menu of moves")
            }
            try s.perform(.activate, on: target)
            s.settle { widths().first == 314 }
            s.expect(widths().first, 314, "the tab's content stands in the other panel, the one left")
            s.expect(layout.wrappedValue, expected, "the layout a drop on that panel's middle leaves")
        }
    }

    /// A panel's tools stand in its header, a press on one runs its action, and its `…` holds the button as a
    /// command running the same action; words stand in the header alone.
    @MainActor
    private static var standsTheTools: ConformanceCase {
        ConformanceCase("aPanelsToolsStandInItsHeaderAndItsMenu", proves: [
            VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(ClickElementContract.clicked, on: "MenuItem"),
        ]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            let pressed = Received<WorkspaceSpecimen?>()
            s.start {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) { Rectangle() }
                    }
                    .panelToolbar { group in
                        Text("Tools")
                        Button("Reload") { pressed.values.append(group.selected?.item) }
                    }
                    .width(316).height(200)
                }
            }
            let holder = try s.element(ofType: SplitWorkspaceContract.nodeType)
            @MainActor func group() -> SplitWorkspaceGroup? {
                guard case .group(let group)? = holder.value(SplitWorkspaceContract.arrangement.token)
                    .flatMap(SplitWorkspaceArrangement.init(memberValue:))?.root else { return nil }
                return group
            }
            s.settle { group()?.tools != nil }
            let tools = holder.children.first { $0.id == group()?.tools }
            let menu = holder.children.first { $0.id == group()?.menu }
            guard let tool = entry(ButtonContract.nodeType, "Reload", under: tools) else {
                throw CaseHarness.Missing(id: "the panel's tool Reload in its header")
            }
            s.expect(entry(TextContract.nodeType, "Tools", under: tools) != nil, true, "the words stand in the header")
            try s.perform(.activate, on: tool)
            s.settle { pressed.values.count == 1 }
            s.expect(pressed.values, [.one], "a press on the tool runs its action once")

            guard let command = entry(MenuItemContract.nodeType, "Reload", under: menu) else {
                throw CaseHarness.Missing(id: "the tool's command in the panel's …")
            }
            s.expect(entry(MenuItemContract.nodeType, "Tools", under: menu) == nil, true, "the words have no command in the …")
            try s.perform(.activate, on: command)
            s.settle { pressed.values.count == 2 }
            s.expect(pressed.values, [.one, .one], "its command in the … runs the same action once")
            s.expect(layout.wrappedValue.revision, 0, "a tool edits no layout")
        }
    }

    /// A toggle among a panel's tools stands in its `…` as a setting checked as its state holds; choosing it there
    /// turns the state once, its handler hearing the state turned, and the toggle in the header follows - a button,
    /// its form unsaid, whose press turns the state and the entry with it.
    @MainActor
    private static var mirrorsAToggle: ConformanceCase {
        ConformanceCase("aPanelsToggleStandsInItsMenuCheckedAsItsState", proves: [
            VerdictSubject(SplitWorkspaceContract.arrangement),
        ], needs: [
            VerdictSubject(ToggleElementContract.toggled, on: "MenuToggle"),
            VerdictSubject(ToggleElementContract.isOn, on: "MenuToggle"),
            VerdictSubject(ToggleContract.kind),
        ]) { s in
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            let ruler = State(wrappedValue: false)
            let heard = Received<Bool>()
            s.start {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) { Rectangle() }
                    }
                    .panelToolbar { _ in
                        Toggle("Ruler", isOn: ruler.projectedValue).onToggled { _ in heard.values.append(ruler.wrappedValue) }
                    }
                    .width(316).height(200)
                }
            }
            let holder = try s.element(ofType: SplitWorkspaceContract.nodeType)
            @MainActor func group() -> SplitWorkspaceGroup? {
                guard case .group(let group)? = holder.value(SplitWorkspaceContract.arrangement.token)
                    .flatMap(SplitWorkspaceArrangement.init(memberValue:))?.root else { return nil }
                return group
            }
            s.settle { group()?.menu != nil }
            let tools = holder.children.first { $0.id == group()?.tools }
            let menu = holder.children.first { $0.id == group()?.menu }
            guard let toggle = entry(ToggleContract.nodeType, "Ruler", under: tools),
                  let setting = entry(MenuToggleContract.nodeType, "Ruler", under: menu) else {
                throw CaseHarness.Missing(id: "the panel's toggle Ruler in its header and its …")
            }
            let isOn = ToggleElementContract.isOn
            s.expect(try s.held(isOn, on: setting), false, "unchecked as its state holds")
            ruler.wrappedValue = true
            try s.settle { try s.held(isOn, on: setting) == true }
            s.expect(try s.held(isOn, on: setting), true, "checked as its state turned")
            try s.perform(.activate, on: setting)
            s.settle { !heard.values.isEmpty }
            s.expect(ruler.wrappedValue, false, "choosing it turns the state")
            s.expect(heard.values, [false], "its handler heard once, the state already turned")
            try s.settle { try s.held(isOn, on: toggle) == false }
            s.expect(try s.held(isOn, on: toggle), false, "the toggle in the header follows")

            s.expect(try s.held(ToggleContract.kind, on: toggle), .button, "a button among the panel's tools, its form unsaid")
            try s.perform(.toggle, on: toggle)
            s.settle { ruler.wrappedValue }
            s.expect(ruler.wrappedValue, true, "pressing it in the header turns the state")
            try s.settle { try s.held(isOn, on: setting) == true }
            s.expect(try s.held(isOn, on: setting), true, "and its entry in the … follows")
        }
    }
}
