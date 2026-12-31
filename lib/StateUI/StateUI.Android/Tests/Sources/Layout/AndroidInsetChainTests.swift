// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid

/// An inset chain on Android's ZStack holders: each view at the place the host layer's one operation gives it.
final class AndroidInsetChainTests: XCTestCase {
    static var allTests: [(String, (AndroidInsetChainTests) -> () throws -> Void)] {
        [
            ("testAGroundFirstShownInAPassLeavesTheInsetLaidOut", testAGroundFirstShownInAPassLeavesTheInsetLaidOut),
            ("testAnInsetChainStandsItsViewsAtExactPlaces", testAnInsetChainStandsItsViewsAtExactPlaces),
            ("testContentLetUnderAnInsetChainKeepsItsFirstRowStill", testContentLetUnderAnInsetChainKeepsItsFirstRowStill),
            ("testContentAChainsTurnMovesTravelsToItsNewPlace", testContentAChainsTurnMovesTravelsToItsNewPlace),
            ("testAnEdgeTurnedAndBackBeforeALayoutLeavesTheMotion", testAnEdgeTurnedAndBackBeforeALayoutLeavesTheMotion),
            ("testAPagesChainStandsItsBandsBelowTheBarsAndItsContentUnderThem",
             testAPagesChainStandsItsBandsBelowTheBarsAndItsContentUnderThem),
            ("testAKeyboardComingUpStandsAPagesChainOnIt", testAKeyboardComingUpStandsAPagesChainOnIt),
            ("testTheFootCoversTheGestureAreaWhileRowsPassUnderIt", testTheFootCoversTheGestureAreaWhileRowsPassUnderIt),
            ("testAScrollerAtItsEndStaysThereAsTheKeyboardTurns", testAScrollerAtItsEndStaysThereAsTheKeyboardTurns),
            ("testAnInsetShowsItsGroundWhileRowsPassUnderIt", testAnInsetShowsItsGroundWhileRowsPassUnderIt),
        ]
    }

