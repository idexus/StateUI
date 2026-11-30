// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A workspace's groups stand side by side in its panels; a divider gives one neighbor the other's room and the layout
/// records it once.
@_spi(Host) public enum SplitWorkspaceFamily: ConformanceFamily {
    public static let name = "SplitWorkspace"

    public static var cases: [ConformanceCase] {
        [MemberCases.standsAlone(name), arrangesTheGroups, recordsTheDrag, carriesATab, picksTheArrangement]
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
            guard case .branch(let columns)? = arrangement?.root, case .group(let first) = columns.slots[0].content,
                  case .group(let second) = columns.slots[1].content, let place = first.tabs.first,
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
                landscape: .columns(.region("a", title: "A", accepting: .content, content: .group("first", tabs: ["one"])),
                                    .region("b", title: "B", accepting: .content, content: .group("second", tabs: ["two"]))),
                portrait: .region("a", title: "A", accepting: .content, content: .group("both", tabs: ["one", "two"], selected: "two"))))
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
