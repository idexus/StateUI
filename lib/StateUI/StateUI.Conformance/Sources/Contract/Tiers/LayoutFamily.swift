// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `LayoutContract` on a host: a layout cuts what it holds to its outline where it clips and not otherwise, lets a
/// press through where nothing it holds stands where it says so, and standing a page whole runs under what stands over
/// the page - or its panel's header - where it ignores the safe area - the keyboard among it - each case made for
/// every layout.
@_spi(Host) public enum LayoutFamily: ConformanceFamily {
    public static let name = "Layout"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(LayoutContract.self).flatMap { element in
            [
                clipped(element), throughIt(element), underTheBars(element), clearOfTheKeyboard(element),
                underTheHeader(element),
                MemberCases.holds(LayoutContract.clipsContent, on: element, false, then: true),
                MemberCases.holds(LayoutContract.letsInputThrough, on: element, false, then: true),
                bodied(element), unbodied(element),
            ]
        } + [scrollerUnderTheHeader(list: false), scrollerUnderTheHeader(list: false, padded: true),
             scrollerUnderTheHeader(list: true)]
    }

    /// What a layout holds drawn past its edge - moved there, which its arithmetic does not see - shows until the tree
    /// says it clips, and then shows no more.
    @MainActor
    static func clipped(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).cutsWhatItHoldsToItsOutlineWhereItClips", proves: [
            VerdictSubject(LayoutContract.clipsContent, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let clips = State(wrappedValue: false)
            s.start {
                VStack {
                    ZStack {
                        Holding.layout(element, clips: clips.wrappedValue, width: 40, height: 40) {
                            Rectangle()
                                .fill(.red)
                                .width(20)
                                .height(20)
                                .horizontalAlignment(.start)
                                .verticalAlignment(.start)
                                .translationX(30).translationY(30)
                        }
                    }
                    .width(100).height(100).id("room")
                    Button("Clip") { clips.wrappedValue = true }.id("change")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let room = try s.element("room")
            try s.settle { try s.shows(.red, on: room, at: Point(x: 45, y: 45)) }
            s.expect(try s.color(of: room, at: Point(x: 45, y: 45)), shows: .red, "past its edge, shown")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.color(of: room, at: Point(x: 45, y: 45)) == nil }
            s.expect(try s.color(of: room, at: Point(x: 45, y: 45)), nil, "cut once it clips")
            s.expect(try s.color(of: room, at: Point(x: 35, y: 35)), shows: .red, "inside, still shown")
        }
    }

    /// A press on a layout where it holds nothing reaches what stands beneath it once the tree lets input through.
    @MainActor
    static func throughIt(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).letsAPressThroughWhereItHoldsNothing", proves: [
            VerdictSubject(LayoutContract.letsInputThrough, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let through = State(wrappedValue: false)
            s.start {
                VStack {
                    ZStack {
                        Rectangle()
                            .fill(.blue)
                            .id("beneath")
                        Holding.layout(element, through: through.wrappedValue) {
                            Rectangle()
                                .fill(.red)
                                .width(20)
                                .height(20)
                                .horizontalAlignment(.start)
                                .verticalAlignment(.start)
                        }
                    }
                    .width(100).height(100)
                    Button("Through") { through.wrappedValue = true }.id("change")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let beneath = try s.element("beneath")
            s.expect(try s.reaches(beneath, at: Point(x: 60, y: 60)), false, "the layout over it takes the press")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.reaches(beneath, at: Point(x: 60, y: 60)) }
            s.expect(try s.reaches(beneath, at: Point(x: 60, y: 60)), true, "let through where it holds nothing")
        }
    }
}

extension LayoutFamily {
    /// A layout standing a page whole reaches out under what stands over the page - a window's bar, a status bar, a
    /// home indicator - where the tree says it ignores the safe area, its room the larger by it and
    /// holding the one it stood in, and stands back clear of it told to ignore none.
    @MainActor
    static func underTheBars(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).runsUnderWhatStandsOverItsPageWhereItIgnoresTheSafeArea", proves: [
            VerdictSubject(LayoutContract.ignoresSafeArea, on: element),
        ]) { s in
            let edges = State<SafeAreaEdges>(wrappedValue: [])
            let frames = Received<[Double]>()
            s.start {
                Holding.layout(element, ignores: edges.wrappedValue, heard: { frames.values.append($0) }) {
                    Rectangle()
                        .fill(.red)
                }
                .pageTitle("Under")
            }

            // A phone's bars, where the host's test window stands under none.
            try s.standUnderSystemBars(top: 24, bottom: 48)

            // Its room in the window: top, bottom, left, right.
            let room = { () -> [Double]? in
                guard let frame = frames.values.last else { return nil }
                let (corner, size) = (ViewFrameReport.inWindow(frame), ViewFrameReport.size(frame))
                return [corner[1], corner[1] + size[1], corner[0], corner[0] + size[0]]
            }
            s.settle { room() != nil }
            let clear = room() ?? []

            edges.wrappedValue = .all
            s.settle { room() != nil && room() != clear }
            let under = room() ?? []
            let holds = under.count == 4 && clear.count == 4 && under[0] <= clear[0] && under[1] >= clear[1]
                && under[2] <= clear[2] && under[3] >= clear[3]
            s.expect(holds && under != clear, true, "under what stands over it: \(under) around \(clear)")

            edges.wrappedValue = []
            s.settle { room() == clear }
            s.expect(room(), clear, "and clear of it again")
        }
    }
}