    func testTheFootCoversTheGestureAreaWhileRowsPassUnderIt() throws {
        try onMainActor {
            let look = State(wrappedValue: ScrollEdgeLook.automatic)
            let offset = State(wrappedValue: Point.zero)
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    ScrollView { Rectangle().fill(.red).height(2000) }
                        .scrollOffset(offset.projectedValue)
                        .ignoresSafeArea(.all)
                        .safeAreaInset(edge: .bottom) { Text("Message").height(48).id("foot") }
                        .pageTitle("Conversation")
                } destination: { _ in Text("Pushed") }
                .scrollEdge(look.projectedValue)
            }
            defer { host.finish() }
            host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: 0)
            host.layOut()
            let page = try XCTUnwrap(host.views(AndroidPageView.self).first)
            let foot = try XCTUnwrap(host.view(id: .named("foot")))
            let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("foot")))
            let layer = try XCTUnwrap((element.parent?.native as? AndroidElement)?.view as? AndroidZStackView)
            let ground = try XCTUnwrap(layer.insetGround)
            for (word, position, covered) in [
                (ScrollEdgeLook.automatic, 0.0, true), (.hard, 0, true), (.none, 0, false),
                (.automatic, 3000, false), (.hard, 200, true),
            ] {
                look.wrappedValue = word
                offset.wrappedValue = Point(x: 0, y: position)
                host.runtime.pump.turn()
                host.layOut()
                XCTAssertEqual(Self.top(foot) + foot.placedFrame.height, 912, accuracy: 1)
                XCTAssertEqual(ground.surface.isShown, covered)
                let surfaces = page.heldViews().compactMap { $0 as? AndroidGroundView } + [ground.surface]
                let bottom = surfaces.filter(\.isShown).map { Self.top($0) + $0.placedFrame.height }.max()
                XCTAssertEqual(bottom ?? 0, covered ? 960 : 0, accuracy: 1, "\(word) at \(position)")
            }
        }
    }

    /// AN INSET CHAIN STANDS ITS VIEWS AT EXACT PLACES IN A PANEL: a heading 20 tall over the whole top, a rail 100
    /// wide under it, the content beside the rail - by the panel's own origin, the panel below another view, left to
    /// right and right to left.
    func testAnInsetChainStandsItsViewsAtExactPlaces() throws {
        try onMainActor {
            for direction in [LayoutDirection.leftToRight, .rightToLeft] {
                let host = AndroidRuntime.running {
                    VStack {
                        Text("Above").height(30)
                        Rectangle().fill(.red).id("content")
                            .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100).id("rail") }
                            .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(20).id("heading") }
                            .width(300).height(180).id("panel").layoutDirection(direction)
                    }
                }
                host.layOut()
                @MainActor func place(_ id: String) throws -> Rect {
                    var element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named(id)))
                    var frame = try XCTUnwrap((element.native as? AndroidElement)?.view).placedFrame
                    while element.id != .named("panel"), let parent = element.parent {
                        element = parent
                        guard element.id != .named("panel"), let holder = (element.native as? AndroidElement)?.view else { continue }
                        frame.x += holder.placedFrame.x
                        frame.y += holder.placedFrame.y
                    }
                    return frame
                }
                let rightToLeft = direction == .rightToLeft
                XCTAssertEqual(try place("heading"), Rect(x: 0, y: 0, width: 300, height: 20), "\(direction)")
                XCTAssertEqual(try place("rail"), Rect(x: rightToLeft ? 200 : 0, y: 20, width: 100, height: 160),
                               "\(direction)")
                XCTAssertEqual(try place("content"), Rect(x: rightToLeft ? 0 : 100, y: 20, width: 200, height: 160),
                               "\(direction)")
            }
        }
    }

    @MainActor private static let getTranslationY = Java.method(JavaAPI.view, "getTranslationY", "()F")

    /// CONTENT LET UNDER AN INSET CHAIN KEEPS ITS FIRST ROW STILL, another patch arriving before Android lays out: the
    /// content and its rows arrive with the depth its scroller keeps clear, on every frame.
    func testContentLetUnderAnInsetChainKeepsItsFirstRowStill() throws {
        try onMainActor {
            let clock = DriverClock()
            let (under, words) = (State(wrappedValue: false), State(wrappedValue: "One"))
            let host = AndroidRuntime.running(clock: clock) {
                Grid { ScrollView { Text("First row").height(500).id("row0") }.id("scroller") }
                    .ignoresSafeArea(under.wrappedValue ? .top : [])
                    .safeAreaInset(edge: .top) { Text(words.wrappedValue).height(35) }
                    .width(240).height(160).id("panel")
                    .motionLaw(.eased(.milliseconds(300), curve: .linear))
            }
            host.layOut()
            let panel = try XCTUnwrap(host.view(id: .named("panel")))
            let row = try XCTUnwrap(host.view(id: .named("row0")))
            // Where the row stands in the panel as Android draws it: each view's top and move, less its parent's scroll.
            @MainActor func rowY() -> Double {
                Java.frame {
                    var (y, view) = (0.0, row.outermost)
                    while Java.jni.IsSameObject(Java.env, view, panel.outermost) == 0 {
                        y += Double(Java.callInt(view, TestJava.getTop)) + Double(Java.callFloat(view, Self.getTranslationY))
                        guard let parent = Java.callObject(view, JavaAPI.getParent) else { break }
                        y -= Double(Java.callInt(parent, JavaAPI.getScrollY))
                        view = parent
                    }
                    return y / row.density
                }
            }
            XCTAssertEqual(rowY(), 35, accuracy: 1, "below the header")
            for turn in [true, false] {
                under.wrappedValue = turn
                host.runtime.pump.turn()
                words.wrappedValue = turn ? "Two" : "One"
                host.runtime.pump.turn()
                host.layOut()
                var seen = [rowY()]
                for _ in 1...8 {
                    clock.now += 40
                    host.frame()
                    host.layOut()
                    seen.append(rowY())
                }
                XCTAssertTrue(seen.allSatisfy { abs($0 - 35) < 1 }, "the first row stands still: \(seen)")
            }
        }
    }

    /// CONTENT A CHAIN'S TURN MOVES TRAVELS TO ITS NEW PLACE under the panel's law, as any layout's child does:
    /// the inset's spacing grown from 0 to 40, halfway through the content stands halfway between below the heading
    /// and 40 further down.
    func testContentAChainsTurnMovesTravelsToItsNewPlace() throws {
        try onMainActor {
            let clock = DriverClock()
            let spacing = State(wrappedValue: 0.0)
            let host = AndroidRuntime.running(clock: clock) {
                Rectangle().fill(.red).id("content")
                    .safeAreaInset(edge: .top, spacing: spacing.wrappedValue) { Rectangle().fill(.blue).height(20) }
                    .width(300).height(180).id("panel")
                    .motionLaw(.eased(.milliseconds(200), curve: .linear))
            }
            host.layOut()
            let content = try XCTUnwrap(host.view(id: .named("content")))
            XCTAssertEqual(content.placedFrame.y, 20, accuracy: 1, "below the heading")
            spacing.wrappedValue = 40
            host.runtime.pump.turn()
            host.layOut()
            clock.now = 100
            host.frame()
            XCTAssertEqual(content.placedFrame.y, 40, accuracy: 4, "halfway on its way")
            clock.now = 200
            host.frame()
            XCTAssertEqual(content.placedFrame.y, 60, accuracy: 1, "40 below the heading")
        }
    }

    /// AN EDGE TURNED AND BACK BEFORE A LAYOUT LEAVES THE CHAIN'S MOTION AS IT IS: the content let under the heading and
    /// out again before Android lays it out, the spacing grown meanwhile, travels halfway in half the time - as the
    /// spacing alone has it.
    func testAnEdgeTurnedAndBackBeforeALayoutLeavesTheMotion() throws {
        try onMainActor {
            let clock = DriverClock()
            let (spacing, under) = (State(wrappedValue: 0.0), State(wrappedValue: false))
            let host = AndroidRuntime.running(clock: clock) {
                ZStack { Rectangle().fill(.red) }.ignoresSafeArea(under.wrappedValue ? .top : []).id("content")
                    .safeAreaInset(edge: .top, spacing: spacing.wrappedValue) { Rectangle().fill(.blue).height(20) }
                    .width(300).height(180).id("panel")
                    .motionLaw(.eased(.milliseconds(200), curve: .linear))
            }
            host.layOut()
            let content = try XCTUnwrap(host.view(id: .named("content")))
            XCTAssertEqual(content.placedFrame.y, 20, accuracy: 1, "below the heading")
            under.wrappedValue = true
            host.runtime.pump.turn()
            (under.wrappedValue, spacing.wrappedValue) = (false, 40)
            host.runtime.pump.turn()
            host.layOut()
            clock.now = 100
            host.frame()
            XCTAssertEqual(content.placedFrame.y, 40, accuracy: 4, "halfway on its way")
        }
    }

    /// A PAGE'S CHAIN STANDS ITS BANDS BELOW THE BARS AND ITS CONTENT UNDER THEM: a heading 35 tall at a stack page's
    /// content stands at the top of what is safe, the scroller ignoring the top runs from the page's top, and keeps
    /// clear what stands over it and the heading at once - on Android the page's bar stands beside the content, so
    /// nothing stands over it there.
    func testAPagesChainStandsItsBandsBelowTheBarsAndItsContentUnderThem() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    VStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(.top)
                        .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                        .pageTitle("Notes")
                } destination: { _ in Text("Pushed") }
            }
            host.layOut()
            let heading = try XCTUnwrap(host.view(id: .named("heading")))
            let scroller = try XCTUnwrap(host.view(id: .named("scroller")) as? AndroidScrollView)
            let bars = Self.top(heading) - Self.top(scroller)
            XCTAssertGreaterThanOrEqual(bars, 0, "the heading below whatever stands over the page")
            let padding = Double(Java.callInt(scroller.scrollers[0].reference, TestJava.getPaddingTop)) / scroller.density
            XCTAssertEqual(padding, bars + 35, accuracy: 1, "clear of both at once")
        }
    }

    /// A KEYBOARD COMING UP STANDS A PAGE'S CHAIN ON IT: a foot 40 tall at a stack page's content stands on a keyboard
    /// 300 deep and on the navigation bar as it goes, nothing of the application's changing; the scroller ignoring the
    /// bottom runs under both, keeping clear of each.
    func testAKeyboardComingUpStandsAPagesChainOnIt() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    ZStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(.bottom)
                        .safeAreaInset(edge: .bottom) { Text("Foot").height(40).id("foot") }
                        .pageTitle("Notes")
                } destination: { _ in Text("Pushed") }
            }
            for keyboard in [600, 0] as [Int32] {
                host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: keyboard)
                host.layOut()
                let foot = try XCTUnwrap(host.view(id: .named("foot")))
                let scroller = try XCTUnwrap(host.view(id: .named("scroller")) as? AndroidScrollView)
                let height = { (view: AndroidView) in
                    Java.frame { Double(Java.callInt(view.outermost, TestJava.getHeight)) / view.density }
                }
                let (room, over) = (1920 / foot.density, Double(max(96, keyboard)) / foot.density)
                XCTAssertEqual(Self.top(foot) + height(foot), room - over, accuracy: 1, "on what stands at the foot")
                XCTAssertEqual(Self.top(scroller) + height(scroller), room, accuracy: 1, "under both")
                let clear = Double(Java.callInt(scroller.scrollers[0].reference, TestJava.getPaddingBottom)) / scroller.density
                XCTAssertEqual(clear, over + 40, accuracy: 1, "clear of each")
            }
        }
    }

    /// A SCROLLER AT ITS END STAYS THERE AS THE KEYBOARD TURNS: rows run to their last under a foot 40 tall at a stack
    /// page's content stand at their last as a keyboard comes up 300 deep, stands 180 deep and goes.
    func testAScrollerAtItsEndStaysThereAsTheKeyboardTurns() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    ZStack { ScrollView { Text("First row").height(2000) }.id("scroller") }.ignoresSafeArea(.bottom)
                        .safeAreaInset(edge: .bottom) { Text("Foot").height(40).id("foot") }
                        .pageTitle("Notes")
                } destination: { _ in Text("Pushed") }
            }
            host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: 0)
            host.layOut()
            let scroller = try XCTUnwrap(host.view(id: .named("scroller")) as? AndroidScrollView)
            Java.call(scroller.scrollers[0].reference, JavaAPI.scrollTo, .int(0), .int(1_000_000))
            host.layOut()
            XCTAssertGreaterThan(scroller.standing.reach.y, 0, "rows past the room")
            XCTAssertEqual(scroller.standing.offset.y, scroller.standing.reach.y, accuracy: 1, "at its last")
            for keyboard in [600, 360, 0] as [Int32] {
                host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: keyboard)
                host.layOut()
                XCTAssertEqual(scroller.standing.offset.y, scroller.standing.reach.y, accuracy: 1,
                               "at its last, the keyboard \(keyboard) pixels deep")
            }
        }
    }

    /// AN INSET SHOWS ITS GROUND WHILE ROWS PASS UNDER IT: bare at rest, the page's color under it and the
    /// theme's divider over it once rows are scrolled 10 under, and nothing for no edge or for rows back at rest.
    func testAnInsetShowsItsGroundWhileRowsPassUnderIt() throws {
        try onMainActor {
            let (offset, look) = (State(wrappedValue: Point(x: 0, y: 0)), State(wrappedValue: ScrollEdgeLook.hard))
            let host = AndroidRuntime.running(reducesMotion: true) {
                Grid { ScrollView { Rectangle().fill(.red).height(900) }.scrollOffset(offset.projectedValue).id("scroller") }
                    .ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                    .scrollEdge(look.wrappedValue, at: .top)
                    .width(240).height(160).id("panel")
            }
            host.layOut()
            let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("heading")))
            let layer = try XCTUnwrap((element.parent?.native as? AndroidElement)?.view as? AndroidZStackView)
            let resting = try XCTUnwrap(layer.insetGround, "held before any shows, so showing one asks for no layout")
            XCTAssertEqual([resting.surface.isShown, resting.line.isShown], [false, false], "bare at rest")
            for (word, stands, shown) in [
                (ScrollEdgeLook.hard, 10.0, true), (.automatic, 10, true), (.none, 10, false), (.hard, 0, false),
            ] {
                look.wrappedValue = word
                offset.wrappedValue = Point(x: 0, y: stands)
                host.runtime.pump.turn()
                host.layOut()
                let ground = try XCTUnwrap(layer.insetGround)
                XCTAssertEqual([ground.surface.isShown, ground.line.isShown], [shown, shown], "\(word), \(stands) on")
                XCTAssertEqual(ground.surface.placedFrame, Rect(x: 0, y: 0, width: 240, height: 35))
                XCTAssertEqual(ground.line.placedFrame.y, 34, accuracy: 0.5, "along its foot")
                let stands = { (view: AndroidView, index: Int32) in
                    Java.frame {
                        let child = Java.callObject(layer.reference, TestJava.getChildAt, .int(index))
                        return Java.jni.IsSameObject(Java.env, child, view.outermost) != 0
                    }
                }
                XCTAssertTrue(stands(ground.surface, 0), "the color under the heading")
                XCTAssertTrue(stands(ground.line, 2), "the line over it")
            }
        }
    }

    /// Where `view` stands from the outermost view, as Android draws it: each view's top and move up the tree.
    @MainActor private static func top(_ view: AndroidView) -> Double {
        Java.frame {
            var (y, each) = (0.0, view.outermost)
            while true {
                y += Double(Java.callInt(each, TestJava.getTop)) + Double(Java.callFloat(each, getTranslationY))
                guard let parent = Java.callObject(each, JavaAPI.getParent),
                      Java.jni.IsInstanceOf(Java.env, parent, JavaAPI.view) != 0
                else { break }
                y -= Double(Java.callInt(parent, JavaAPI.getScrollY))
                each = parent
            }
            return y / view.density
        }
    }

    @MainActor private static let isLayoutRequested = Java.method(JavaAPI.view, "isLayoutRequested", "()Z")

    /// A GROUND FIRST SHOWN INSIDE A PASS LEAVES THE INSET LAID OUT: rows come to go on past an inset at a page's foot
    /// as the page lays out, its ground showing for the first time; the inset waits for no layout after that pass, and
    /// one grown next is laid out at its new height.
    func testAGroundFirstShownInAPassLeavesTheInsetLaidOut() throws {
        try onMainActor {
            let (rows, foot) = (State(wrappedValue: 100.0), State(wrappedValue: 40.0))
            let host = AndroidRuntime.running(reducesMotion: true) {
                ScrollView { Rectangle().fill(.red).height(rows.wrappedValue) }.id("scroller")
                    .safeAreaInset(edge: .bottom) { Text("Foot").height(foot.wrappedValue).id("foot") }
            }
            host.layOut()
            let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("foot")))
            let layer = try XCTUnwrap((element.parent?.native as? AndroidElement)?.view as? AndroidZStackView)
            XCTAssertEqual(layer.insetGround?.surface.isShown, false, "bare: the rows end above it")

            rows.wrappedValue = 3000
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertEqual(layer.insetGround?.surface.isShown, true, "the rows go on past it")
            XCTAssertFalse(Java.callBool(layer.reference, Self.isLayoutRequested), "the inset waits for no layout")

            foot.wrappedValue = 90
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertEqual(try XCTUnwrap(host.view(id: .named("foot"))).placedFrame.height, 90, accuracy: 1, "laid out grown")
        }
    }
}
