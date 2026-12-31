// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// An inset chain at a room's content stands by the room's layout space: its bands below the bars, its content under
/// them where it ignores them, and one clearance its scroller keeps - the room's part none.
@MainActor
final class RoomChainTests: XCTestCase {
    private let whole = Rect(x: 0, y: 0, width: 300, height: 600)
    private let safe = Rect(x: 0, y: 60, width: 300, height: 506)

    private func measure(_ element: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        let words = element.first(type: .text)?.value(.text)?.string ?? ""
        if element.first(type: .text)?.bool(.isVisible) == false { return .zero }
        let depth: [String: Double] = ["Thirty": 30, "Twenty": 20, "Forty": 40, "Nothing": 0]
        return Size(width: width ?? 300, height: depth[words] ?? height ?? 600)
    }

    /// A ROOM'S CHAIN STANDS BY ITS SPACE: under bars 60 deep at the top and 34 at the foot, headings 30 and 20 stand
    /// below the bars, a composer 40 deep above the foot's, and content ignoring both edges fills the room - its
    /// scroller keeping 110 clear at the top and 74 at the foot, as one part; the room keeps none of its own. The
    /// inner heading hidden, the top keeps 90, in one more update.
    func testARoomsChainStandsByItsSpace() throws {
        let bench = LayoutBench()
        let inner = State(wrappedValue: true)
        bench.mounted {
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.vertical)
                .safeAreaInset(edge: .bottom) { Text("Forty") }
                .safeAreaInset(edge: .top) { Text("Twenty").isVisible(inner.wrappedValue) }
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        XCTAssertEqual(room.contentIgnoresSafeArea, .vertical, "the chain stands where its content runs under")
        XCTAssertFalse(room.chainKeepsClearance, "the room keeps its own until its chain stands its part")

        let head = try XCTUnwrap(room.arrangedChildren.first)
        let places = { try XCTUnwrap(head.insetChainToPlaceChildren(in: self.whole, measure: self.measure)) }
        let chain = try places()
        let middle = try XCTUnwrap(head.insetContentChild)
        let foot = try XCTUnwrap(middle.insetContentChild)
        XCTAssertEqual(chain.frame(of: try XCTUnwrap(head.insetLayer)), Rect(x: 0, y: 60, width: 300, height: 30))
        XCTAssertEqual(chain.frame(of: try XCTUnwrap(middle.insetLayer)), Rect(x: 0, y: 90, width: 300, height: 20))
        XCTAssertEqual(chain.frame(of: try XCTUnwrap(foot.insetLayer)), Rect(x: 0, y: 526, width: 300, height: 40))
        XCTAssertEqual(chain.contentRoom, whole, "the content under the bars and the bands")
        XCTAssertEqual(chain.clearance, Clearance(top: 110, left: 0, bottom: 74, right: 0))

        let scroller = try XCTUnwrap(chain.content?.pageScroller)
        let recording = RoomScroller()
        (scroller.native as? NoView)?.scroller = recording
        head.placesChildren(by: chain)
        XCTAssertTrue(room.chainKeepsClearance, "the chain keeps it once it stands its part")
        inner.wrappedValue = false
        bench.render()
        head.placesChildren(by: try places())
        XCTAssertEqual(recording.applied.map(\.top), [110, 90], "one update for each geometry")
        XCTAssertEqual(recording.applied.map(\.bottom), [74, 74])
    }

