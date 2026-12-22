// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SafeAreaInsetContract` on a host: a view written along an edge of another stands there, the other clear of it in
/// the rest of its room, the last written outermost, apart by its spacing or over by less than nothing - each at its
/// exact place in a panel. An arrangement's own insets stand around its pages and stay as they change.
@_spi(Host) public enum SafeAreaInsetFamily: ConformanceFamily {
    public static let name = "SafeAreaInset"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("anInsetLosingARowGivesItsRoomBack", proves: [VerdictSubject(SafeAreaInsetContract.edge)]) { s in
                let noted = State(wrappedValue: true)
                s.start(reducesMotion: true) {
                    Rectangle().fill(.red).id("content")
                        .safeAreaInset(edge: .start) {
                            VStack {
                                if noted.wrappedValue { Rectangle().fill(.green).width(60).height(20) }
                                Rectangle().fill(.blue).width(40).height(20)
                            }
                        }
                        .safeAreaInset(edge: .top) {
                            VStack {
                                if noted.wrappedValue { Rectangle().fill(.green).height(25) }
                                Rectangle().fill(.blue).height(40)
                            }
                        }
                        .width(300).height(180).id("panel")
                }
                let content = { () throws -> Rect in try relative(s, "content") }
                for (note, place) in [(true, Rect(x: 60, y: 65, width: 240, height: 115)),
                                      (false, Rect(x: 40, y: 40, width: 260, height: 140))] {
                    noted.wrappedValue = note
                    try s.settle { try abs(content().y - place.y) < 1 && abs(content().x - place.x) < 1 }
                    s.expect(try content(), place, within: 1, "the content beside its insets, the note \(note ? "there" : "gone")")
                }
            },
            ConformanceCase("standsAloneAlongItsViewsEdge", proves: [VerdictSubject(SafeAreaInsetContract.self)]) { s in
                s.start {
                    Rectangle().fill(.red).id("content")
                        .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(40).id("heading") }
                        .width(300).height(180).id("panel")
                }
                try s.settle { try abs(relative(s, "heading").height - 40) < 1 }
                s.expect(try relative(s, "heading"), Rect(x: 0, y: 0, width: 300, height: 40), within: 1, "along its top")
                s.expect(try relative(s, "content"), Rect(x: 0, y: 40, width: 300, height: 140), within: 1, "the rest")
            },
            panel("aHeadingOutsideARailRunsTheWholeTop", direction: .leftToRight, railOutside: false, expected: [
                "heading": Rect(x: 0, y: 0, width: 300, height: 20), "rail": Rect(x: 0, y: 20, width: 100, height: 160),
                "content": Rect(x: 100, y: 20, width: 200, height: 160),
            ]),
            panel("aRailOutsideAHeadingRunsTheWholeStart", direction: .leftToRight, railOutside: true, expected: [
                "heading": Rect(x: 100, y: 0, width: 200, height: 20), "rail": Rect(x: 0, y: 0, width: 100, height: 180),
                "content": Rect(x: 100, y: 20, width: 200, height: 160),
            ]),
            panel("aHeadingOutsideARailRightToLeft", direction: .rightToLeft, railOutside: false, expected: [
                "heading": Rect(x: 0, y: 0, width: 300, height: 20), "rail": Rect(x: 200, y: 20, width: 100, height: 160),
                "content": Rect(x: 0, y: 20, width: 200, height: 160),
            ]),
            panel("aRailOutsideAHeadingRightToLeft", direction: .rightToLeft, railOutside: true, expected: [
                "heading": Rect(x: 0, y: 0, width: 200, height: 20), "rail": Rect(x: 200, y: 0, width: 100, height: 180),
                "content": Rect(x: 0, y: 20, width: 200, height: 160),
            ]),
            ConformanceCase("anAnchorBetweenInsetsPassesWhatTheOuterLeft", proves: [
                VerdictSubject(SafeAreaInsetContract.edge),
            ]) { s in
                let other = State(wrappedValue: false)
                s.start {
                    ViewScope {
                        if other.wrappedValue { Text("Other") } else {
                            Rectangle().fill(.red).id("content")
                                .safeAreaInset(edge: .top) { Rectangle().fill(.green).height(20).id("inner") }
                        }
                    }
                    .onCreated {}
                    .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(30).id("outer") }
                    .width(300).height(180).id("panel")
                }
                try s.settle { try abs(relative(s, "content").y - 50) < 1 }
                s.expect(try relative(s, "outer"), Rect(x: 0, y: 0, width: 300, height: 30), within: 1, "the outer band")
                s.expect(try relative(s, "inner"), Rect(x: 0, y: 30, width: 300, height: 20), within: 1, "the inner under it")
                s.expect(try relative(s, "content"), Rect(x: 0, y: 50, width: 300, height: 130), within: 1, "the rest")
            },
            ConformanceCase("aHeadingShownAgainOnceItIsGoneTakesItsBandBack", proves: [
                VerdictSubject(SafeAreaInsetContract.edge),
            ], needs: [VerdictSubject(VisualElementContract.isVisible, on: "Rectangle")]) { s in
                let shown = State(wrappedValue: true)
                s.start {
                    Rectangle().fill(.red).id("content")
                        .safeAreaInset(edge: .top) {
                            Rectangle().fill(.blue).height(40).isVisible(shown.wrappedValue).id("heading")
                        }
                        .width(300).height(180).id("panel")
                }
                let heading = try s.element("heading")
                for (top, visible) in [(40.0, true), (0, false), (40, true)] {
                    shown.wrappedValue = visible
                    // A view hidden fades out first: its toolkit hides it once that ends.
                    try s.settle { try s.held(VisualElementContract.isVisible, on: heading) == visible
                        && abs(relative(s, "content").y - top) < 0.5 && abs(relative(s, "content").height - 180 + top) < 0.5 }
                    s.expect(try relative(s, "content"), Rect(x: 0, y: top, width: 300, height: 180 - top), within: 1,
                             "the content under a heading \(visible ? "shown" : "gone")")
                }
            },
            ConformanceCase("anOuterBandTurningMovesTheInnerOnes", proves: [VerdictSubject(SafeAreaInsetContract.edge)]) { s in
                let (height, spacing, shown) = (State(wrappedValue: 20.0), State(wrappedValue: 0.0), State(wrappedValue: true))
                s.start {
                    Rectangle().fill(.red).id("content")
                        .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100).id("rail") }
                        .safeAreaInset(edge: .top, spacing: spacing.wrappedValue) {
                            Rectangle().fill(.blue).height(height.wrappedValue).isVisible(shown.wrappedValue).id("heading")
                        }
                        .width(300).height(180).id("panel")
                }
                let content = { () throws -> Rect in try relative(s, "content") }
                for (top, step) in [(20.0, {}), (40, { height.wrappedValue = 40 }), (50, { spacing.wrappedValue = 10 }),
                                    (0, { shown.wrappedValue = false }), (50, { shown.wrappedValue = true }),
                                    (20, { (height.wrappedValue, spacing.wrappedValue) = (20, 0) })] {
                    step()
                    try s.settle { try abs(content().y - top) < 1 && abs(relative(s, "rail").height - (180 - top)) < 1 }
                    s.expect(try relative(s, "rail"), Rect(x: 0, y: top, width: 100, height: 180 - top), within: 1,
                             "the rail under a band \(top) tall")
                    s.expect(try content(), Rect(x: 100, y: top, width: 200, height: 180 - top), within: 1,
                             "the content under a band \(top) tall")
                }
            },
            ignoring("itsContentRunsUnderTheEdgeItIsWrittenToIgnore", bound: false),
            ignoring("itsContentRunsUnderTheEdgeItsBindingIgnores", bound: true),
            keepsClear(list: false), keepsClear(list: true), stillAsItTurns, asTallAsItsContent, stillAsItLeaves,
            ConformanceCase("itsSpacingStandsTheContentApartOrOverIt", proves: [
                VerdictSubject(SafeAreaInsetContract.spacing),
            ]) { s in
                let spacing = State(wrappedValue: 16.0)
                s.start {
                    Rectangle().fill(.red).id("content")
                        .safeAreaInset(edge: .top, spacing: spacing.wrappedValue) {
                            Rectangle().fill(.blue).height(40).id("heading")
                        }
                        .width(300).height(180).id("panel")
                }
                let content = { () throws -> Rect in try relative(s, "content") }
                try s.settle { try abs(content().y - 56) < 1 }
                s.expect(try content(), Rect(x: 0, y: 56, width: 300, height: 124), within: 1, "apart by its spacing")

                spacing.wrappedValue = -10
                try s.settle { try abs(content().y - 30) < 0.5 && abs(content().height - 150) < 0.5 }
                s.expect(try content(), Rect(x: 0, y: 30, width: 300, height: 150), within: 1, "over its last ten points")
            },
        ] + atAPagesFoot + aroundAnArrangement
    }

    /// A panel 300 by 180 laid out `direction`: a rail 100 wide at the start and a heading 20 tall at the top around
    /// its content, the rail written outside the heading where `railOutside` - each standing at `expected`, by the
    /// panel's own origin.
    @MainActor
    private static func panel(
        _ name: String, direction: LayoutDirection, railOutside: Bool, expected: [String: Rect]
    ) -> ConformanceCase {
        ConformanceCase(name, proves: [VerdictSubject(SafeAreaInsetContract.edge)]) { s in
            s.start { panelView(direction: direction, railOutside: railOutside) }
            try s.settle { try abs(relative(s, "content").width - 200) < 1 }
            for (id, rect) in expected.sorted(by: { $0.key < $1.key }) {
                s.expect(try relative(s, id), rect, within: 1, "\(id) where the panel puts it")
            }
        }
    }

    /// A rail 100 wide inside a heading 20 tall around content ignoring the edges a state says - written in, or
    /// bound where `bound`: the content runs under each band it ignores, and back in as it stops.
    @MainActor
    private static func ignoring(_ name: String, bound: Bool) -> ConformanceCase {
        ConformanceCase(name, proves: [VerdictSubject(SafeAreaInsetContract.edge)]) { s in
            let edges = State(wrappedValue: SafeAreaEdges())
            s.start {
                (bound ? AnyView(ZStack { Rectangle().fill(.red) }.ignoresSafeArea(edges.projectedValue).id("content"))
                    : AnyView(ZStack { Rectangle().fill(.red) }.ignoresSafeArea(edges.wrappedValue).id("content")))
                    .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100).id("rail") }
                    .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(20).id("heading") }
                    .width(300).height(180).id("panel")
            }
            let content = { () throws -> Rect in try relative(s, "content") }
            let steps: [(SafeAreaEdges, Rect)] = [
                ([], Rect(x: 100, y: 20, width: 200, height: 160)), (.top, Rect(x: 100, y: 0, width: 200, height: 180)),
                ([], Rect(x: 100, y: 20, width: 200, height: 160)), (.start, Rect(x: 0, y: 20, width: 300, height: 160)),
                ([], Rect(x: 100, y: 20, width: 200, height: 160)),
            ]
            for (ignored, place) in steps {
                edges.wrappedValue = ignored
                try s.settle { try abs(content().y - place.y) < 1 && abs(content().x - place.x) < 1 }
                s.expect(try content(), place, within: 1, "ignoring \(ignored.rawValue)")
            }
        }
    }

    /// The panel: its content, a rail at the start and a heading at the top, the rail outside where `railOutside`.
    @MainActor @ViewBuilder
    private static func panelView(direction: LayoutDirection, railOutside: Bool) -> some View {
        let content = Rectangle().fill(.red).id("content")
        if railOutside {
            content
                .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(20).id("heading") }
                .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100).id("rail") }
                .width(300).height(180).id("panel").layoutDirection(direction)
        } else {
            content
                .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100).id("rail") }
                .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(20).id("heading") }
                .width(300).height(180).id("panel").layoutDirection(direction)
        }
    }

    /// Where the view `id` stands by the panel's origin.
    @MainActor
    private static func relative(_ s: CaseHarness, _ id: String) throws -> Rect {
        let (panel, view) = (try s.place(of: s.element("panel")), try s.place(of: s.element(id)))
        return Rect(x: view.x - panel.x, y: view.y - panel.y, width: view.width, height: view.height)
    }
}
