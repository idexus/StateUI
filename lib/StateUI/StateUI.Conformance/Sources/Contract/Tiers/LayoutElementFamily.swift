// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `LayoutElementContract` on a host: a layout cuts what it holds to its outline where it clips and not otherwise, lets a
/// press through where nothing it holds stands where it says so, and standing a page whole runs under what stands over
/// the page where it ignores the safe area, including the keyboard, each case made for
/// every layout.
@_spi(Host) public enum LayoutElementFamily: ConformanceFamily {
    public static let name = "LayoutElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(LayoutElementContract.self).flatMap { element in
            [
                focusWithin(element), clipped(element), throughIt(element), throughItsGround(element),
                throughThoughItHears(element), underTheBars(element), clearOfTheKeyboard(element),
                MemberCases.holds(LayoutElementContract.clipsContent, on: element, false, then: true),
                MemberCases.holds(LayoutElementContract.letsInputThrough, on: element, false, then: true),
                bodied(element), unbodied(element),
            ]
        }
    }

    @MainActor
    static func focusWithin(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).hearsFocusEnteringAndLeavingItsContents", proves: [
            VerdictSubject(LayoutElementContract.focusWithinChanged, on: element),
        ], needs: [VerdictSubject(FocusElementContract.focus, on: "TextField")]) { s in
            let heard = Received<Bool>()
            s.start {
                VStack {
                    Holding.layout(element, focus: { heard.values.append($0) }) {
                        VStack { TextField("").id("first"); TextField("").id("second") }
                    }
                    TextField("").id("outside")
                }
            }
            try s.perform(.focus, on: s.element("outside"))
            s.turn()
            heard.values = []
            try s.perform(.focus, on: s.element("first"))
            s.settle { heard.values == [true] }
            try s.perform(.focus, on: s.element("second"))
            try s.perform(.focus, on: s.element("outside"))
            s.settle { heard.values == [true, false] }
            s.expect(heard.values, [true, false])
        }
    }

    /// What a layout holds drawn past its edge - moved there, which its arithmetic does not see - shows until the tree
    /// says it clips, and then shows no more.
    @MainActor
    static func clipped(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).cutsWhatItHoldsToItsOutlineWhereItClips", proves: [
            VerdictSubject(LayoutElementContract.clipsContent, on: element),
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
                                .alignment(horizontal: .start, vertical: .top)
                                .translationX(30).translationY(30)
                        }
                    }
                    .width(100).height(100).id("room")
                    Button("Clip") { clips.wrappedValue = true }.id("change")
                }
                .alignment(horizontal: .start, vertical: .top)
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
        ConformanceCase("\(element).letsAPressThroughWhereItHoldsNothingAndTakesItOnItsButton", proves: [
            VerdictSubject(LayoutElementContract.letsInputThrough, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let through = State(wrappedValue: false)
            s.start {
                VStack {
                    ZStack {
                        Rectangle()
                            .fill(.blue)
                            .id("beneath")
                        Holding.layout(element, through: through.wrappedValue) {
                            Button("Inside") {}
                                .id("inside")
                                .width(40)
                                .height(30)
                                .alignment(horizontal: .start, vertical: .top)
                        }
                    }
                    .width(100).height(100)
                    Button("Through") { through.wrappedValue = true }.id("change")
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let beneath = try s.element("beneath")
            s.expect(try s.reaches(beneath, at: Point(x: 60, y: 60)), false, "the layout over it takes the press")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.reaches(beneath, at: Point(x: 60, y: 60)) }
            s.expect(try s.reaches(beneath, at: Point(x: 60, y: 60)), true, "let through where it holds nothing")
            s.expect(try s.reaches(s.element("inside"), at: Point(x: 20, y: 15)), true, "and its own button still taken")
        }
    }
}

extension LayoutElementFamily {
    /// A layout with a ground of its own lets a press through where it holds nothing once the tree says so, as one
    /// with none does - its ground still drawn there - and its own button still takes one.
    @MainActor
    static func throughItsGround(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).letsAPressThroughItsGroundWhereItHoldsNothing", proves: [
            VerdictSubject(LayoutElementContract.letsInputThrough, on: element),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(BackgroundElementContract.background, on: element),
        ]) { s in
            let through = State(wrappedValue: false)
            s.start {
                VStack {
                    ZStack {
                        Rectangle()
                            .fill(.blue)
                            .id("beneath")
                        Holding.layout(element, through: through.wrappedValue, ground: .red) {
                            Button("Inside") {}
                                .id("inside")
                                .width(40)
                                .height(30)
                                .alignment(horizontal: .start, vertical: .top)
                        }
                    }
                    .width(100).height(100)
                    Button("Through") { through.wrappedValue = true }.id("change")
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let beneath = try s.element("beneath")
            let layout = try s.element("layout")
            s.expect(try s.reaches(beneath, at: Point(x: 60, y: 60)), false, "the layout's ground takes the press")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.reaches(beneath, at: Point(x: 60, y: 60)) }
            s.expect(try s.reaches(beneath, at: Point(x: 60, y: 60)), true, "let through its ground where it holds nothing")
            s.expect(try s.color(of: layout, at: Point(x: 60, y: 60)), shows: .red, "its ground still drawn there")
            s.expect(try s.reaches(s.element("inside"), at: Point(x: 20, y: 15)), true, "and its own button still taken")
        }
    }

    /// A layout letting presses through lets one through where it holds nothing though it hears taps and offers a menu
    /// there - it hears its own tap, and a press on its empty space runs none of its handlers.
    @MainActor
    static func throughThoughItHears(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).letsAPressThroughWhereItHoldsNothingThoughItHearsTaps", proves: [
            VerdictSubject(LayoutElementContract.letsInputThrough, on: element),
        ], needs: [VerdictSubject(ViewContract.tapped, on: element), VerdictSubject(ViewContract.tapped, on: "Stack")]) { s in
            let tapped = Received<Int>()
            s.start {
                ZStack {
                    Rectangle()
                        .fill(.blue)
                        .id("beneath")
                    Holding.layout(element, through: true) {
                        Text("Inside")
                            .width(40)
                            .height(30)
                            .alignment(horizontal: .start, vertical: .top)
                    }
                    .onTapped { tapped.values.append(1) }
                    .contextMenu { Button("Copy") {} }
                }
                .width(100).height(100)
                .alignment(horizontal: .start, vertical: .top)
            }
            let beneath = try s.element("beneath")
            // A screen reader's press runs the tap a tap runs, with no point to hit: the handler stands on the layout.
            try s.perform(.accessibilityPress, on: s.element("layout"))
            s.settle { tapped.values.count == 1 }
            s.expect(tapped.values.count, 1, "the layout hears its own tap")
            try s.settle { try s.reaches(beneath, at: Point(x: 60, y: 60)) }
            s.expect(try s.reaches(beneath, at: Point(x: 60, y: 60)), true, "let through where it holds nothing")
            s.expect(tapped.values.count, 1, "and the press let through runs none of its handlers")
        }
    }

    /// A layout standing a page whole reaches out under what stands over the page - a window's bar, a status bar, a
    /// home indicator - where the tree says it ignores the safe area, its room the larger by it and
    /// holding the one it stood in, and stands back clear of it told to ignore none.
    @MainActor
    static func underTheBars(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).runsUnderWhatStandsOverItsPageWhereItIgnoresTheSafeArea", proves: [
            VerdictSubject(LayoutElementContract.ignoresSafeArea, on: element),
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