    /// A CHAIN OF ITS OWN SIZE STANDS BY WHAT OF THE BARS COVERS IT: 240 wide in a page 300 wide, its heading stands
    /// below bars 60 deep and its scroller keeps 90 clear; 200 tall at the page's foot, nothing covers it; 45 down,
    /// the bars cover its first 15.
    func testAChainOfItsOwnSizeStandsByWhatOfTheBarsCoversIt() throws {
        @ViewBuilder func rows() -> some View { VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top) }
        let narrower = {
            rows().safeAreaInset(edge: .top) { Text("Thirty") }.width(240).node
        }
        let atTheFoot = {
            rows().safeAreaInset(edge: .top) { Text("Thirty") }.height(200).alignment(vertical: .bottom).node
        }
        let down = {
            rows().safeAreaInset(edge: .top) { Text("Thirty") }.height(200).alignment(vertical: .top)
                .margin(start: 0, top: 45, end: 0, bottom: 0).node
        }
        let cases: [(name: String, tree: () -> Node, frame: Rect, heading: Double)] = [
            ("narrower", narrower, Rect(x: 30, y: 0, width: 240, height: 600), 60),
            ("at the foot", atTheFoot, Rect(x: 0, y: 400, width: 300, height: 200), 0),
            ("45 down", down, Rect(x: 0, y: 45, width: 300, height: 200), 15),
        ]
        for each in cases {
            let bench = LayoutBench()
            bench.mounted(each.tree)
            let room = try XCTUnwrap(bench.element(.page))
            room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
            let head = try XCTUnwrap(room.roomChainHead)
            let bounds = Rect(x: 0, y: 0, width: each.frame.width, height: each.frame.height)
            let chain = try XCTUnwrap(head.insetChainToPlaceChildren(in: bounds, measure: measure))
            XCTAssertEqual(chain.frame(of: try XCTUnwrap(head.insetLayer))?.y, each.heading, "the heading, \(each.name)")
            XCTAssertEqual(chain.clearance.top, each.heading + 30, "the scroller, \(each.name)")
        }
    }

    /// A CHAIN LAID OUT AT ANOTHER WIDTH THAN ITS ROOM'S STANDS BY THE ROOM'S BARS AT THAT WIDTH: measured at the 400
    /// a sidebar's slide comes to rest at, in a room 300 wide now, its heading stands below the bars across 400, and
    /// its scroller keeps the bars and the heading clear.
    func testAChainLaidOutAtAnotherWidthStandsByTheRoomsBarsThere() throws {
        let bench = LayoutBench()
        bench.mounted {
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let head = try XCTUnwrap(room.roomChainHead)
        let resting = Rect(x: 0, y: 0, width: 400, height: 600)
        let chain = try XCTUnwrap(head.insetChainToPlaceChildren(in: resting, measure: measure))
        XCTAssertEqual(chain.frame(of: try XCTUnwrap(head.insetLayer)), Rect(x: 0, y: 60, width: 400, height: 30))
        XCTAssertEqual(chain.clearance.top, 90)
    }

    /// A ROOM STANDING ITS CONTENT ANEW HAS ITS CHAIN STAND AGAIN: another safe rectangle in the same whole room - a
    /// keyboard come up - lays the chain's first inset out again.
    func testARoomsSpaceTurningLaysItsChainOutAgain() throws {
        let bench = LayoutBench()
        bench.mounted {
            Text("Body").safeAreaInset(edge: .bottom) { Text("Forty") }.node
        }
        let room = try XCTUnwrap(bench.element(.page))
        let head = try XCTUnwrap(room.arrangedChildren.first)
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let laid = (head.native as? NoView)?.laidOutAgain ?? -1
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        XCTAssertEqual((head.native as? NoView)?.laidOutAgain, laid, "the same space: nothing")
        room.standsContent(in: LayoutSpace(whole: whole, safe: Rect(x: 0, y: 60, width: 300, height: 240), ground: whole))
        XCTAssertEqual((head.native as? NoView)?.laidOutAgain, laid + 1, "a keyboard came up")
        let standing = Rect(x: 0, y: 0, width: 300, height: 240)
        let chain = try XCTUnwrap(head.insetChainToPlaceChildren(in: standing, measure: measure))
        XCTAssertEqual(chain.frame(of: try XCTUnwrap(head.insetLayer)), Rect(x: 0, y: 200, width: 300, height: 40),
                       "above the keyboard, the chain standing in what is safe")
    }

    /// A HEAD WHOLLY UNDER THE BARS KEEPS THEIR SIDE: a chain 240 by 40 at the top of a page under bars 60 deep stands
    /// wholly under them - its scroller keeps all 40 clear at the top and nothing on the other sides; one at the foot
    /// wholly under a keyboard 300 deep keeps all 40 at the foot.
    func testAHeadWhollyUnderTheBarsKeepsTheirSide() throws {
        let bench = LayoutBench()
        let foot = State(wrappedValue: false)
        bench.mounted {
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.all)
                .safeAreaInset(edge: .top) { Text("Nothing") }
                .width(240).height(40).alignment(vertical: foot.wrappedValue ? .bottom : .top)
                .node
        }
        let room = try XCTUnwrap(bench.element(.page))
        let head = try XCTUnwrap(room.roomChainHead)
        let bounds = Rect(x: 0, y: 0, width: 240, height: 40)
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let under = try XCTUnwrap(head.insetChainToPlaceChildren(in: bounds, measure: measure))
        XCTAssertEqual(under.clearance, Clearance(top: 40, left: 0, bottom: 0, right: 0), "all of it under the bars")

        foot.wrappedValue = true
        bench.render()
        room.standsContent(in: LayoutSpace(whole: whole, safe: Rect(x: 0, y: 60, width: 300, height: 240), ground: whole))
        let keyboard = try XCTUnwrap(head.insetChainToPlaceChildren(in: bounds, measure: measure))
        XCTAssertEqual(keyboard.clearance, Clearance(top: 0, left: 0, bottom: 40, right: 0), "all of it under the keyboard")
    }

    /// A HEAD IN A SCOPE'S AREA TAKES ONLY THE BARS OVER ITS AREA: an identity scope standing the chain in an area 45
    /// down, under bars 60 deep, has the heading stand 15 down in it and the scroller keep 45 clear - the scope placing
    /// it as a ZStack does, by its area.
    func testAHeadInAScopesAreaTakesOnlyTheBarsOverItsArea() throws {
        let bench = LayoutBench()
        bench.mounted {
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .area(.absolute(Rect(x: 0, y: 45, width: 300, height: 200)))
                .identityScope(keeping: [1])
                .node
        }
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let head = try XCTUnwrap(room.roomChainHead)
        let bounds = Rect(x: 0, y: 0, width: 300, height: 200)
        let chain = try XCTUnwrap(head.insetChainToPlaceChildren(in: bounds, measure: measure))
        XCTAssertEqual(chain.frame(of: try XCTUnwrap(head.insetLayer)), Rect(x: 0, y: 15, width: 300, height: 30))
        XCTAssertEqual(chain.clearance.top, 45, "the bars' last 15 and the heading")
    }

    /// A PAGE AND ITS FIRST CHAIN TRADE THE CLEARANCE IN ONE UPDATE: the one scroller of a page under bars 60 deep keeps
    /// 60; a first inset 30 deep coming takes 90 from it - the page laying itself out first keeping its 60 until the
    /// chain stands - and going gives the page its 60 back: never nothing on the way.
    func testAPageAndItsFirstChainTradeTheClearanceInOneUpdate() throws {
        let bench = LayoutBench()
        let inset = State(wrappedValue: false)
        @ViewBuilder func rows() -> some View {
            let column = VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).id("rows")
            if inset.wrappedValue { column.safeAreaInset(edge: .top) { Text("Thirty") } } else { column }
        }
        bench.mounted { rows().identityScope(keeping: ["rows"]).node }
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let scroller = try XCTUnwrap(room.pageScroller)
        let recording = RoomScroller()
        (scroller.native as? NoView)?.scroller = recording
        // What a host does as it lays the room out.
        func laysOut() { layOut(room, on: recording) }
        laysOut()

        inset.wrappedValue = true
        bench.render()
        XCTAssertTrue(room.pageScroller === scroller, "the same scroller under the chain")
        laysOut()
        let head = try XCTUnwrap(room.roomChainHead)
        head.placesChildren(by: try XCTUnwrap(head.insetChainToPlaceChildren(in: whole, measure: measure)))
        laysOut()

        inset.wrappedValue = false
        bench.render()
        XCTAssertTrue(room.pageScroller === scroller, "the same scroller under the page")
        laysOut()
        XCTAssertEqual(Self.turns(recording.applied.map(\.top)), [60, 90, 60], "never nothing on the way")
    }

    /// A ROOM HANDS AN OUTER CHAIN BACK TO ITS KEPT INNER ONE: under bars 60 deep, a heading 30 outside a kept inset 20
    /// keeps 110; the outer heading gone, the room laying itself out before the inner inset stands adds nothing of its
    /// own - 110 straight to 80, never 170.
    func testARoomHandsAnOuterChainBackToItsKeptInnerOne() throws {
        let bench = LayoutBench()
        let outer = State(wrappedValue: true)
        @ViewBuilder func rows() -> some View {
            let inner = VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Twenty") }.id("inner")
            if outer.wrappedValue { inner.safeAreaInset(edge: .top) { Text("Thirty") } } else { inner }
        }
        bench.mounted { rows().identityScope(keeping: ["inner"]).node }
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let scroller = try XCTUnwrap(room.pageScroller)
        let recording = RoomScroller()
        (scroller.native as? NoView)?.scroller = recording
        func laysOut() { layOut(room, on: recording) }
        func headPlaces() throws {
            let head = try XCTUnwrap(room.roomChainHead)
            head.placesChildren(by: try XCTUnwrap(head.insetChainToPlaceChildren(in: whole, measure: measure)))
        }
        laysOut()
        try headPlaces()
        outer.wrappedValue = false
        bench.render()
        XCTAssertTrue(room.pageScroller === scroller, "the same scroller")
        laysOut()
        try headPlaces()
        XCTAssertEqual(Self.turns(recording.applied.map(\.top)), [60, 110, 80], "never the room's own beside the chain's")
    }

    /// A CHAIN LEAVING AS THE ROOM'S EDGES TURN GIVES THE ROOM ITS NEW CLEARANCE: content under bars 60 deep and a
    /// heading 30 keeps 90; the heading gone and the content clear of the bars in one change, it keeps nothing - at
    /// once, never the room's 60 of before.
    func testAChainLeavingAsTheRoomsEdgesTurnGivesTheRoomItsNewClearance() throws {
        let bench = LayoutBench()
        let chained = State(wrappedValue: true)
        @ViewBuilder func rows() -> some View {
            let column = VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(chained.wrappedValue ? .top : []).id("rows")
            if chained.wrappedValue { column.safeAreaInset(edge: .top) { Text("Thirty") } } else { column }
        }
        bench.mounted { rows().identityScope(keeping: ["rows"]).node }
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let scroller = try XCTUnwrap(room.pageScroller)
        let recording = RoomScroller()
        (scroller.native as? NoView)?.scroller = recording
        layOut(room, on: recording)
        let head = try XCTUnwrap(room.roomChainHead)
        head.placesChildren(by: try XCTUnwrap(head.insetChainToPlaceChildren(in: whole, measure: measure)))
        layOut(room, on: recording)

        chained.wrappedValue = false
        bench.render()
        XCTAssertTrue(room.pageScroller === scroller, "the same scroller")
        XCTAssertEqual(recording.applied.last?.top, 0, "nothing kept clear, at once")
        layOut(room, on: recording)
        XCTAssertEqual(Self.turns(recording.applied.map(\.top)), [60, 90, 0])
    }

    /// A PLAIN ROOM KEEPS CLEAR ONLY THE BARS OVER ITS SCROLLER: a page under bars 60 deep standing its scroller in an
    /// area 40 down keeps 20 clear; an inset of nothing around it changes nothing.
    func testAPlainRoomKeepsClearOnlyTheBarsOverItsScroller() throws {
        let rows = { ZStack { ScrollView { Text("Rows") }.area(.absolute(Rect(x: 0, y: 40, width: 300, height: 300))) } }
        for chained in [false, true] {
            let bench = LayoutBench()
            bench.mounted {
                chained
                    ? rows().ignoresSafeArea(.top).safeAreaInset(edge: .top) { Text("Nothing") }.node
                    : rows().ignoresSafeArea(.top).node
            }
            let room = try XCTUnwrap(bench.element(.page))
            room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
            let recording = RoomScroller()
            (try XCTUnwrap(room.pageScroller).native as? NoView)?.scroller = recording
            layOut(room, on: recording)
            if let head = room.roomChainHead {
                head.placesChildren(by: try XCTUnwrap(
                    head.insetChainToPlaceChildren(in: whole, measure: measure)))
                layOut(room, on: recording)
            }
            XCTAssertEqual(recording.applied.last?.top, 20, "the bars' last 20 over the scroller, chained: \(chained)")
        }
    }

    /// A HEAD OVERFLOWING ITS ROOM KEEPS THE ROOM WHERE IT STANDS: a chain 200 tall a scope stands 20 above the page,
    /// under bars 60 deep, stands its heading 80 down in it - on the bars' foot, not 20 into them.
    func testAHeadOverflowingItsRoomKeepsTheRoomWhereItStands() throws {
        let bench = LayoutBench()
        bench.mounted {
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .area(.absolute(Rect(x: 0, y: -20, width: 300, height: 200)))
                .identityScope(keeping: [1])
                .node
        }
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let head = try XCTUnwrap(room.roomChainHead)
        let chain = try XCTUnwrap(head.insetChainToPlaceChildren(
            in: Rect(x: 0, y: 0, width: 300, height: 200), measure: measure))
        XCTAssertEqual(chain.frame(of: try XCTUnwrap(head.insetLayer)), Rect(x: 0, y: 80, width: 300, height: 30))
    }

    /// A ROOM'S CHAIN KEEPS THE GROUND ITS ROOM GAVE IT: bars 60 deep over a ground reaching 25 down stand a heading
    /// whose ground begins 25 down.
    func testARoomsChainKeepsTheGroundItsRoomGaveIt() throws {
        let bench = LayoutBench()
        bench.mounted {
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: Rect(x: 0, y: 25, width: 300, height: 575)))
        let head = try XCTUnwrap(room.roomChainHead)
        let chain = try XCTUnwrap(head.insetChainToPlaceChildren(in: whole, measure: measure))
        XCTAssertEqual(chain.places.first?.ground.y, 25)
    }

    /// What a host does as it lays `room` out, its scroller `recording`.
    private func layOut(_ room: MountedElement, on recording: RoomScroller) {
        room.keepsScrollerClear(measure: measure)
    }

    /// `values` with each run of one value told once.
    private static func turns(_ values: [Double]) -> [Double] {
        values.reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }

    /// A ROOM LAYS OUT AGAIN AS WHAT ITS CONTENT STANDS BY TURNS: rows coming in place of words in a stack let under the
    /// bars; content ignoring no edge in a scope in place of content that does; a start that is the other side now -
    /// none of it a word of a view that stays.
    func testARoomLaysOutAgainAsWhatItsContentStandsByTurns() throws {
        let turned = State(wrappedValue: false)
        @ViewBuilder func panes() -> some View {
            if turned.wrappedValue { HStack { Text("List"); Text("Detail") } } else {
                VStack { Text("List") }.ignoresSafeArea(.top)
            }
        }
        let trees: [(what: String, tree: () -> Node)] = [
            ("rows for words", {
                VStack { if turned.wrappedValue { ScrollView { Text("Rows") } } else { Text("Words") } }
                    .ignoresSafeArea(.top).node
            }),
            ("other edges", { panes().identityScope(keeping: [1]).node }),
            ("another start", {
                VStack { Text("Words") }.ignoresSafeArea(.start)
                    .layoutDirection(turned.wrappedValue ? .rightToLeft : .leftToRight).node
            }),
        ]
        for (what, tree) in trees {
            turned.wrappedValue = false
            let bench = LayoutBench()
            bench.mounted(tree)
            let room = try XCTUnwrap(bench.element(.page))
            room.standsContent(in: LayoutSpace(whole: whole, safe: Rect(x: 40, y: 60, width: 260, height: 506), ground: whole))
            room.keepsScrollerClear(measure: measure)
            let native = try XCTUnwrap(room.native as? NoView)
            let laid = native.laidOutAgain
            turned.wrappedValue = true
            bench.render()
            XCTAssertGreaterThan(native.laidOutAgain, laid, what)
        }
    }

    /// A SCROLLER THAT IS ITS PAGE'S NO MORE KEEPS NOTHING OF THE PAGE'S: rows a scope keeps, alone under bars 60 deep, keep
    /// 60 clear; beside a detail, both standing below the bars, nothing; alone again, 60.
    func testAScrollerThatIsItsPagesNoMoreKeepsNothingOfThePages() throws {
        let bench = LayoutBench()
        let beside = State(wrappedValue: false)
        @ViewBuilder func content() -> some View {
            let rows = VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).id("rows")
            if beside.wrappedValue { HStack { rows; Text("Detail") } } else { rows }
        }
        bench.mounted { content().identityScope(keeping: ["rows"]).node }
        let room = try XCTUnwrap(bench.element(.page))
        let space = LayoutSpace(whole: whole, safe: safe, ground: whole)
        room.standsContent(in: space)
        let scroller = try XCTUnwrap(room.pageScroller)
        let recording = RoomScroller()
        (scroller.native as? NoView)?.scroller = recording
        for (stands, kept) in [(false, 60.0), (true, 0), (false, 60)] {
            beside.wrappedValue = stands
            bench.render()
            XCTAssertTrue(bench.element(.scrollView) === scroller, "the same scroller")
            room.standsContent(in: space)
            layOut(room, on: recording)
            XCTAssertEqual(recording.applied.last?.top, kept, "beside a detail: \(stands)")
        }
    }

    /// A PLAIN PAGE'S CHILD KEEPS CLEAR FROM WHERE IT STANDS, not from the page's own edge.
    func testAPlainRoomPlacesItsImmediateScrollerBeforeCountingBars() throws {
        let bench = LayoutBench()
        bench.mounted {
            ScrollView { Text("Rows") }
                .ignoresSafeArea(.top)
                .height(200).alignment(vertical: .top)
                .margin(start: 0, top: 45, end: 0, bottom: 0)
                .node
        }
        let page = try XCTUnwrap(bench.element(.page))
        let scroll = try XCTUnwrap(page.pageScroller)
        let recording = RoomScroller()
        (scroll.native as? NoView)?.scroller = recording

        page.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        page.keepsScrollerClear(measure: measure)

        XCTAssertEqual(recording.applied.last?.top, 15,
                       "only the last 15 points of the bar cover the scroller")
    }

    func testAPlainRoomFollowsAProgramMovingItsScroller() throws {
        let down = State(wrappedValue: 0.0)
        let bench = LayoutBench()
        bench.laid({
            Layout([0], parameters: down.projectedValue) { _ in
                ScrollView { Text("Rows") }
            } placements: { _, y in
                [Placement(Rect(x: 0, y: y, width: 300, height: 140))]
            }
            .ignoresSafeArea(.top)
            .node
        }, room: whole)

        let room = try XCTUnwrap(bench.element(.page))
        let scroll = try XCTUnwrap(room.pageScroller)
        let recording = RoomScroller()
        (scroll.native as? NoView)?.scroller = recording
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        room.keepsScrollerClear(measure: measure)
        XCTAssertEqual(recording.applied.last?.top, 60)

        down.wrappedValue = 45
        bench.frames(120)

        XCTAssertEqual(room.clearanceByItsSpace.top, 15, accuracy: 0.5)
        XCTAssertEqual(recording.applied.last?.top ?? -1, 15, accuracy: 0.5,
                       "the plain room did not update its moving scroller")
    }
}

/// A scroller recording each clearance it applies.
@MainActor
private final class RoomScroller: InsetScroller {
    var standing: (offset: Point, reach: Point) = (.zero, .zero)
    var scrollClearances = ScrollClearances()
    var applied: [Clearance] = []
    func applyClearance(_ value: Clearance) { applied.append(value) }
}