extension LayoutFamily {
    /// A layout standing a panel's content whole reaches up under the panel's header where the tree says it ignores
    /// the top of the safe area - its foot where it stood - and stands clear of the header again told to ignore none:
    /// the header is the workspace's own, so on every host alike.
    @MainActor
    static func underTheHeader(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).runsUnderItsPanelsHeaderWhereItIgnoresTheSafeArea", proves: [
            VerdictSubject(LayoutContract.ignoresSafeArea, on: element),
        ], needs: [VerdictSubject(SplitWorkspaceContract.self), VerdictSubject(SplitWorkspaceContract.headerSpacing)]) { s in
            let edges = State<SafeAreaEdges>(wrappedValue: [])
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            let frames = Received<[Double]>()
            // The panels stand at once where they are placed: what is read is where they rest.
            s.start(reducesMotion: true) {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            Holding.layout(element, ignores: edges.wrappedValue, heard: { frames.values.append($0) }) {
                                Rectangle()
                                    .fill(.red)
                            }
                        }
                    }
                    .headerSpacing(8)
                    .width(240).height(200)
                }
            }

            // Its room in the window: top and bottom.
            let room = { () -> [Double]? in
                frames.values.last.map { [ViewFrameReport.inWindow($0)[1], ViewFrameReport.inWindow($0)[1] + ViewFrameReport.size($0)[1]] }
            }
            s.settle { room() != nil }
            let clear = room() ?? [0, 0]

            edges.wrappedValue = [.top]
            s.settle { (room()?[0] ?? clear[0]) < clear[0] - 8 }
            let under = room() ?? clear
            s.expect(under[0] < clear[0] - 8 && abs(under[1] - clear[1]) <= 1, true,
                     "up under the header past its spacing, its foot where it stood: \(under) beside \(clear)")

            edges.wrappedValue = []
            let again = { room().map { zip($0, clear).allSatisfy { abs($0 - $1) <= 1 } } ?? false }
            s.settle { again() }
            s.expect(again(), true, "and clear of it again: \(room() ?? []) beside \(clear)")
        }
    }

    /// A panel's content reaching up under its header keeps its scroller's first row clear of it: the row stands where
    /// it stood with the content clear of the header - a ScrollView's, one its author padded, and a list's alike - each
    /// read where the toolkit placed it in its window. The content is a grid, whose one cell fills it.
    @MainActor
    static func scrollerUnderTheHeader(list: Bool, padded: Bool = false) -> ConformanceCase {
        let scroller = list ? "ItemsView" : padded ? "ScrollViewItsAuthorPads" : "ScrollView"
        let authored = padded ? 6.0 : 0
        return ConformanceCase("Grid.standsTheFirstRowOfA\(scroller)ClearOfItsPanelsHeaderUnderIt", proves: [
            VerdictSubject(LayoutContract.ignoresSafeArea, on: "Grid"),
        ], needs: [
            VerdictSubject(SplitWorkspaceContract.self), VerdictSubject(SplitWorkspaceContract.headerSpacing),
            list ? VerdictSubject(ItemsViewContract.self) : VerdictSubject(ScrollViewContract.self),
        ] + (padded ? [VerdictSubject(PaddingElementContract.padding, on: ScrollViewContract.self)] : [])) { s in
            let edges = State<SafeAreaEdges>(wrappedValue: [])
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            // A list's entry takes its item's identity: the rectangle a row is found by stands within it.
            @MainActor func row(_ item: Int) -> some View {
                VStack {
                    Rectangle()
                        .fill(item == 0 ? .red : .blue)
                        .height(40)
                        .id("row-\(item)")
                }
            }
            // The panels stand at once where they are placed: what is read is where they rest.
            s.start(reducesMotion: true) {
                VStack {
                    SplitWorkspace(layout.projectedValue) { tab in
                        SplitTab(tab.item.rawValue) {
                            Grid {
                                if list {
                                    ItemsView(0..<20) { row($0) }
                                } else {
                                    ScrollView { VStack { ForEach(0..<20) { row($0) } } }
                                        .padding(start: 0, top: authored, end: 0, bottom: 0)
                                }
                            }
                            .ignoresSafeArea(edges.wrappedValue)
                            .id("column")
                        }
                    }
                    .headerSpacing(8)
                    .width(240).height(300)
                }
            }

            // A row's column, which a toolkit gives a view of its own where a rectangle may be drawn by its holder.
            let top = { (name: String) -> Double? in
                (try? s.element(name)).map { $0.id == .named("column") ? $0 : $0.parent ?? $0 }.flatMap { try? s.place(of: $0).y }
            }
            let near = { (one: Double?, other: Double?) -> Bool in one.flatMap { a in other.map { abs(a - $0) <= 1 } } ?? false }
            s.settle { near(top("row-0"), top("column").map { $0 + authored }) }
            let (room, first) = (top("column") ?? 0, top("row-0") ?? 0)
            s.expect(near(first, room + authored), true, "the first row its author's padding into its room: \(first) in \(room)")

            edges.wrappedValue = [.top]
            s.settle { (top("column") ?? room) < room - 8 && near(top("row-0"), first) }
            s.expect((top("column") ?? room) < room - 8 && near(top("row-0"), first), true,
                     "its room up under the header, its first row where it stood: \(top("row-0") ?? 0) beside \(first)")

            edges.wrappedValue = []
            s.settle { near(top("column"), room) && near(top("row-0"), first) }
            s.expect(near(top("column"), room) && near(top("row-0"), first), true, "and clear of it again")
        }
    }
}

