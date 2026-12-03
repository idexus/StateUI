// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ViewContract` on a host: where a view stands in its parent - its margin, its alignment, its area in a layered
/// stack, its cell in a grid - as the frame it reports says, StateUI's arithmetic alike on every host; and what it
/// hears of the user's hand - taps counted, a press shown in its pressed look, a screen reader's press, a long press,
/// a pan carrying its states and ending as a swipe, a pinch, the pointer coming, moving, pressing and going, a drag
/// and a drop; each case made for every element wearing the tier. And
/// where a view stands in its window as a scroller's or a list's scroll moves it, and from the safe area at its page's
/// corner; how a view of a motion layout moves as a body following its place; and what a hand does to a number a
/// motion layout's interaction names; and how a view joining a standing layout says where it stands and comes by
/// its transition, one dropped from it goes by it, and one that comes back as it leaves goes on from where it left.
@_spi(Host) public enum ViewFamily: ConformanceFamily {
    public static let name = "View"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(ViewContract.self).flatMap { element in
            [
                margined(element), drawn(element), sampled(element), aligned(element), inArea(element), inCell(element), acrossCells(element), sizedInSplit(element),
                tapped(element), pressedAsAButton(element), longPressed(element), longPressedAfterItsTime(element), panned(element), moved(element), pressedByItself(element), taken(element), held(element), thrown(element), pressTakenAway(element), takenFromTheHand(element), swiped(element), pinched(element), rotated(element), pointed(element),
                dragged(element), droppedOn(element), filesDroppedOn(element), bodied(element), entered(element), joined(element), left(element), returned(element), shared(element), sharedInItsScope(element),
            ]
        } + Specimens.wearing(LayoutContract.self).flatMap { element in
            [sharedIn(element)] + (SettingOut.kinds.contains(element) ? [drawnInFront(element)] : [])
                + (SettingOut.keeping.contains(element)
                    ? [keptForItsPartner(element), eachKeyOwn(element), closedAsItOpens(element), drawnAsOne(element)]
                    : [])
        } + [
            drawnAsOneFromAPlaceDrawnSmaller, scrolledInItsWindow, scrolledInAList, atItsPagesCorner, carriedToItsPlace, onAFirstBaseline, showsItsPress,
            coversABoundLook, pressedByAScreenReader,
        ] + layoutUnderTheHand
    }

    /// A view answering a tap is a button to assistive technology: a screen reader's press on it runs the handler a
    /// tap runs.
    @MainActor
    static var pressedByAScreenReader: ConformanceCase {
        ConformanceCase("Stack.aScreenReadersPressTapsIt", proves: [
            VerdictSubject(ViewContract.tapped, on: "Stack"),
        ]) { s in
            let heard = Received<String>()
            s.start {
                VStack {
                    HStack { Text("Open details") }
                        .accessibilityLabel("Open details")
                        .onTapped { heard.values.append("tapped") }
                        .id("row")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            try s.perform(.accessibilityPress, on: s.element("row"))
            s.settle { heard.values == ["tapped"] }
            s.expect(heard.values, ["tapped"], "the screen reader's press runs the handler a tap runs")
        }
    }

    /// A view answering a tap is pressed as a button is: the look its control state gives a pressed view stands while
    /// the press holds, and letting go gives its own back.
    @MainActor
    static var showsItsPress: ConformanceCase {
        ConformanceCase("ZStack.aPressShowsItsPressedLookWhileItHolds", proves: [
            VerdictSubject(ViewContract.tapped, on: "ZStack"),
        ], needs: [VerdictSubject(BackgroundElementContract.background, on: "ZStack")]) { s in
            s.start {
                VStack {
                    ZStack { Text("Row") }
                        .width(80)
                        .height(40)
                        .background(.steelBlue)
                        .controlState(.pressed) { $0.background(.firebrick) }
                        .onTapped {}
                        .id("row")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let row = try s.element("row")
            let background = { try s.held(BackgroundElementContract.background, on: row) }
            try s.settle { try background() == .color(.steelBlue) }

            try s.perform(.pressDown(at: Point(x: 40, y: 20)), on: row)
            try s.settle { try background() == .color(.firebrick) }
            s.expect(try background(), .color(.firebrick), "its pressed look while the press holds")

            try s.perform(.lift(at: Point(x: 40, y: 20)), on: row)
            try s.settle { try background() == .color(.steelBlue) }
            s.expect(try background(), .color(.steelBlue), "its own look again")
        }
    }

    /// A pressed look over a property a state carries covers it: the native control holds the look while the press
    /// holds - the state written meanwhile included - and the state's value as it lets go; the tap is heard, and the
    /// look never writes the state.
    @MainActor
    static var coversABoundLook: ConformanceCase {
        ConformanceCase("ZStack.aPressedLookCoversABoundBackground", proves: [
            VerdictSubject(ViewContract.tapped, on: "ZStack"),
        ], needs: [VerdictSubject(BackgroundElementContract.background, on: "ZStack")]) { s in
            let (clock, tint, tapped) = (DriverClock(), State(wrappedValue: Color.steelBlue), Received<String>())
            s.start(clock: clock) {
                VStack {
                    ZStack { Text("Row") }
                        .width(80)
                        .height(40)
                        .background(tint.projectedValue)
                        .controlState(.pressed) { $0.background(.firebrick) }
                        .onTapped { tapped.values.append("tapped") }
                        .id("row")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let row = try s.element("row")
            let background = { try s.held(BackgroundElementContract.background, on: row) }
            try s.settle { try background() == .color(.steelBlue) }

            try s.perform(.pressDown(at: Point(x: 40, y: 20)), on: row)
            try s.settle { try background() == .color(.firebrick) }
            s.expect(try background(), .color(.firebrick), "the pressed look covers the state's value")
            s.expect(tint.wrappedValue, .steelBlue, "and the look writes nothing into the state")

            tint.wrappedValue = .gold
            s.frames(of: clock, until: clock.now + 600)
            s.expect(try background(), .color(.firebrick), "and the state written beneath it")
            s.expect(tint.wrappedValue, .gold, "the state the program's alone")

            try s.perform(.lift(at: Point(x: 40, y: 20)), on: row)
            try s.settle { try background() == .color(.gold) }
            s.expect(try background(), .color(.gold), "let go, the state's value as it stands now")
            s.settle { tapped.values == ["tapped"] }
            s.expect(tapped.values, ["tapped"], "the tap heard")
        }
    }

    /// A scroll moves where a view stands in its window, though nothing lays it out anew: its place in its parent
    /// stays.
    @MainActor
    static var scrolledInItsWindow: ConformanceCase {
        ConformanceCase("aScrollMovesWhereAViewStandsInItsWindow", proves: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle"),
        ], needs: [VerdictSubject(ScrollViewContract.self)]) { s in
            let clock = DriverClock()
            let frames = Received<[Double]>()
            s.start(clock: clock) {
                VStack {
                    ScrollView {
                        VStack {
                            Rectangle()
                                .fill(.red)
                                .width(120)
                                .height(60)
                                .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                            Rectangle()
                                .fill(.blue)
                                .width(120)
                                .height(2000)
                        }
                        .horizontalAlignment(.start)
                    }
                    .width(200).height(300).id("scroller")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { !frames.values.isEmpty }
            s.frames(of: clock, until: 400)
            let before = frames.values.last ?? []

            try s.perform(.scroll(to: Point(x: 0, y: 200)), on: s.element("scroller"))
            s.turn()
            s.frames(of: clock, until: 800)
            let moved = ViewFrameReport.inWindow(before, movedUp: 200)
            s.settle { frames.values.last.map(ViewFrameReport.inWindow) == moved }

            s.expect(frames.values.last.map(ViewFrameReport.inWindow), moved, "200 higher in its window")
            s.expect(frames.values.last.map(ViewFrameReport.place), ViewFrameReport.place(before), "where it was in its parent")
        }
    }

    /// A list's scroll moves where an item's view stands in its window, the item's place in its cell kept.
    @MainActor
    static var scrolledInAList: ConformanceCase {
        ConformanceCase("aScrollMovesWhereAnItemStandsInItsWindow", proves: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle"),
        ], needs: [VerdictSubject(ItemsViewContract.self)]) { s in
            let clock = DriverClock()
            let frames = Received<[Double]>()
            s.start(clock: clock) {
                VStack {
                    ItemsView(0..<100) { item in
                        Rectangle()
                            .fill(item == 2 ? .red : .blue)
                            .width(120)
                            .height(60)
                            .onEvent(ViewContract.layoutFrameChanged) { if item == 2 { frames.values.append($0) } }
                    }
                    .width(200).height(300).id("list")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { !frames.values.isEmpty }
            s.frames(of: clock, until: 400)
            let before = frames.values.last ?? []

            try s.perform(.scroll(to: Point(x: 0, y: 100)), on: s.element("list"))
            s.turn()
            s.frames(of: clock, until: 800)
            let moved = ViewFrameReport.inWindow(before, movedUp: 100)
            s.settle { frames.values.last.map(ViewFrameReport.inWindow) == moved }

            s.expect(frames.values.last.map(ViewFrameReport.inWindow), moved, "100 higher in its window")
            s.expect(frames.values.last.map(ViewFrameReport.place), ViewFrameReport.place(before), "where it was in its cell")
        }
    }

    /// The safe area is where a page's content may stand: a view at its page's top corner, under the stack's bar,
    /// stands at the safe area's corner.
    @MainActor
    static var atItsPagesCorner: ConformanceCase {
        ConformanceCase("aViewAtItsPagesCornerStandsAtTheSafeAreasCorner", proves: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle"),
        ], needs: [VerdictSubject(NavigationStackContract.self)]) { s in
            let frames = Received<[Double]>()
            s.start {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    VStack {
                        Rectangle()
                            .fill(.red)
                            .width(120)
                            .height(60)
                            .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                    .pageTitle("Corner")
                } destination: { _ in Text("Below") }
            }

            s.settle { frames.values.last.map(ViewFrameReport.inContent) == [0, 0] }
            s.expect(frames.values.last.map(ViewFrameReport.inContent), [0, 0], "at the safe area's corner, under the bar")
        }
    }

    /// Two lines of words of other sizes in a row, each on its first baseline, rest on one line: the smaller stands
    /// lower by the larger's taller rise above the line - far more than it stands above the larger's foot, which a
    /// row centering them would give alike.
    @MainActor
    static var onAFirstBaseline: ConformanceCase {
        ConformanceCase("wordsOfOtherSizesInARowRestOnOneFirstBaseline", proves: [
            VerdictSubject(ViewContract.verticalAlignment, on: "Text"),
        ], needs: [VerdictSubject(StackContract.self)]) { s in
            s.start {
                VStack {
                    HStack {
                        Text("Total").fontSize(12).verticalAlignment(.firstBaseline).id("small")
                        Text("120").fontSize(40).verticalAlignment(.firstBaseline).id("large")
                    }
                    .spacing(8)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let places = { (try? s.place(of: s.element("small")), try? s.place(of: s.element("large"))) }
            s.settle { places().0.map { $0.height > 0 } ?? false }
            guard case let (small?, large?) = places() else { return s.expect(false, true, "both placed") }

            let above = small.y - large.y
            let below = (large.y + large.height) - (small.y + small.height)
            // The smaller's foot stands within the larger's, never past it, and its top below the larger's top.
            s.expect(below >= -0.5 && above > 0 && above < large.height, true,
                     "within the larger's frame: \(above) above, \(below) below")
            s.expect(above > 2 * below, true, "lower by the larger's rise: \(above) above, \(below) below")
        }
    }

    /// A view of a motion layout following its place as a body lags behind it as the phase moves it, passes it on a
    /// spring damped below 1, and settles onto it.
    @MainActor
    static func bodied(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aBodyFollowingItsPlaceLagsAndSettles", proves: [
            VerdictSubject(ViewContract.layoutBody, on: element),
        ], needs: [VerdictSubject(MotionLayoutContract.self), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let clock = DriverClock()
            let phase = State(wrappedValue: 0.0)
            let laid = Received<Double>()
            let body = LayoutBody.followsLayout(response: .milliseconds(400), damping: 0.5)
            s.start(clock: clock) {
                VStack {
                    MotionLayout([0], parameters: phase.projectedValue) { _ in
                        Specimens.view(element, [
                            Write(VisualElementContract.width, 40), Write(VisualElementContract.height, 40),
                            Write(ViewContract.layoutBody, body),
                        ])
                    } placements: { _, at in
                        laid.values.append(at)
                        return [Placement(Rect(x: at * 100, y: 0, width: 40, height: 40))]
                    }
                    .width(200).height(40)
                    // The place leaps a hundred on.
                    Button("Leap").onClicked { phase.wrappedValue = 1 }.id("leap")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
                .motionLaw(.none, for: phase.projectedValue)
            }
            s.settle { laid.values.last == 0 }
            // Where the host stands it once its frames have laid it out.
            while clock.now < 200 {
                clock.now += 16
                s.frame()
            }
            let start = try s.place(of: s.element("specimen")).x
            let moved = { (try? s.place(of: s.element("specimen")).x).map { $0 - start } ?? .nan }

            // The body is carried by its spring after its place.
            try s.perform(.activate, on: s.element("leap"))
            s.settle { laid.values.last == 1 }
            var (first, farthest) = (moved(), 0.0)
            while clock.now < 3_200 {
                clock.now += 16
                s.frame()
                if first.isNaN { first = moved() }
                farthest = max(farthest, moved())
            }
            s.expect(first < 50, true, "behind its place as it leaps")
            s.expect(farthest > 101, true, "past it, on its spring")
            s.expect(abs(moved() - 100) < 0.5, true, "and onto it")
        }
    }

    /// A view dropped from a layout already standing goes by the exit it declares: the application's no more at
    /// once, the view under it given its place - and, where its holder keeps a view that left, standing in its
    /// window still, deaf to a press, until the exit lands. Where nothing keeps it - a host whose layouts keep
    /// none, a view an engine runs in - it is gone at once.
    @MainActor
    static func left(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aViewLeavingGoesByItsEffect", proves: [
            VerdictSubject(ViewContract.transition, on: element),
        ], needs: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: element), VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle"),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let clock = DriverClock()
            let shown = State(wrappedValue: true)
            let placed = Received<[Double]>()
            let under = Received<[Double]>()
            s.start(clock: clock) {
                VStack {
                    Button("Drop").onClicked { shown.wrappedValue = false }.id("drop")
                    if shown.wrappedValue {
                        reporting(element, placed, [
                            Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                            Write(ViewContract.transition, Transition(enter: .identity, exit: .opacity)),
                        ])
                        .motionLaw(.eased(.milliseconds(600), curve: .linear))
                    }
                    reporting("Rectangle", under, [
                        Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                    ], id: "under")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.frames(of: clock, until: 200)
            s.settle { placed.values.last.map(ViewFrameReport.size) == [120, 40] && under.values.last != nil }
            let leaving = try s.element("specimen")
            let holder = leaving.parent
            let home = placed.values.last.map(ViewFrameReport.place) ?? []
            let stood = try s.place(of: leaving)

            // The clock stands: the view is dropped, and no exit can have moved.
            try s.perform(.activate, on: s.element("drop"))
            s.settle { under.values.last.map(ViewFrameReport.place) == home }
            s.expect(under.values.last.map(ViewFrameReport.place), home, "the view under it is given its place at once")
            s.expect(leaving.lifecycle == .active, false, "and it is the application's no more")

            guard holder?.native.keepsExits == true, !NodeType.engineTypes.contains(leaving.type) else {
                s.expect(leaving.lifecycle == .released, true, "gone at once, where nothing keeps it")
                return
            }
            s.expect(try s.place(of: leaving), stood, "standing in its window still, where it stood")
            s.expect(try s.reaches(leaving, at: Point(x: 60, y: 20)), false, "deaf to a press")

            s.frames(of: clock, until: 1_400)
            s.settle { leaving.lifecycle == .released }
            s.expect(leaving.lifecycle == .released, true, "released as its exit lands")
            s.expect(holder?.presentedChildren.contains { $0 === leaving }, false, "and its holder holds it no more")
        }
    }

    /// A view that comes back under its identity - a number here, which only its patch tells a host - while it is
    /// still leaving goes on from how the leaving one is drawn: another element, the leaving one over, one view
    /// of it standing, and its drawn frame setting out where that one was - not at its entry's effect. Where
    /// nothing keeps a leaving view, it was gone at once.
    @MainActor
    static func returned(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aViewComingBackGoesOnFromWhereItLeft", proves: [
            VerdictSubject(ViewContract.transition, on: element),
        ], needs: [
            VerdictSubject(ViewContract.presentationFrameChanged, on: element),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let clock = DriverClock()
            let shown = State(wrappedValue: true)
            let drawn = Received<[Double]>()
            s.start(clock: clock) {
                VStack {
                    Button("Toggle").onClicked { shown.wrappedValue.toggle() }.id("toggle")
                    if shown.wrappedValue {
                        Specimens.view(element, [
                            Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                            Write(ViewContract.transition, Transition(enter: .translation(x: 80), exit: .translation(x: 40))),
                            Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                        ])
                        .motionLaw(.eased(.milliseconds(600), curve: .linear))
                        .id(7)
                    }
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.frames(of: clock, until: 200)
            s.settle { drawn.values.last.map(ViewFrameReport.size) == [120, 40] }
            let home = drawn.values.last.map(ViewFrameReport.place) ?? []
            let holder = try s.element(ofType: .stack)
            // The view under the button: a number names no element for a case to ask for.
            guard holder.children.count == 2, let leaving = holder.children.last else {
                throw CaseHarness.Missing(id: "the view of id 7")
            }

            try s.perform(.activate, on: s.element("toggle"))
            s.settle { leaving.lifecycle != .active }
            guard holder.native.keepsExits, !NodeType.engineTypes.contains(leaving.type) else {
                s.expect(leaving.lifecycle == .released, true, "gone at once, where nothing keeps it")
                return
            }

            // Half way out: twenty of its exit's forty across.
            s.frames(of: clock, until: 500)
            let heard = drawn.values.count
            try s.perform(.activate, on: s.element("toggle"))
            s.settle { drawn.values.count > heard }
            guard holder.children.count == 2, let back = holder.children.last else {
                throw CaseHarness.Missing(id: "the view of id 7 come back")
            }
            s.expect(back === leaving, false, "another element")
            s.expect(back.id == leaving.id, false, "under a number of its own")
            s.expect(leaving.lifecycle == .released, true, "the leaving one is over")
            s.expect(holder.presentedChildren.count, 2, "the button and one view of it stand")
            let across = drawn.values.dropFirst(heard).first.map { ($0.first ?? .nan) - (home.first ?? .nan) }
            s.expect(across.map { $0.rounded() }, 20, "it sets out where the leaving one was drawn, not at its entry's effect")

            s.frames(of: clock, until: 1_600)
            s.settle { drawn.values.last.map(ViewFrameReport.place) == home }
            s.expect(drawn.values.last.map(ViewFrameReport.place), home, "and onto its place")
        }
    }

    /// A view made with a transition id, in another holder than the one view dropped with it, enters from
    /// where that one was drawn: its first drawn frame is as large as that view was - not its own size, which it
    /// grows to.
    @MainActor
    static func shared(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aViewMadeEntersFromWhereItsPartnerWasDrawn", proves: [
            VerdictSubject(ViewContract.transitionID, on: element),
        ], needs: [
            VerdictSubject(ViewContract.presentationFrameChanged, on: element),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let clock = DriverClock()
            let detailed = State(wrappedValue: false)
            let drawn = Received<[Double]>()
            s.start(clock: clock) {
                VStack {
                    Button("Toggle").onClicked { detailed.wrappedValue.toggle() }.id("toggle")
                    if detailed.wrappedValue {
                        HStack {
                            Specimens.view(element, [
                                Write(VisualElementContract.width, 160), Write(VisualElementContract.height, 80),
                                Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                            ], id: "picture")
                            .transitionID("picture")
                            .motionLaw(.eased(.milliseconds(600), curve: .linear))
                        }
                        .id("detail")
                    } else {
                        Specimens.view(element, [
                            Write(VisualElementContract.width, 40), Write(VisualElementContract.height, 40),
                        ], id: "picture")
                        .transitionID("picture")
                    }
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.frames(of: clock, until: 200)

            try s.perform(.activate, on: s.element("toggle"))
            s.settle { !drawn.values.isEmpty }
            let first = drawn.values.first.map(ViewFrameReport.size) ?? []
            s.expect(first.map { $0.rounded() }, [40, 40], "it sets out as large as its partner was drawn")

            s.frames(of: clock, until: 1_400)
            s.settle { drawn.values.last.map(ViewFrameReport.size) == [160, 80] }
            s.expect(drawn.values.last.map(ViewFrameReport.size), [160, 80], "and grows onto its own place")
        }
    }

    /// A view made with a transition id enters from the view of that id dropped with it only in their scope: named
    /// apart, it comes at its own size; named alike, it sets out as large as its partner was drawn.
    @MainActor
    static func sharedInItsScope(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aViewMadeEntersFromItsPartnerOnlyInTheirScope", proves: [
            VerdictSubject(ViewContract.transitionScope, on: element),
        ], needs: [
            VerdictSubject(ViewContract.transitionID, on: element),
            VerdictSubject(ViewContract.presentationFrameChanged, on: element),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let clock = DriverClock()
            let (detailed, apart) = (State(wrappedValue: false), State(wrappedValue: true))
            let drawn = Received<[Double]>()
            s.start(clock: clock) {
                VStack {
                    Button("Toggle").onClicked { detailed.wrappedValue.toggle() }.id("toggle")
                    if detailed.wrappedValue {
                        HStack {
                            Specimens.view(element, [
                                Write(VisualElementContract.width, 160), Write(VisualElementContract.height, 80),
                                Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                            ], id: "picture")
                            .transitionID("picture")
                            .transitionScope(apart.wrappedValue ? "detail" : "both")
                            .motionLaw(.eased(.milliseconds(600), curve: .linear))
                        }
                        .id("detail")
                    } else {
                        Specimens.view(element, [
                            Write(VisualElementContract.width, 40), Write(VisualElementContract.height, 40),
                        ], id: "picture")
                        .transitionID("picture")
                        .transitionScope(apart.wrappedValue ? "thumbnail" : "both")
                    }
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.frames(of: clock, until: 200)

            try s.perform(.activate, on: s.element("toggle"))
            s.settle { !drawn.values.isEmpty }
            s.expect(drawn.values.first.map(ViewFrameReport.size)?.map { $0.rounded() }, [160, 80],
                     "named apart, it comes at its own size")

            apart.wrappedValue = false
            try s.perform(.activate, on: s.element("toggle"))
            s.frames(of: clock, until: 1_600)
            drawn.values = []
            try s.perform(.activate, on: s.element("toggle"))
            s.settle { !drawn.values.isEmpty }
            s.expect(drawn.values.first.map(ViewFrameReport.size)?.map { $0.rounded() }, [40, 40],
                     "named alike, it sets out as large as its partner was drawn")
        }
    }

    /// A view joining a layout already standing says where that layout puts it, and nothing before: no frame it
    /// was made at, and none of a size it was born with.
    @MainActor
    static func joined(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aViewJoiningSaysWhereItsLayoutPutsItAlone", proves: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let shown = State(wrappedValue: false)
            let placed = Received<[Double]>()
            s.start {
                VStack {
                    Button("Show").onClicked { shown.wrappedValue = true }.id("show")
                    if shown.wrappedValue {
                        reporting(element, placed, [
                            Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                        ])
                    }
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            try s.perform(.activate, on: s.element("show"))
            s.settle { placed.values.last.map(ViewFrameReport.size) == [120, 40] }
            let places = placed.values.map(ViewFrameReport.place)
            s.expect(places.first.map { Array($0.dropFirst(2)) }, [120, 40], "the first it says is its layout's")
            s.expect(Set(places).count, 1, "and it says no other: \(places)")
        }
    }

    /// A view joining a layout already standing comes by the transition it declares: drawn where its entry's effect
    /// moves it as it joins, nearer on every frame of its own motion, and onto its place at the end.
    @MainActor
    static func entered(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aViewJoiningEntersFromItsEffect", proves: [
            VerdictSubject(ViewContract.transition, on: element),
        ], needs: [
            VerdictSubject(ViewContract.presentationFrameChanged, on: element), VerdictSubject(ViewContract.layoutFrameChanged, on: element),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let clock = DriverClock()
            let shown = State(wrappedValue: false)
            let placed = Received<[Double]>()
            let drawn = Received<[Double]>()
            s.start(clock: clock) {
                VStack {
                    Button("Show").onClicked { shown.wrappedValue = true }.id("show")
                    if shown.wrappedValue {
                        reporting(element, placed, [
                            Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                            Write(ViewContract.transition, Transition.symmetric(.translation(x: 80))),
                            Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                        ])
                        .motionLaw(.eased(.milliseconds(600), curve: .linear))
                    }
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            _ = try s.element("show")
            s.frames(of: clock, until: 200)

            // The clock stands: the view has joined, and cannot have moved.
            try s.perform(.activate, on: s.element("show"))
            let laidOut = { (numbers: [Double]) in ViewFrameReport.size(numbers) == [120, 40] }
            s.settle { placed.values.last.map(laidOut) == true && drawn.values.last.map(laidOut) == true }
            let home = placed.values.last.map(ViewFrameReport.place) ?? []
            // How far across from its place the view is drawn, frame by frame, once it is laid out: at its row
            // and its size.
            let entering = {
                drawn.values.filter { ViewFrameReport.place($0).dropFirst() == home.dropFirst() }
                    .map { ($0.first ?? .nan) - (home.first ?? .nan) }
            }
            s.expect(entering().last.map { $0.rounded() }, 80, "drawn where its entry's effect moves it")

            s.frames(of: clock, until: 1_400)
            s.settle { drawn.values.last.map(ViewFrameReport.place) == home }
            let way = entering()
            s.expect(
                way.filter { $0 > 1 && $0 < 79 }.count >= 3, true,
                "on its way under its own motion: \(way.count) heard, \(way.prefix(6).map { ($0 * 10).rounded() / 10 })")
            s.expect(way == way.sorted(by: >), true, "each place nearer than the last")
            s.expect(drawn.values.last.map(ViewFrameReport.place), home, "and onto its place")
            s.expect(placed.values.last.map(ViewFrameReport.place), home, "where its layout put it")
        }
    }

    /// A view stands its margin in from its parent's corner.
    @MainActor
    static func margined(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsInsideItsMargin", proves: [
            VerdictSubject(ViewContract.margin, on: element), VerdictSubject(ViewContract.layoutFrameChanged, on: element),
        ]) { s in
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    reporting(element, frames, [
                        Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                        Write(ViewContract.margin, Insets(start: 10, top: 6, end: 0, bottom: 0)),
                    ])
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            s.settle { frames.values.last.map(ViewFrameReport.place) == [10, 6, 120, 40] }
            s.expect(frames.values.last.map(ViewFrameReport.place), [10, 6, 120, 40], "x, y, width, height in its parent")
        }
    }

    /// A view's two rectangles: a transform of its own moves the one around what is drawn, its corner in the
    /// window with it, and leaves where its layout puts it.
    @MainActor
    static func drawn(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).itsDrawnFrameFollowsItsTransform", proves: [
            VerdictSubject(ViewContract.presentationFrameChanged, on: element),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: element)]) { s in
            let placed = Received<[Double]>()
            let drawn = Received<[Double]>()
            s.start {
                VStack {
                    reporting(element, placed, [
                        Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                        Write(ViewContract.margin, Insets(start: 80, top: 40, end: 0, bottom: 0)),
                        Write(VisualElementContract.scale, 1.5), Write(VisualElementContract.translationX, 10),
                        Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                    ])
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            s.settle {
                drawn.values.last.map(ViewFrameReport.place) == [60, 30, 180, 60]
                    && placed.values.last.map(ViewFrameReport.place) == [80, 40, 120, 40]
            }
            s.expect(
                drawn.values.last.map(ViewFrameReport.place), [60, 30, 180, 60],
                "half as large again about its middle, ten across")
            s.expect(placed.values.last.map(ViewFrameReport.place), [80, 40, 120, 40], "where its layout puts it")
            let corner = placed.values.last.map(ViewFrameReport.inWindow) ?? []
            s.expect(
                drawn.values.last.map(ViewFrameReport.inWindow), corner.count == 2 ? [corner[0] - 20, corner[1] - 10] : [],
                "its corner in the window with it")
        }
    }

    /// A view asked how it stands answers as it is drawn: the rectangle its layout gives it and the one around
    /// what is drawn of it - what its two frame events say - with its own move, scale and opacity.
    @MainActor
    static func sampled(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).itsPresentationIsReadOnDemand", proves: [
            VerdictSubject(ViewContract.presentationSample, on: element),
        ], needs: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: element), VerdictSubject(ViewContract.presentationFrameChanged, on: element),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let handle = PresentationHandle()
            let placed = Received<[Double]>()
            let drawn = Received<[Double]>()
            let read = Received<PresentationSample>()
            s.start {
                VStack {
                    ViewDressing.wearing(reporting(element, placed, [
                        Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                        Write(ViewContract.margin, Insets(start: 80, top: 40, end: 0, bottom: 0)),
                        Write(VisualElementContract.scale, 1.5), Write(VisualElementContract.translationX, 10),
                        Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                    ]), handle)
                    Button("Read").onClicked(policy: .ignoreWhileRunning) {
                        if let sample = try await handle.presentation() { read.values.append(sample) }
                    }
                    .id("read")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle {
                drawn.values.last.map(ViewFrameReport.place) == [60, 30, 180, 60]
                    && placed.values.last.map(ViewFrameReport.place) == [80, 40, 120, 40]
            }

            try s.perform(.activate, on: s.element("read"))
            s.settle { !read.values.isEmpty }
            let sample = read.values.last
            let rounded = { (rect: Rect) in [rect.x, rect.y, rect.width, rect.height].map { $0.rounded() } }
            s.expect(sample.map { rounded($0.layoutFrame) }, [80, 40, 120, 40], "where its layout puts it")
            s.expect(sample.map { rounded($0.presentationFrame) }, [60, 30, 180, 60], "the rectangle around what is drawn of it")
            s.expect(
                sample.map { [$0.translation.x, $0.translation.y, $0.scaleX, $0.scaleY, $0.rotation, $0.opacity] },
                [10, 0, 1.5, 1.5, 0, 1], "and how it is drawn")
        }
    }

    /// A view its layout's motion carries to a new place: the layout's stage hears where it is going, alone and
    /// before the view is there; the presentation's hears the way - and the change that sent it, made through
    /// the layout's handle, is settled once the presentation has said the whole way, not before.
    @MainActor
    static var carriedToItsPlace: ConformanceCase {
        ConformanceCase("aViewCarriedToItsPlaceSaysItsWayToThePresentationAlone", proves: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle"),
            VerdictSubject(ViewContract.presentationFrameChanged, on: "Rectangle"),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let clock = DriverClock()
            let far = State(wrappedValue: false)
            let placed = Received<[Double]>()
            let drawn = Received<[Double]>()
            let settled = Received<PresentationResult>()
            let layout = Control<Stack>()
            s.start(clock: clock) {
                VStack {
                    Carried(far: far.projectedValue, placed: placed, drawn: drawn, handle: layout)
                    Button("Move").onClicked(policy: .ignoreWhileRunning) {
                        let change = try layout.presentationChange { far.wrappedValue = true }
                        settled.values.append(try await change.settled())
                    }
                    .id("move")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { placed.values.last.map(ViewFrameReport.place) == [0, 0, 40, 40] }
            s.frames(of: clock, until: 200)
            let (heard, seen) = (placed.values.count, drawn.values.count)

            // The clock stands: the change is rendered, and the view cannot have moved.
            try s.perform(.activate, on: s.element("move"))
            s.settle { placed.values.last.map(ViewFrameReport.place) == [160, 0, 40, 40] }
            let early = try s.place(of: s.element("specimen"))
            s.expect(placed.values.last.map(ViewFrameReport.place), [160, 0, 40, 40], "where it is going, said")
            s.expect(early.x < 150, true, "before it is there: \(early.x)")
            s.turn()
            s.expect(settled.values, [], "the change is not settled: its view has not set out")

            // Five sixths of the way: the place set out in a layout pass after the patch, and is waited for.
            s.frames(of: clock, until: 700)
            s.turn()
            s.expect(settled.values, [], "nor while the view is on its way")

            s.frames(of: clock, until: 1_400)
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [160, 0, 40, 40] && !settled.values.isEmpty }
            s.expect(settled.values, [.settled], "the change is settled once the view stands")
            let places = Set(placed.values.dropFirst(heard).map(ViewFrameReport.place))
            let way = drawn.values.dropFirst(seen).map { $0.first ?? 0 }
            s.expect(places, [[160, 0, 40, 40]], "the layout's stage hears its destination alone")
            s.expect(
                way.filter { $0 > 1 && $0 < 159 }.count >= 3, true,
                "the presentation's hears the way: \(way.count) heard, \(way.prefix(6).map { ($0 * 10).rounded() / 10 })")
            s.expect(way == way.sorted(), true, "each place further than the last")
            s.expect(drawn.values.last.map(ViewFrameReport.place), [160, 0, 40, 40], "and where it came to")
        }
    }

    /// A view stands where its alignment puts it in the room its parent gives it.
    @MainActor
    static func aligned(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsWhereItsAlignmentPutsIt", proves: [
            VerdictSubject(ViewContract.horizontalAlignment, on: element), VerdictSubject(ViewContract.verticalAlignment, on: element),
            VerdictSubject(ViewContract.layoutFrameChanged, on: element),
        ]) { s in
            let across = Received<[Double]>()
            let down = Received<[Double]>()
            s.start {
                VStack {
                    VStack {
                        reporting(element, across, [
                            Write(VisualElementContract.width, 100), Write(VisualElementContract.height, 20),
                            Write(ViewContract.horizontalAlignment, Alignment.end),
                        ], id: "across")
                    }
                    .width(300)
                    HStack {
                        reporting(element, down, [
                            Write(VisualElementContract.width, 20), Write(VisualElementContract.height, 40),
                            Write(ViewContract.verticalAlignment, Alignment.end),
                        ], id: "down")
                    }
                    .height(100)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            s.settle { across.values.last.map(ViewFrameReport.place)?[0] == 200 && down.values.last.map(ViewFrameReport.place)?[1] == 60 }
            s.expect(across.values.last.map(ViewFrameReport.place)?[0], 200, "at the end of a room 300 wide")
            s.expect(down.values.last.map(ViewFrameReport.place)?[1], 60, "at the end of a room 100 high")
        }
    }

    /// A view in a layered stack stands in its area as in any slot: filling it, in points and then in shares of the
    /// room; at its own size where its alignments say, in an area reaching past the room's top left corner, and that
    /// turned about the room's middle right to left; and no larger than its area, its most stopping it short in the
    /// middle and its least giving way to it. It fills its place across, whatever it does unsaid - a link stands at
    /// its words.
    @MainActor
    static func inArea(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsInItsArea", proves: [
            VerdictSubject(ViewContract.area, on: element), VerdictSubject(ViewContract.layoutFrameChanged, on: element),
        ], needs: [
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            VerdictSubject(ViewContract.horizontalAlignment, on: element), VerdictSubject(ViewContract.verticalAlignment, on: element),
            VerdictSubject(VisualElementContract.width, on: element), VerdictSubject(VisualElementContract.height, on: element),
            VerdictSubject(VisualElementContract.maximumHeight, on: element),
            VerdictSubject(VisualElementContract.minimumWidth, on: element),
            VerdictSubject(VisualElementContract.layoutDirection, on: "ZStack"),
        ]) { s in
            let step = State(wrappedValue: 0)
            let frames = Received<[Double]>()
            let worn: [[any Worn]] = [
                [Write(ViewContract.area, Area.absolute(Rect(x: 10, y: 20, width: 30, height: 40))),
                 Write(ViewContract.horizontalAlignment, Alignment.fill)],
                [Write(ViewContract.area, Area.proportional(Rect(x: 0.5, y: 0.5, width: 0.5, height: 0.5))),
                 Write(ViewContract.horizontalAlignment, Alignment.fill)],
                [Write(ViewContract.area, Area.absolute(Rect(x: -10, y: -5, width: 80, height: 60))),
                 Write(VisualElementContract.width, 30), Write(VisualElementContract.height, 40),
                 Write(ViewContract.horizontalAlignment, Alignment.start), Write(ViewContract.verticalAlignment, Alignment.end)],
                [Write(ViewContract.area, Area.absolute(Rect(x: -10, y: -5, width: 80, height: 60))),
                 Write(VisualElementContract.width, 30), Write(VisualElementContract.height, 40),
                 Write(ViewContract.horizontalAlignment, Alignment.start), Write(ViewContract.verticalAlignment, Alignment.end)],
                [Write(ViewContract.area, Area.absolute(Rect(x: 20, y: 30, width: 40, height: 40))),
                 Write(VisualElementContract.width, 60), Write(VisualElementContract.maximumHeight, 20),
                 Write(ViewContract.horizontalAlignment, Alignment.start)],
                [Write(ViewContract.area, Area.absolute(Rect(x: 0, y: 0, width: 40, height: 40))),
                 Write(VisualElementContract.minimumWidth, 60), Write(ViewContract.horizontalAlignment, Alignment.start)],
            ]
            s.start {
                VStack {
                    ZStack {
                        reporting(element, frames, worn[step.wrappedValue])
                    }
                    .width(200).height(200)
                    .layoutDirection(step.wrappedValue == 3 ? .rightToLeft : .leftToRight)
                    Button("Next").onClicked { step.wrappedValue += 1 }.id("change")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            let places: [([Double], String)] = [
                ([10, 20, 30, 40], "filling it, in points"),
                ([100, 100, 100, 100], "its room's lower right quarter"),
                ([-10, 15, 30, 40], "its own size at its start and its foot, the area past the room's corner"),
                ([180, 15, 30, 40], "the same turned about the room's middle right to left"),
                ([20, 40, 40, 20], "no wider than its area, its most short of it in the middle"),
                ([0, 0, 40, 40], "its least giving way to its area"),
            ]
            for (index, (place, said)) in places.enumerated() {
                if index > 0 { try s.perform(.activate, on: s.element("change")) }
                s.settle { frames.values.last.map(ViewFrameReport.place) == place }
                s.expect(frames.values.last.map(ViewFrameReport.place), place, said)
            }
        }
    }

    /// A view in a grid stands in the cell its column and row name, filling it across whatever it does unsaid.
    @MainActor
    static func inCell(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsInItsCell", proves: [
            VerdictSubject(ViewContract.gridColumn, on: element), VerdictSubject(ViewContract.gridRow, on: element),
            VerdictSubject(ViewContract.layoutFrameChanged, on: element),
        ], needs: [VerdictSubject(ViewContract.horizontalAlignment, on: element)]) { s in
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    Grid {
                        reporting(element, frames, [
                            Write(ViewContract.gridColumn, 1), Write(ViewContract.gridRow, 1),
                            Write(ViewContract.horizontalAlignment, Alignment.fill),
                        ])
                    }
                    .columns(.fixed(40), .fixed(60))
                    .rows(.fixed(30), .fixed(50))
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            s.settle { frames.values.last.map(ViewFrameReport.place) == [40, 30, 60, 50] }
            s.expect(frames.values.last.map(ViewFrameReport.place), [40, 30, 60, 50])
        }
    }

    /// A view in a grid spanning columns and rows stands across them, filling them across whatever it does unsaid.
    @MainActor
    static func acrossCells(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsAcrossTheCellsItSpans", proves: [
            VerdictSubject(ViewContract.gridColumnSpan, on: element), VerdictSubject(ViewContract.gridRowSpan, on: element),
            VerdictSubject(ViewContract.layoutFrameChanged, on: element),
        ], needs: [VerdictSubject(ViewContract.horizontalAlignment, on: element)]) { s in
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    Grid {
                        reporting(element, frames, [
                            Write(ViewContract.gridColumnSpan, 2), Write(ViewContract.gridRowSpan, 2),
                            Write(ViewContract.horizontalAlignment, Alignment.fill),
                        ])
                    }
                    .columns(.fixed(40), .fixed(60))
                    .rows(.fixed(30), .fixed(50))
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            s.settle { frames.values.last.map(ViewFrameReport.place) == [0, 0, 100, 80] }
            s.expect(frames.values.last.map(ViewFrameReport.place), [0, 0, 100, 80])
        }
    }

    /// A quick run of taps is heard once it reaches the count the view asks for, and not before.
    @MainActor
    static func tapped(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aRunOfTapsIsHeardAtItsCount", proves: [
            VerdictSubject(ViewContract.tapped, on: element), VerdictSubject(ViewContract.tapCount, on: element),
        ]) { s in
            let k = Specimens.inputScale(element)
            let heard = Received<String>()
            s.start {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80 * k), Write(VisualElementContract.height, 40 * k),
                        Write(ViewContract.tapCount, 2), HearBare(ViewContract.tapped) { heard.values.append("tapped") },
                    ])
                }
                .horizontalAlignment(.start)
            }
            let view = try s.element("specimen")

            try s.perform(.tap(count: 1), on: view)
            s.turn()
            s.expect(heard.values, [], "one tap is not the two it asks for")
            try s.perform(.tap(count: 2), on: view)
            s.settle { heard.values == ["tapped"] }
            s.expect(heard.values, ["tapped"], "two are")
        }
    }

    /// A press taps as a button does: let go away from the view it taps nothing, and back where it went down before
    /// it lets go it taps.
    @MainActor
    static func pressedAsAButton(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aPressTapsWhereItLetsGoOverTheView", proves: [
            VerdictSubject(ViewContract.tapped, on: element),
        ]) { s in
            let k = Specimens.inputScale(element)
            let heard = Received<String>()
            s.start {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80 * k), Write(VisualElementContract.height, 40 * k),
                        HearBare(ViewContract.tapped) { heard.values.append("tapped") },
                    ])
                }
                .horizontalAlignment(.start)
            }
            let view = try s.element("specimen")

            try s.perform(.pressDown(at: Specimens.inputPoint(element, Point(x: 40, y: 20))), on: view)
            try s.perform(.drag(to: Specimens.inputPoint(element, Point(x: 40, y: 100))), on: view)
            try s.perform(.lift(at: Specimens.inputPoint(element, Point(x: 40, y: 100))), on: view)
            s.turn()
            s.expect(heard.values, [], "let go away from the view: no tap")

            try s.perform(.pressDown(at: Specimens.inputPoint(element, Point(x: 40, y: 20))), on: view)
            try s.perform(.drag(to: Specimens.inputPoint(element, Point(x: 40, y: 100))), on: view)
            try s.perform(.drag(to: Specimens.inputPoint(element, Point(x: 40, y: 20))), on: view)
            try s.perform(.lift(at: Specimens.inputPoint(element, Point(x: 40, y: 20))), on: view)
            s.settle { heard.values == ["tapped"] }
            s.expect(heard.values, ["tapped"], "back over the view before it lets go: a tap")
        }
    }

    /// A long press is heard as one, and its release is no tap; a tap is no long press.
    @MainActor
    static func longPressed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aLongPressIsHeardAndNoTap", proves: [
            VerdictSubject(ViewContract.longPressed, on: element),
        ], needs: [VerdictSubject(ViewContract.tapped, on: element)]) { s in
            let k = Specimens.inputScale(element)
            let heard = Received<String>()
            s.start {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80 * k), Write(VisualElementContract.height, 40 * k),
                        HearBare(ViewContract.longPressed) { heard.values.append("longPressed") },
                        HearBare(ViewContract.tapped) { heard.values.append("tapped") },
                    ])
                }
                .horizontalAlignment(.start)
            }
            let view = try s.element("specimen")

            try s.perform(.longPress, on: view)
            s.settle { heard.values.contains("longPressed") }
            s.expect(heard.values, ["longPressed"], "long-pressed, and its release no tap")
            try s.perform(.tap(count: 1), on: view)
            s.turn()
            s.expect(heard.values.filter { $0 == "longPressed" }, ["longPressed"], "a tap is no long press")
        }
    }

    /// A view's long press waits the time the tree gives it, as its native recognizer holds it, and the time the tree
    /// changes it to.
    @MainActor
    static func longPressedAfterItsTime(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aLongPressWaitsItsTime", proves: [
            VerdictSubject(ViewContract.longPressDuration, on: element),
        ], needs: [VerdictSubject(ViewContract.longPressed, on: element), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let long = State(wrappedValue: false)
            s.start {
                VStack {
                    Button("Longer").onClicked { long.wrappedValue = true }.id("change")
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80), Write(VisualElementContract.height, 40),
                        Write(ViewContract.longPressDuration, long.wrappedValue ? 900 : 700), HearBare(ViewContract.longPressed) {},
                    ])
                }
                .horizontalAlignment(.start)
            }
            let view = try s.element("specimen")
            try s.settle { try s.held(ViewContract.longPressDuration, on: view) == 700 }
            s.expect(try s.held(ViewContract.longPressDuration, on: view), 700, "the time the tree gave")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(ViewContract.longPressDuration, on: view) == 900 }
            s.expect(try s.held(ViewContract.longPressDuration, on: view), 900, "the time the tree changed it to")
        }
    }

    /// A press dragged across a view is heard as it starts, runs and ends - each report how far it came and how fast
    /// it goes, its end where it reached, where the press is in the view's own points. The view stands away from the
    /// window's corner, so a point of the window is no point of the view.
    @MainActor
    static func panned(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aPanIsHeardFromItsStartToItsEnd", proves: [
            VerdictSubject(ViewContract.panUpdated, on: element), VerdictSubject(ViewContract.panTouchCount, on: element),
        ], needs: [VerdictSubject(PaddingElementContract.padding, on: "Stack")]) { s in
            let k = Specimens.inputScale(element)
            let heard = Received<String>()
            let lifted = Received<Point>()
            let began = Received<Point>()
            s.start(clock: DriverClock()) {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 100 * k), Write(VisualElementContract.height, 100 * k),
                        Write(ViewContract.panTouchCount, 1),
                        HearFour(ViewContract.panUpdated) { phase, total, velocity, at in
                            heard.values.append("\(phase) \(Int(total.x)) \(Int(total.y))")
                            began.values.append(Point(x: at.x - total.x, y: at.y - total.y))
                            if phase == .ended { lifted.values.append(velocity) }
                        },
                    ])
                }
                .padding(start: 120, top: 120, end: 0, bottom: 0)
                .horizontalAlignment(.start)
            }

            try s.perform(.pan(by: Point(x: -60, y: 20)), on: s.element("specimen"))
            s.settle { heard.values.last?.hasPrefix("ended") == true }
            s.expect(heard.values.first, "began 0 0", "heard as it begins")
            s.expect(heard.values.contains("changed -60 20"), true, "changed, with how far it went")
            s.expect(heard.values.last, "ended -60 20", "and as it ends, where it reached")
            // How fast is the case's clock's - every step at one time, read over a frame; which way is the hand's.
            s.expect(lifted.values.last.map { $0.x < 0 && $0.y > 0 }, true, "lifted going left and down")
            // Where the press is, less how far it came, is where it began - one place, on the view.
            let start = began.values.first ?? Point(x: -1, y: -1)
            s.expect(began.values.allSatisfy { abs($0.x - start.x) < 1 && abs($0.y - start.y) < 1 }, true,
                     "where the press is moves with it: \(began.values)")
            s.expect((0...100 * k).contains(start.x) && (0...100 * k).contains(start.y), true,
                     "it began on the view, in its own points: \(start)")
        }
    }

    /// The hand over a view moves the state its interaction names - a point a point, the state nothing draws
    /// carried for the hand alone - and let go still, leaves it where it took it.
    @MainActor
    static func moved(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).theHandMovesTheStateItsInteractionNames", proves: [
            VerdictSubject(ViewContract.interaction, on: element),
        ]) { s in
            let (clock, x, shown) = (DriverClock(), State(wrappedValue: 10.0), Received<MotionSample<Double>>())
            s.start(clock: clock) {
                VStack {
                    ViewDressing.moved(Specimens.view(element, [
                        Write(VisualElementContract.width, 100), Write(VisualElementContract.height, 100),
                    ]), across: x.projectedValue)
                    // Where the host shows the state, frame by frame.
                    Text("").engine(sampling: x.projectedValue) { _, sample in
                        shown.values.append(sample)
                        return .wait
                    }
                }
                .horizontalAlignment(.start)
            }
            s.frames(of: clock, until: 64)

            try s.perform(.sweep(by: Point(x: -60, y: 0), velocity: .zero), on: s.element("specimen"))
            s.frames(of: clock, until: clock.now + 320)
            s.expect(x.wrappedValue, -50, "the state moved as far as the hand went, and left there")
            s.expect(shown.values.last?.value, -50, "shown there, standing still")
        }
    }

    /// A press on a view saying its own press draws the view as its effect answers while it stands, and where its
    /// layout puts it once it lifts: no tap comes of it, and no state moves.
    @MainActor
    static func pressedByItself(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aPressDrawsItAsItsEffectAnswers", proves: [
            VerdictSubject(ViewContract.interaction, on: element),
        ], needs: [VerdictSubject(ViewContract.presentationFrameChanged, on: element)]) { s in
            let k = Specimens.inputScale(element)
            let (clock, drawn) = (DriverClock(), Received<[Double]>())
            s.start(clock: clock) {
                VStack {
                    ViewDressing.pressed(Specimens.view(element, [
                        Write(VisualElementContract.width, 100 * k), Write(VisualElementContract.height, 100 * k),
                        Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                    ]))
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [0, 0, 100 * k, 100 * k] }
            let view = try s.element("specimen")

            try s.perform(.pressDown(at: Specimens.inputPoint(element, Point(x: 50, y: 50))), on: view)
            s.frames(of: clock, until: clock.now + 48)
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [12, 0, 100 * k, 100 * k] }
            s.expect(drawn.values.last.map(ViewFrameReport.place), [12, 0, 100 * k, 100 * k], "drawn as its effect answers")

            try s.perform(.lift(at: Specimens.inputPoint(element, Point(x: 50, y: 50))), on: view)
            s.frames(of: clock, until: clock.now + 48)
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [0, 0, 100 * k, 100 * k] }
            s.expect(drawn.values.last.map(ViewFrameReport.place), [0, 0, 100 * k, 100 * k], "where its layout puts it again")
        }
    }

    /// The hand takes a view saying its own drag: the view stays under the hand as far as it goes, and stands
    /// where its layout puts it once let go.
    @MainActor
    static func taken(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).theHandTakesTheViewItself", proves: [
            VerdictSubject(ViewContract.interaction, on: element),
        ], needs: [VerdictSubject(ViewContract.presentationFrameChanged, on: element)]) { s in
            let (clock, drawn) = (DriverClock(), Received<[Double]>())
            s.start(clock: clock) {
                VStack {
                    ViewDressing.taken(Specimens.view(element, [
                        Write(VisualElementContract.width, 100), Write(VisualElementContract.height, 100),
                        Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                    ]))
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [0, 0, 100, 100] }
            let view = try s.element("specimen")

            try s.perform(.pressDown(at: Point(x: 50, y: 50)), on: view)
            try s.perform(.drag(to: Point(x: 80, y: 70)), on: view)
            s.frames(of: clock, until: clock.now + 48)
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [30, 20, 100, 100] }
            s.expect(drawn.values.last.map(ViewFrameReport.place), [30, 20, 100, 100], "under the hand")

            try s.perform(.lift(at: Point(x: 80, y: 70)), on: view)
            s.frames(of: clock, until: clock.now + 48)
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [0, 0, 100, 100] }
            s.expect(drawn.values.last.map(ViewFrameReport.place), [0, 0, 100, 100], "let go: where its layout puts it")
        }
    }

    /// A view the hand takes by its own drag is told so as the drag takes it and once as it is let go - and nothing
    /// for the hand's moves between.
    @MainActor
    static func held(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aViewTheHandHoldsIsToldTakenAndLetGo", proves: [
            VerdictSubject(ViewContract.heldChanged, on: element),
        ], needs: [VerdictSubject(ViewContract.interaction, on: element)]) { s in
            let (clock, told) = (DriverClock(), Received<Bool>())
            s.start(clock: clock) {
                VStack {
                    ViewDressing.taken(Specimens.view(element, [
                        Write(VisualElementContract.width, 100), Write(VisualElementContract.height, 100),
                        Hear(ViewContract.heldChanged) { held in told.values.append(held) },
                    ]))
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let view = try s.element("specimen")

            try s.perform(.pressDown(at: Point(x: 50, y: 50)), on: view)
            try s.perform(.drag(to: Point(x: 70, y: 60)), on: view)
            try s.perform(.drag(to: Point(x: 80, y: 70)), on: view)
            s.frames(of: clock, until: clock.now + 48)
            s.settle { told.values == [true] }
            s.expect(told.values, [true], "taken once, however the hand moves")

            try s.perform(.lift(at: Point(x: 80, y: 70)), on: view)
            s.frames(of: clock, until: clock.now + 48)
            s.settle { told.values == [true, false] }
            s.expect(told.values, [true, false], "let go once")
        }
    }

    /// A view whose drag says a dismissal, thrown past its threshold, flies on out of the room that holds it and is
    /// told once it has left - the way it went - and, nobody removing it, stands where its layout puts it again.
    @MainActor
    static func thrown(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aViewThrownAwayIsToldAndComesBackWhereNobodyRemovesIt", proves: [
            VerdictSubject(ViewContract.dismissed, on: element),
        ], needs: [
            VerdictSubject(ViewContract.interaction, on: element), VerdictSubject(ViewContract.presentationFrameChanged, on: element),
        ]) { s in
            let (clock, drawn, told) = (DriverClock(), Received<[Double]>(), Received<String>())
            s.start(clock: clock) {
                VStack {
                    ViewDressing.thrown(Specimens.view(element, [
                        Write(VisualElementContract.width, 100), Write(VisualElementContract.height, 100),
                        Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                        HearTwo(ViewContract.dismissed) { direction, _ in told.values.append("\(direction)") },
                    ]))
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [0, 0, 100, 100] }
            let view = try s.element("specimen")

            // Forty points up, past its thirty: let go, it flies on until none of it is left in the room.
            try s.perform(.pressDown(at: Point(x: 50, y: 50)), on: view)
            try s.perform(.drag(to: Point(x: 50, y: 10)), on: view)
            s.frames(of: clock, until: clock.now + 48)
            s.turn()
            s.expect(told.values, [], "under the hand: nothing told")
            try s.perform(.lift(at: Point(x: 50, y: 10)), on: view)
            s.frames(of: clock, until: clock.now + 1_000)
            s.settle { told.values == ["up"] }
            s.expect(told.values, ["up"], "told once it has left the room, the way it went")

            // Its handler ended out of any frame: the frames after it show the view back.
            s.settle {
                clock.now += 16
                s.frame()
                return drawn.values.last.map(ViewFrameReport.place) == [0, 0, 100, 100]
            }
            s.expect(drawn.values.last.map(ViewFrameReport.place), [0, 0, 100, 100], "nobody removed it: at its place again")
        }
    }

    /// A press the platform takes away taps nothing, though it stood over the view; the next press taps as ever.
    @MainActor
    static func pressTakenAway(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aPressTakenAwayTapsNothing", proves: [
            VerdictSubject(ViewContract.tapped, on: element),
        ]) { s in
            let k = Specimens.inputScale(element)
            let heard = Received<String>()
            s.start {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80 * k), Write(VisualElementContract.height, 40 * k),
                        HearBare(ViewContract.tapped) { heard.values.append("tapped") },
                    ])
                }
                .horizontalAlignment(.start)
            }
            let view = try s.element("specimen")

            try s.perform(.pressDown(at: Specimens.inputPoint(element, Point(x: 40, y: 20))), on: view)
            try s.perform(.cancelPress, on: view)
            s.turn()
            s.expect(heard.values, [], "taken away over the view: no tap")

            try s.perform(.pressDown(at: Specimens.inputPoint(element, Point(x: 40, y: 20))), on: view)
            try s.perform(.lift(at: Specimens.inputPoint(element, Point(x: 40, y: 20))), on: view)
            s.settle { heard.values == ["tapped"] }
            s.expect(heard.values, ["tapped"], "and the next press taps")
        }
    }

    /// A view the platform takes from the hand past its dismissal's threshold is not dismissed, as one let go
    /// there is: it stands where its layout puts it again, and nobody is told.
    @MainActor
    static func takenFromTheHand(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aViewTakenFromTheHandIsNotDismissed", proves: [
            VerdictSubject(ViewContract.interaction, on: element),
        ], needs: [
            VerdictSubject(ViewContract.dismissed, on: element), VerdictSubject(ViewContract.presentationFrameChanged, on: element),
        ]) { s in
            let (clock, drawn, told) = (DriverClock(), Received<[Double]>(), Received<String>())
            s.start(clock: clock) {
                VStack {
                    ViewDressing.thrown(Specimens.view(element, [
                        Write(VisualElementContract.width, 100), Write(VisualElementContract.height, 100),
                        Hear(ViewContract.presentationFrameChanged) { numbers in drawn.values.append(numbers) },
                        HearTwo(ViewContract.dismissed) { direction, _ in told.values.append("\(direction)") },
                    ]))
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [0, 0, 100, 100] }
            let view = try s.element("specimen")

            // Forty points up, past its thirty - where a hand letting go dismisses it.
            try s.perform(.pressDown(at: Point(x: 50, y: 50)), on: view)
            try s.perform(.drag(to: Point(x: 50, y: 10)), on: view)
            s.frames(of: clock, until: clock.now + 48)
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [0, -40, 100, 100] }
            s.expect(drawn.values.last.map(ViewFrameReport.place), [0, -40, 100, 100], "under the hand, past its threshold")

            try s.perform(.cancelPress, on: view)
            s.frames(of: clock, until: clock.now + 1_000)
            s.settle { drawn.values.last.map(ViewFrameReport.place) == [0, 0, 100, 100] }
            s.turn()
            s.expect(told.values, [], "taken away: no dismissal")
            s.expect(drawn.values.last.map(ViewFrameReport.place), [0, 0, 100, 100], "where its layout puts it again")
        }
    }

    /// A pan far enough a way the view listens for ends as a swipe that way; a short one, or one another way, is none.
    @MainActor
    static func swiped(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aPanFarEnoughItsWayIsASwipe", proves: [
            VerdictSubject(ViewContract.swiped, on: element), VerdictSubject(ViewContract.swipeDirections, on: element),
            VerdictSubject(ViewContract.swipeThreshold, on: element),
        ]) { s in
            let k = Specimens.inputScale(element)
            let heard = Received<ScreenDirection>()
            s.start(clock: DriverClock()) {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 100 * k), Write(VisualElementContract.height, 100 * k),
                        Write(ViewContract.swipeDirections, [.left, .right]), Write(ViewContract.swipeThreshold, 50),
                        Hear(ViewContract.swiped) { heard.values.append($0) },
                    ])
                }
                .horizontalAlignment(.start)
            }
            let view = try s.element("specimen")

            try s.perform(.pan(by: Point(x: 20, y: 0)), on: view)
            try s.perform(.pan(by: Point(x: 0, y: -80)), on: view)
            s.turn()
            s.expect(heard.values, [], "short of the threshold, or a way it does not listen for")
            try s.perform(.pan(by: Point(x: -80, y: 0)), on: view)
            s.settle { !heard.values.isEmpty }
            s.expect(heard.values, [.left])
        }
    }

    /// Two fingers over a view are heard with their scale and where they are.
    @MainActor
    static func pinched(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aPinchIsHeardWithItsScaleAndPlace", proves: [
            VerdictSubject(ViewContract.pinchUpdated, on: element),
        ]) { s in
            let heard = Received<String>()
            s.start(clock: DriverClock()) {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 100), Write(VisualElementContract.height, 100),
                        HearFour(ViewContract.pinchUpdated) { _, scale, pivot, _ in
                            heard.values.append("\(scale) at \(pivot.x),\(pivot.y)")
                        },
                    ])
                }
                .horizontalAlignment(.start)
            }

            try s.perform(.pinch(scale: 1.5, at: Point(x: 0.25, y: 0.75)), on: s.element("specimen"))
            s.settle { heard.values.contains("1.5 at 0.25,0.75") }
            s.expect(heard.values.contains("1.5 at 0.25,0.75"), true, "its scale and its place, \(heard.values)")
        }
    }

    /// Two fingers turning over a view are heard from where they began, and as they lift, as fast as they turned.
    @MainActor
    static func rotated(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).twoFingersTurningAreHeardFromTheirStart", proves: [
            VerdictSubject(ViewContract.rotationUpdated, on: element),
        ]) { s in
            let heard = Received<String>()
            let lifted = Received<Double>()
            s.start(clock: DriverClock()) {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 100), Write(VisualElementContract.height, 100),
                        HearThree(ViewContract.rotationUpdated) { phase, angle, velocity in
                            heard.values.append("\(phase) \(Int(angle.rounded()))")
                            if phase == .ended { lifted.values.append(velocity) }
                        },
                    ])
                }
                .horizontalAlignment(.start)
            }

            try s.perform(.rotate(degrees: 30, at: Point(x: 0.5, y: 0.5)), on: s.element("specimen"))
            s.settle { heard.values.last?.hasPrefix("ended") == true }
            s.expect(heard.values.first, "began 0", "heard as they begin")
            s.expect(heard.values.contains("changed 30"), true, "turned as far as they went, \(heard.values)")
            s.expect(heard.values.last, "ended 30", "and as they lift, where they reached")
            s.expect(lifted.values.last.map { $0 > 0 }, true, "lifting as they turned, clockwise")
        }
    }

    /// The pointer coming over a view, moving, pressing, letting go and leaving is heard, where it is.
    @MainActor
    static func pointed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).thePointerIsHeardComingMovingPressingAndGoing", proves: [
            VerdictSubject(ViewContract.pointerMoved, on: element), VerdictSubject(ViewContract.pointerPressed, on: element),
            VerdictSubject(ViewContract.pointerReleased, on: element),
        ], needs: [
            VerdictSubject(HoverElementContract.pointerEntered, on: element), VerdictSubject(HoverElementContract.pointerExited, on: element),
        ], pointing(element))
    }

    /// The pointer coming over the view, pressing, letting go and leaving: what `pointed` and the hover's case on a
    /// view both run.
    @MainActor
    static func pointing(_ element: String) -> @MainActor (CaseHarness) throws -> Void {
        { s in
            let k = Specimens.inputScale(element)
            let heard = Received<String>()
            s.start {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 100 * k), Write(VisualElementContract.height, 100 * k),
                        HearBare(HoverElementContract.pointerEntered) { heard.values.append("entered") },
                        Hear(ViewContract.pointerMoved) { heard.values.append("moved \(Self.at($0))") },
                        Hear(ViewContract.pointerPressed) { heard.values.append("pressed \(Self.at($0))") },
                        Hear(ViewContract.pointerReleased) { heard.values.append("released \(Self.at($0))") },
                        HearBare(HoverElementContract.pointerExited) { heard.values.append("exited") },
                    ])
                }
                .horizontalAlignment(.start)
            }
            let view = try s.element("specimen")

            try s.perform(.hover(at: Specimens.inputPoint(element, Point(x: 10, y: 12))), on: view)
            try s.perform(.pressDown(at: Specimens.inputPoint(element, Point(x: 10, y: 12))), on: view)
            try s.perform(.lift(at: Specimens.inputPoint(element, Point(x: 10, y: 12))), on: view)
            try s.perform(.leave, on: view)
            s.settle { heard.values.last == "exited" }
            let at = Self.at(Specimens.inputPoint(element, Point(x: 10, y: 12)))
            s.expect(heard.values, ["entered", "moved \(at)", "pressed \(at)", "released \(at)", "exited"])
        }
    }

    /// A view that can be dragged, dragged onto one that takes drops, carries its words there: its drag heard
    /// starting and ending, the one it landed on the words.
    @MainActor
    static func dragged(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aDragFromItCarriesItsWords", proves: [
            VerdictSubject(ViewContract.isDraggable, on: element), VerdictSubject(ViewContract.dragText, on: element),
            VerdictSubject(ViewContract.dragStarting, on: element), VerdictSubject(ViewContract.dragEnded, on: element),
        ]) { s in
            let heard = Received<String>()
            s.start {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80), Write(VisualElementContract.height, 40),
                        Write(ViewContract.isDraggable, true), Write(ViewContract.dragText, "words"),
                        HearBare(ViewContract.dragStarting) { heard.values.append("starting") },
                        HearBare(ViewContract.dragEnded) { heard.values.append("completed") },
                    ])
                    Rectangle()
                        .fill(.red)
                        .width(80)
                        .height(40)
                        .setValue(ViewContract.allowsDrop, true)
                        .onEvent(ViewContract.textDropped) { heard.values.append("drop \($0)") }.id("target")
                }
                .horizontalAlignment(.start)
            }

            try s.perform(.dragAndDrop(onto: "target"), on: s.element("specimen"))
            s.settle { heard.values.last == "completed" }
            s.expect(heard.values, ["starting", "drop words", "completed"])
        }
    }

    /// A view that takes drops hears a drag come over it and go, and the words of one dropped on it.
    @MainActor
    static func droppedOn(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aDropOnItIsHeardWithItsWords", proves: [
            VerdictSubject(ViewContract.allowsDrop, on: element), VerdictSubject(ViewContract.textDropped, on: element),
            VerdictSubject(ViewContract.dragEntered, on: element), VerdictSubject(ViewContract.dragExited, on: element),
        ]) { s in
            let heard = Received<String>()
            s.start {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .width(80)
                        .height(40)
                        .setValue(ViewContract.dragText, "words").id("source")
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80), Write(VisualElementContract.height, 40),
                        Write(ViewContract.allowsDrop, true),
                        HearBare(ViewContract.dragEntered) { heard.values.append("over") },
                        HearBare(ViewContract.dragExited) { heard.values.append("left") },
                        Hear(ViewContract.textDropped) { heard.values.append("drop \($0)") },
                    ], id: "crossed")
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80), Write(VisualElementContract.height, 40),
                        Write(ViewContract.allowsDrop, true), Hear(ViewContract.textDropped) { heard.values.append("drop \($0)") },
                    ], id: "target")
                }
                .horizontalAlignment(.start)
            }

            try s.perform(.dragAndDrop(onto: "target", across: "crossed"), on: s.element("source"))
            s.settle { heard.values.contains { $0.hasPrefix("drop") } }
            s.expect(heard.values, ["over", "left", "drop words"], "the one crossed heard it come and go")
        }
    }

    /// A view that takes files hears those of its kinds the user drops on it from the system, by their names - a drop
    /// of none of its kinds heard by nobody.
    @MainActor
    static func filesDroppedOn(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).filesDroppedOnItAreHeardByTheirKind", proves: [
            VerdictSubject(ViewContract.droppedFileTypes, on: element), VerdictSubject(ViewContract.filesDropped, on: element),
        ]) { s in
            let heard = Received<String>()
            s.start {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80), Write(VisualElementContract.height, 40),
                        Write(ViewContract.droppedFileTypes, [FileType("Text", extensions: ["txt"])]),
                        Hear(ViewContract.filesDropped) { heard.values.append($0.map(\.name).joined(separator: " ")) },
                    ])
                }
                .horizontalAlignment(.start)
            }
            let view = try s.element("specimen")

            try s.perform(.dropFiles(["photo.png"]), on: view)
            try s.perform(.dropFiles(["note.txt", "photo.png"]), on: view)
            s.settle { !heard.values.isEmpty }
            s.expect(heard.values, ["note.txt"], "the file of its kind, nothing of another")
        }
    }

    /// Where a pointer is, as a case says it: whole points, or nowhere.
    static func at(_ point: Point?) -> String {
        point.map { "\(Int($0.x)),\(Int($0.y))" } ?? "nowhere"
    }

    /// `element`'s specimen wearing `worn`, its frames heard by `frames`.
    @MainActor
    static func reporting(
        _ element: String, _ frames: Received<[Double]>, _ worn: [any Worn], id: String = "specimen"
    ) -> AnyView {
        Specimens.view(element, worn + [Hear(ViewContract.layoutFrameChanged) { numbers in frames.values.append(numbers) }], id: id)
    }
}

/// A stack two hundred points across moving its children over six tenths of a second, holding one view of forty at
/// its start - or, once `far`, at its end: a change that moves the view a hundred and sixty points. The view says
/// where its layout puts it to `placed`, and the rectangle around what is drawn of it to `drawn`.
private struct Carried: View {
    let far: Binding<Bool>
    let placed: Received<[Double]>
    let drawn: Received<[Double]>
    let handle: Control<Stack>

    var body: some View {
        VStack {
            Rectangle()
                .fill(.red)
                .width(40)
                .height(40)
                .horizontalAlignment(far.wrappedValue ? .end : .start)
                .onEvent(ViewContract.layoutFrameChanged) { placed.values.append($0) }
                .onEvent(ViewContract.presentationFrameChanged) { drawn.values.append($0) }
                .id("specimen")
        }
        .width(200)
        .height(40)
        .horizontalAlignment(.start)
        .motionLaw(.eased(.milliseconds(600), curve: .linear))
        .control(handle)
    }
}