extension LayoutElementFamily {
    /// A layout standing a page whole stands clear of the keyboard docked at the window's foot - its foot as far above
    /// the window's as the keyboard is tall - runs under it where the tree says it ignores the bottom of the safe
    /// area, and stands as it stood once the keyboard goes.
    @MainActor
    static func clearOfTheKeyboard(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsClearOfTheKeyboardOrUnderItWhereItIgnoresTheSafeArea", proves: [
            VerdictSubject(LayoutElementContract.ignoresSafeArea, on: element),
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

extension LayoutElementFamily {
    /// A child a change of its layout moves comes onto its new place as the layout's bodies say: on their spring -
    /// past its place, where the spring is damped below one - though the layout's own motion moves nothing.
    @MainActor
    static func bodied(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aChildComesOntoItsPlaceAsItsBodiesSay", proves: [
            VerdictSubject(LayoutElementContract.layoutBodies, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let clock = DriverClock()
            let far = State(wrappedValue: false)
            let bodies = LayoutBody.onChange(response: .milliseconds(400), damping: 0.5)
            s.start(clock: clock) {
                VStack {
                    Shifting(element: element, bodies: bodies, law: .none, far: far.projectedValue)
                    Button("Move") { far.wrappedValue = true }.id("move")
                }
                .alignment(horizontal: .start, vertical: .top)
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
            VerdictSubject(LayoutElementContract.layoutBodies, on: element),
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
                .alignment(horizontal: .start, vertical: .top)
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
        let across: HorizontalAlignment = far ? .end : .start
        let down: VerticalAlignment = far ? .bottom : .top
        let dressing = Dressing([
            Write(LayoutElementContract.layoutBodies, bodies), Write(VisualElementContract.width, 200),
            Write(VisualElementContract.height, 200), Write(ViewContract.horizontalAlignment, HorizontalAlignment.start),
            Write(ViewContract.verticalAlignment, VerticalAlignment.top),
        ], id: "layout")
        let held = Rectangle()
            .fill(.red)
            .width(40)
            .height(40)
            .alignment(horizontal: across, vertical: down)
            .id("specimen")

        let layout: any View = switch element {
        case "Grid": dressing.dress(Grid { held }.motionLaw(law))
        case "SplitView": dressing.dress(SplitView(.horizontal) { held }.motionLaw(law))
        case "Stack": dressing.dress(HStack { held }.motionLaw(law))
        case "ZStack": dressing.dress(ZStack { held }.motionLaw(law))
        case "Layout":
            dressing.dress(
                Layout([0], parameters: State(wrappedValue: 0.0).projectedValue) { _ in
                    Rectangle()
                        .fill(.red)
                        .id("specimen")
                } placements: { _, _ in
                    [Placement(Rect(x: far ? 160 : 0, y: far ? 160 : 0, width: 40, height: 40))]
                }
                .motionLaw(law))
        default: dressing.dress(VStack { held }.motionLaw(law))
        }
        return AnyView(layout)
    }
}

/// A layout of each kind holding a view, as a layout's cases need it.
@MainActor
enum Holding {
    /// A layout of `element`'s kind holding `content`, clipping, letting input through, on its ground and ignoring
    /// the safe area as said, as large as said where it is and then at its room's corner, its frames told to `heard`.
    static func layout(
        _ element: String, clips: Bool = false, through: Bool = false, ground: Color? = nil, width: Double? = nil,
        height: Double? = nil, ignores: SafeAreaEdges = [], focus: (@MainActor (Bool) -> Void)? = nil,
        heard: (@MainActor ([Double]) -> Void)? = nil, _ content: () -> any View
    ) -> AnyView {
        let held = AnyView(content())
        var worn: [any Worn] = [
            Write(LayoutElementContract.clipsContent, clips), Write(LayoutElementContract.letsInputThrough, through),
            Write(LayoutElementContract.ignoresSafeArea, ignores),
        ]
        if let ground { worn.append(Write(BackgroundElementContract.background, Material.color(ground))) }
        if let focus { worn.append(Hear(LayoutElementContract.focusWithinChanged, focus)) }
        if let heard { worn.append(Hear(ViewContract.layoutFrameChanged, heard)) }
        if let width {
            worn += [Write(VisualElementContract.width, width), Write(ViewContract.horizontalAlignment, HorizontalAlignment.start)]
        }
        if let height {
            worn += [Write(VisualElementContract.height, height), Write(ViewContract.verticalAlignment, VerticalAlignment.top)]
        }
        let dressing = Dressing(worn, id: "layout")
        let layout: any View = switch element {
        case "Grid": dressing.dress(Grid { held })
        case "SplitView": dressing.dress(SplitView(.horizontal) { held })
        case "Stack": dressing.dress(HStack { held })
        case "ZStack": dressing.dress(ZStack { held })
        case "Layout": dressing.dress(Specimens.layout(holding: held))
        default: dressing.dress(VStack { held })
        }
        return AnyView(layout)
    }
}