extension LayoutFamily {
    /// A layout standing a page whole stands clear of the keyboard docked at the window's foot - its foot as far above
    /// the window's as the keyboard is tall - runs under it where the tree says it ignores the bottom of the safe
    /// area, and stands as it stood once the keyboard goes.
    @MainActor
    static func clearOfTheKeyboard(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsClearOfTheKeyboardOrUnderItWhereItIgnoresTheSafeArea", proves: [
            VerdictSubject(LayoutContract.ignoresSafeArea, on: element),
        ]) { s in
            let edges = State<SafeAreaEdges>(wrappedValue: [])
            let frames = Received<[Double]>()
            s.start {
                Holding.layout(element, ignores: edges.wrappedValue, heard: { frames.values.append($0) }) {
                    Rectangle()
                        .fill(.red)
                }
            }

            // The foot of its room in the window.
            let foot = { () -> Double? in
                frames.values.last.map { ViewFrameReport.inWindow($0)[1] + ViewFrameReport.size($0)[1] }
            }
            s.settle { foot() != nil }
            let alone = foot() ?? 0

            let keyboard = 300.0
            try s.standUnderKeyboard(height: keyboard)
            s.settle { (foot() ?? alone) < alone }
            let clear = foot() ?? alone

            edges.wrappedValue = [.bottom]
            s.settle { (foot() ?? clear) > clear }
            let under = foot() ?? clear
            s.expect(abs(under - clear - keyboard) < 1, true, "clear of the keyboard by its height, \(under - clear) under it")

            edges.wrappedValue = []
            s.settle { foot() == clear }
            s.expect(foot(), clear, "and clear of it again")

            try s.standUnderKeyboard(height: 0)
            s.settle { foot() == alone }
            s.expect(foot(), alone, "and where it stood once the keyboard goes")
        }
    }
}

