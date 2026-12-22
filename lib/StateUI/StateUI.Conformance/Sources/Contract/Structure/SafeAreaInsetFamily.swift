// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SafeAreaInsetContract` on a host: a view written along an edge of another stands there, the other clear of it in
/// the rest of its room, the last written outermost, apart by its spacing or over by less than nothing; around a stack
/// it is the stack's own and stays the element it is as pages come and go.
@_spi(Host) public enum SafeAreaInsetFamily: ConformanceFamily {
    public static let name = "SafeAreaInset"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("standsAloneAlongItsViewsEdge", proves: [VerdictSubject(SafeAreaInsetContract.self)]) { s in
                s.start {
                    Rectangle().fill(.red).id("content")
                        .safeAreaInset(edge: .top, spacing: 0) { Rectangle().fill(.blue).height(40).id("heading") }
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
                try s.settle { try abs(content().y - 30) < 1 }
                s.expect(try content(), Rect(x: 0, y: 30, width: 300, height: 150), within: 1, "over its last ten points")
            },
            ConformanceCase("aStacksInsetStaysItselfAsItsPagesComeAndGo", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [
                VerdictSubject(NavigationStackContract.self), VerdictSubject(PageElementContract.title, on: "Page"),
                VerdictSubject(SafeAreaInsetContract.edge, on: NavigationStackContract.nodeType.name),
            ]) { s in
                let path = State(wrappedValue: [Int]())
                s.start {
                    NavigationStack(path.projectedValue) {
                        PhasePage(title: "Root", log: Received())
                    } destination: { number in
                        PhasePage(title: "Detail \(number)", log: Received())
                    }
                    .safeAreaInset(edge: .bottom, spacing: 0) { Text("Status").id("status") }
                }
                let window = try s.element(ofType: WindowContract.nodeType)
                try s.settle { try s.held(WindowContract.title, on: window) == "Root" }
                let status = try s.element("status")
                try s.settle { try s.place(of: status).height > 0 }
                for (path: next, title: title) in [(path: [7], title: "Detail 7"), (path: [], title: "Root")] {
                    path.wrappedValue = next
                    try s.settle { try s.held(WindowContract.title, on: window) == title }
                    s.expect(try s.held(WindowContract.title, on: window), title, "the page shown")
                    s.expect(try s.element("status") === status, true, "the same inset over \(title)")
                    s.expect(try s.place(of: status).height > 0, true, "standing on the screen over \(title)")
                }
            },
        ]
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

    /// The panel: its content, a rail at the start and a heading at the top, the rail outside where `railOutside`.
    @MainActor @ViewBuilder
    private static func panelView(direction: LayoutDirection, railOutside: Bool) -> some View {
        let content = Rectangle().fill(.red).id("content")
        if railOutside {
            content
                .safeAreaInset(edge: .top, spacing: 0) { Rectangle().fill(.blue).height(20).id("heading") }
                .safeAreaInset(edge: .start, spacing: 0) { Rectangle().fill(.green).width(100).id("rail") }
                .width(300).height(180).id("panel").layoutDirection(direction)
        } else {
            content
                .safeAreaInset(edge: .start, spacing: 0) { Rectangle().fill(.green).width(100).id("rail") }
                .safeAreaInset(edge: .top, spacing: 0) { Rectangle().fill(.blue).height(20).id("heading") }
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