extension LayoutFamily {
    /// A child a change of its layout moves comes onto its new place as the layout's bodies say: on their spring -
    /// past its place, where the spring is damped below one - though the layout's own motion moves nothing.
    @MainActor
    static func bodied(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aChildComesOntoItsPlaceAsItsBodiesSay", proves: [
            VerdictSubject(LayoutContract.layoutBodies, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let clock = DriverClock()
            let far = State(wrappedValue: false)
            let bodies = LayoutBody.onChange(response: .milliseconds(400), damping: 0.5)
            s.start(clock: clock) {
                VStack {
                    Shifting(element: element, bodies: bodies, law: .none, far: far.projectedValue)
                    Button("Move") { far.wrappedValue = true }.id("move")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            while clock.now < 200 {
                clock.now += 16
                s.frame()
            }
            let start = try s.place(of: s.element("specimen"))
            let moved = { () -> Double in
                guard let place = try? s.place(of: s.element("specimen")) else { return .nan }
                return max(abs(place.x - start.x), abs(place.y - start.y))
            }

            try s.perform(.activate, on: s.element("move"))
            var (first, farthest) = (Double.nan, 0.0)
            while clock.now < 3_400 {
                clock.now += 16
                s.frame()
                if first.isNaN, moved() > 0 { first = moved() }
                farthest = max(farthest, moved())
            }
            s.expect(first < 120, true, "on its way, not there at once: \(first)")
            s.expect(farthest > 161, true, "past its place, on its bodies' spring: \(farthest)")
            s.expect(abs(moved() - 160) < 0.5, true, "and onto it: \(moved())")
        }
    }

    /// A layout whose bodies are none stands a child at its new place at once, though the layout's own motion
    /// would take it there in time.
    @MainActor
    static func unbodied(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aLayoutOfNoBodiesStandsItsChildAtOnce", proves: [
            VerdictSubject(LayoutContract.layoutBodies, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let clock = DriverClock()
            let far = State(wrappedValue: false)
            s.start(clock: clock) {
                VStack {
                    Shifting(
                        element: element, bodies: LayoutBody.none, law: .eased(.milliseconds(600), curve: .linear),
                        far: far.projectedValue)
                    Button("Move") { far.wrappedValue = true }.id("move")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            while clock.now < 200 {
                clock.now += 16
                s.frame()
            }
            let start = try s.place(of: s.element("specimen"))

            try s.perform(.activate, on: s.element("move"))
            for _ in 0..<3 {
                clock.now += 16
                s.frame()
            }
            let place = try s.place(of: s.element("specimen"))
            let moved = max(abs(place.x - start.x), abs(place.y - start.y))
            s.expect(abs(moved - 160) < 0.5, true, "at its place within a frame or two: \(moved)")
        }
    }
}

/// A layout of `element`'s kind, two hundred points square, holding one view of forty at its start - or, once `far`,
/// at its end: a change of the layout that moves the view a hundred and sixty points. Its children are the bodies
/// `bodies`, and its own motion is `law`.
private struct Shifting: View {
    let element: String
    let bodies: LayoutBody
    let law: MotionLaw
    let far: Binding<Bool>

    var body: some View {
        let far = far.wrappedValue
        let edge: Alignment = far ? .end : .start
        let dressing = Dressing([
            Write(LayoutContract.layoutBodies, bodies), Write(VisualElementContract.width, 200),
            Write(VisualElementContract.height, 200), Write(ViewContract.horizontalAlignment, Alignment.start),
            Write(ViewContract.verticalAlignment, Alignment.start),
        ], id: "layout")
        let held = Rectangle()
            .fill(.red)
            .width(40)
            .height(40)
            .horizontalAlignment(edge)
            .verticalAlignment(edge)
            .id("specimen")

        let layout: any View = switch element {
        case "Grid": dressing.dress(Grid { held }.motionLaw(law))
        case "SplitView": dressing.dress(SplitView(.horizontal) { held }.motionLaw(law))
        case "Stack": dressing.dress(HStack { held }.motionLaw(law))
        case "ZStack": dressing.dress(ZStack { held }.motionLaw(law))
        case "MotionLayout":
            dressing.dress(AnyView(
                MotionLayout([0], parameters: State(wrappedValue: 0.0).projectedValue) { _ in
                    Rectangle()
                        .fill(.red)
                        .id("specimen")
                } placements: { _, _ in
                    [Placement(Rect(x: far ? 160 : 0, y: far ? 160 : 0, width: 40, height: 40))]
                }
                .motionLaw(law)))
        default: dressing.dress(VStack { held }.motionLaw(law))
        }
        return AnyView(layout)
    }
}

/// A layout of each kind holding a view, as a layout's cases need it.
@MainActor
enum Holding {
    /// A layout of `element`'s kind holding `content`, clipping, letting input through and ignoring the safe area as
    /// said, as large as said where it is and then at its room's corner, its frames told to `heard`.
    static func layout(
        _ element: String, clips: Bool = false, through: Bool = false, width: Double? = nil, height: Double? = nil,
        ignores: SafeAreaEdges = [], heard: (@MainActor ([Double]) -> Void)? = nil, _ content: () -> any View
    ) -> AnyView {
        let held = AnyView(content())
        var worn: [any Worn] = [
            Write(LayoutContract.clipsContent, clips), Write(LayoutContract.letsInputThrough, through),
            Write(LayoutContract.ignoresSafeArea, ignores),
        ]
        if let heard { worn.append(Hear(ViewContract.layoutFrameChanged, heard)) }
        if let width {
            worn += [Write(VisualElementContract.width, width), Write(ViewContract.horizontalAlignment, Alignment.start)]
        }
        if let height {
            worn += [Write(VisualElementContract.height, height), Write(ViewContract.verticalAlignment, Alignment.start)]
        }
        let dressing = Dressing(worn, id: "layout")
        let layout: any View = switch element {
        case "Grid": dressing.dress(Grid { held })
        case "SplitView": dressing.dress(SplitView(.horizontal) { held })
        case "Stack": dressing.dress(HStack { held })
        case "ZStack": dressing.dress(ZStack { held })
        case "MotionLayout": dressing.dress(AnyView(Specimens.motionLayout(holding: held)))
        default: dressing.dress(VStack { held })
        }
        return AnyView(layout)
    }
}
