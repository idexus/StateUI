// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What each edge of a scroller shows as its rows pass the surfaces over it - its room's bars and the bands of the
/// chains reaching it, told from one origin, its window's edge.
@MainActor
final class ScrollEdgesTests: XCTestCase {
    private let whole = Rect(x: 0, y: 0, width: 300, height: 600)
    private let safe = Rect(x: 0, y: 60, width: 300, height: 540)

    private func measure(_ element: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        let words = element.first(type: .text)?.value(.text)?.string ?? ""
        let depth: [String: Double] = ["Thirty": 30, "Twenty": 20]
        return Size(width: width ?? 300, height: depth[words] ?? height ?? 600)
    }

    private var benches: [LayoutBench] = []

    /// A page under bars 60 deep standing its content by `tree`, its space said, and its scroller kept clear as its
    /// host keeps it - by `recording` - each chain at its content placed.
    private func page(_ tree: @escaping () -> Node, recording: EdgeScroller) throws -> MountedElement {
        let bench = LayoutBench()
        benches.append(bench)
        bench.mounted(tree)
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let scroller = try XCTUnwrap(room.pageScroller)
        (scroller.native as? NoView)?.scroller = recording
        room.keepsScrollerClear(measure: measure)
        if let head = room.roomChainHead {
            head.placesChildren(by: try XCTUnwrap(
                head.insetChainToPlaceChildren(in: whole, measure: measure)))
        }
        return scroller
    }

    /// A BAR AND AN INSET SHARE ONE BOUNDARY: bars 60 deep and a heading 30 below them, rows let under both, stand one
    /// ground 90 deep with its line at 90 - bare while the rows rest clear of them, shown once they scroll 10 under.
    func testABarAndAnInsetShareOneBoundary() throws {
        let recording = EdgeScroller()
        let scroller = try page({
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }, recording: recording)
        let top = try XCTUnwrap(scroller.scrollEdges[.top])
        XCTAssertEqual(top.boundary.groups.map { [$0.outer, $0.inner] }, [[0, 90]], "one ground")
        XCTAssertEqual(top.boundary.line, 90)
        XCTAssertFalse(top.boundary.covered, "the rows at rest, clear of both")
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        XCTAssertTrue(try XCTUnwrap(scroller.scrollEdges[.top]).boundary.covered, "10 under")
        XCTAssertEqual(scroller.scrollEdges[.top]?.treatment, .automatic)
    }

    /// A GAP IS NO GROUND: a heading 30 and, 16 below it, a heading 20, the rows let under both, stand two grounds - the
    /// inner one shown once the rows pass under it, the outer once they pass under that too.
    func testAGapIsNoGround() throws {
        let recording = EdgeScroller()
        let scroller = try page({
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Twenty") }
                .safeAreaInset(edge: .top, spacing: 16) { Text("Thirty") }
                .scrollEdge(.hard, at: .top)
                .node
        }, recording: recording)
        let groups = { try XCTUnwrap(scroller.scrollEdges[.top]).boundary.groups }
        XCTAssertEqual(try groups().map { [$0.outer, $0.inner] }, [[0, 90], [106, 126]], "the bars with the outer, apart")
        XCTAssertEqual(try groups().map(\.covered), [false, false], "at rest")
        recording.standing = (Point(x: 0, y: 30), Point(x: 0, y: 400))
        XCTAssertEqual(try groups().map(\.covered), [false, true], "under the inner one")
        recording.standing = (Point(x: 0, y: 50), Point(x: 0, y: 400))
        XCTAssertEqual(try groups().map(\.covered), [true, true], "under both")
        XCTAssertEqual(scroller.scrollEdges[.top]?.treatment, .hard, "the page's word")
    }

    /// A PLAIN PAGE'S BAR STANDS BESIDE ITS ROWS: rows standing clear below bars 60 deep show the bars' edge once they
    /// go on past their rest; rows let under them, once they scroll under.
    func testAPlainPagesBarStandsBesideItsRows() throws {
        let beside = EdgeScroller()
        let clear = try page({ VStack { ScrollView { Text("Rows") } }.node }, recording: beside)
        let edge = { (scroller: MountedElement) in try XCTUnwrap(scroller.scrollEdges[.top]).boundary }
        XCTAssertEqual(try edge(clear).groups.map { [$0.outer, $0.inner] }, [[-60, 0]], "beside, ending at its edge")
        XCTAssertFalse(try edge(clear).covered)
        beside.standing = (Point(x: 0, y: 1), Point(x: 0, y: 400))
        XCTAssertTrue(try edge(clear).covered, "the rows gone on")

        let under = EdgeScroller()
        let let_ = try page({ VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).node }, recording: under)
        XCTAssertEqual(try edge(let_).groups.map { [$0.outer, $0.inner] }, [[0, 60]], "over them")
        XCTAssertFalse(try edge(let_).covered, "resting clear of them")
        under.standing = (Point(x: 0, y: 1), Point(x: 0, y: 400))
        XCTAssertTrue(try edge(let_).covered, "under them")
    }

    /// THE EDGE FOLLOWS ITS SCROLLER: rows resting clear under bars 60 deep show them bare at once; told they stand 10
    /// on - a scroll, or a shorter list leaving them past their rest - the edge shows covered, once; told the same
    /// again, nothing is shown.
    func testTheEdgeFollowsItsScroller() throws {
        let recording = EdgeScroller()
        let scroller = try page({ VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).node }, recording: recording)
        let native = try XCTUnwrap(scroller.native as? NoView)
        XCTAssertEqual(native.shownEdges.last?[.top]?.boundary.covered, false, "bare at once")
        let shown = native.shownEdges.count
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()
        XCTAssertEqual(native.shownEdges.count, shown + 1)
        XCTAssertEqual(native.shownEdges.last?[.top]?.boundary.covered, true, "covered as it stands on")
        recording.scrollEdgesChanged()
        XCTAssertEqual(native.shownEdges.count, shown + 1, "the same edges: nothing shown")
    }

    /// A WORD TURNED SHOWS ONLY THE EDGE: a page's word on its top turned from `.automatic` to `.hard` shows the edge
    /// hard, its chain laid out no more for it.
    func testAWordTurnedShowsOnlyTheEdge() throws {
        let treatment = State(wrappedValue: ScrollEdgeTreatment.automatic)
        let recording = EdgeScroller()
        let scroller = try page({
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .scrollEdge(treatment.wrappedValue, at: .top)
                .node
        }, recording: recording)
        let native = try XCTUnwrap(scroller.native as? NoView)
        let head = try XCTUnwrap(benches.last?.element(.page)?.roomChainHead)
        let laid = (head.native as? NoView)?.laidOutAgain
        XCTAssertEqual(native.shownEdges.last?[.top]?.treatment, .automatic)
        treatment.wrappedValue = .hard
        try XCTUnwrap(benches.last).render()
        XCTAssertEqual(native.shownEdges.last?[.top]?.treatment, .hard, "shown hard")
        XCTAssertEqual((head.native as? NoView)?.laidOutAgain, laid, "the chain laid out no more")
    }

    /// The layer of the inset saying `words`, anywhere under `element`.
    private func layer(saying words: String, under element: MountedElement?) -> NoView? {
        guard let element else { return nil }
        if element.type == .safeAreaInset, let layer = element.insetLayer,
           layer.first(type: .text)?.value(.text)?.string == words { return layer.native as? NoView }
        return element.children.lazy.compactMap { self.layer(saying: words, under: $0) }.first
    }

    /// AN INSET DRAWS ITS GROUND WHILE ROWS PASS UNDER IT: a heading 30 below bars 60 deep draws none while the rows
    /// rest clear of it, its own 30 with the edge's line once they scroll 10 under - the bars draw theirs - and none
    /// again as they come back.
    func testAnInsetDrawsItsGroundWhileRowsPassUnderIt() throws {
        let recording = EdgeScroller()
        _ = try page({
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }, recording: recording)
        let heading = try XCTUnwrap(layer(saying: "Thirty", under: benches.last?.element(.page)))
        XCTAssertEqual(heading.shownGrounds, [], "at rest, the layer as written")
        for (stands, ground) in [
            (10.0, InsetGround(side: .top, frame: Rect(x: 0, y: 0, width: 300, height: 30), treatment: .automatic, holdsLine: true, hue: nil)),
            (0, nil),
        ] {
            recording.standing = (Point(x: 0, y: stands), Point(x: 0, y: 400))
            recording.scrollEdgesChanged()
            XCTAssertEqual(heading.shownGrounds.last, .some(ground), "\(stands) on")
        }
        XCTAssertEqual(heading.shownGrounds.count, 2, "told as it turned alone")
    }

    /// INSETS TOUCHING SHARE ONE GROUND, THE INNERMOST'S: a heading 30 and a heading 20 right below it draw one, 50
    /// deep, by the lower one's layer - under the upper one, which draws none; 16 apart, each draws its own, the line
    /// along the lower one alone.
    func testInsetsTouchingShareOneGroundTheInnermosts() throws {
        for (spacing, drawn) in [
            (0.0, ["Twenty": (Rect(x: 0, y: -30, width: 300, height: 50), true)]),
            (16, ["Twenty": (Rect(x: 0, y: 0, width: 300, height: 20), true),
                  "Thirty": (Rect(x: 0, y: 0, width: 300, height: 30), false)]),
        ] {
            let recording = EdgeScroller()
            _ = try page({
                VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) { Text("Twenty") }
                    .safeAreaInset(edge: .top, spacing: spacing) { Text("Thirty") }
                    .node
            }, recording: recording)
            recording.standing = (Point(x: 0, y: 100), Point(x: 0, y: 400))
            recording.scrollEdgesChanged()
            for words in ["Twenty", "Thirty"] {
                let shown = try XCTUnwrap(layer(saying: words, under: benches.last?.element(.page))).shownGrounds.last ?? nil
                XCTAssertEqual(shown?.frame, drawn[words]?.0, "\(words), \(spacing) apart")
                XCTAssertEqual(shown?.holdsLine, drawn[words]?.1, "\(words)'s line, \(spacing) apart")
            }
        }
    }

    /// THE LINE STANDS ALONG THE GROUND'S INNER SIDE, one thick, on whichever side of the room it is - and nowhere where
    /// another ground holds it.
    func testTheLineStandsAlongTheGroundsInnerSide() {
        let frame = Rect(x: 0, y: -30, width: 300, height: 50)
        for (side, line) in [
            (RoomSide.top, Rect(x: 0, y: 19, width: 300, height: 1)), (.bottom, Rect(x: 0, y: -30, width: 300, height: 1)),
            (.left, Rect(x: 299, y: -30, width: 1, height: 50)), (.right, Rect(x: 0, y: -30, width: 1, height: 50)),
        ] {
            let ground = { InsetGround(side: side, frame: frame, treatment: .hard, holdsLine: $0, hue: nil) }
            XCTAssertEqual(ground(true).lineFrame, line, "\(side)")
            XCTAssertNil(ground(false).lineFrame, "\(side)")
        }
    }

    /// A GROUND TAKES ITS PAGE'S HUE, and another as the page's background turns, with no scroll between.
    func testAGroundTakesItsPagesHue() throws {
        let color = State(wrappedValue: Color.red)
        let recording = EdgeScroller()
        _ = try page({
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .pageBackground(color.wrappedValue)
                .node
        }, recording: recording)
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()
        let page = try XCTUnwrap(benches.last?.element(.page))
        let heading = try XCTUnwrap(layer(saying: "Thirty", under: page))
        XCTAssertNotNil(page.pageHue, "the page says its background")
        XCTAssertEqual(heading.shownGrounds.last??.hue, page.pageHue)
        let red = page.pageHue
        color.wrappedValue = .blue
        try XCTUnwrap(benches.last).render()
        XCTAssertNotEqual(page.pageHue, red)
        XCTAssertEqual(heading.shownGrounds.last??.hue, page.pageHue, "the page's as it turned")
    }

    /// A POPOVER'S GROUND TAKES NO PAGE'S HUE: it stands on its platform's own surface, whatever page it opens over.
    func testAPopoversGroundTakesNoPagesHue() throws {
        let shown = State(wrappedValue: true)
        let bench = LayoutBench()
        benches.append(bench)
        bench.mounted {
            Text("Anchor")
                .popover(isPresented: shown.projectedValue) {
                    VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                        .safeAreaInset(edge: .top) { Text("Thirty") }
                }
                .pageBackground(.red)
                .node
        }
        XCTAssertNotNil(try XCTUnwrap(bench.element(.page)).pageHue, "the page under it says its background")
        let room = try XCTUnwrap(bench.element(.popover))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let recording = EdgeScroller()
        (try XCTUnwrap(room.pageScroller).native as? NoView)?.scroller = recording
        room.keepsScrollerClear(measure: measure)
        let head = try XCTUnwrap(room.roomChainHead)
        head.placesChildren(by: try XCTUnwrap(head.insetChainToPlaceChildren(in: whole, measure: measure)))
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()

        let ground = try XCTUnwrap(try XCTUnwrap(layer(saying: "Thirty", under: room)).shownGrounds.last, "a ground told")
        XCTAssertNotNil(ground, "over the rows under it")
        XCTAssertNil(ground?.hue, "in no page's hue")
    }

    /// A SCROLLER THAT LEAVES TAKES THE GROUND ITS ROWS HAD WITH IT: rows scrolled under a heading replaced by others at
    /// rest leave the heading bare.
    func testAScrollerThatLeavesTakesItsGroundWithIt() throws {
        let first = State(wrappedValue: true)
        let recording = EdgeScroller()
        _ = try page({
            VStack { ScrollView { Text("Rows") }.id(first.wrappedValue ? "first" : "second") }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }, recording: recording)
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()
        let bench = try XCTUnwrap(benches.last)
        let heading = try XCTUnwrap(layer(saying: "Thirty", under: bench.element(.page)))
        XCTAssertNotNil(heading.shownGrounds.last ?? nil, "the rows under it")
        first.wrappedValue = false
        bench.render()
        let room = try XCTUnwrap(bench.element(.page))
        let next = EdgeScroller()
        (try XCTUnwrap(room.pageScroller).native as? NoView)?.scroller = next
        room.keepsScrollerClear(measure: measure)
        let head = try XCTUnwrap(room.roomChainHead)
        head.placesChildren(by: try XCTUnwrap(
            head.insetChainToPlaceChildren(in: whole, measure: measure)))
        XCTAssertEqual(heading.shownGrounds.last, .some(nil), "the others at rest, clear of it")
    }

    /// A SCROLLER DRAWN NO MORE TAKES ITS EDGES OFF THE INSETS OVER IT: what its toolkit hung on a heading goes with it,
    /// so the heading over what comes in its place draws its own.
    func testAScrollerDrawnNoMoreTakesItsEdgesOffTheInsetsOverIt() throws {
        let scrolls = State(wrappedValue: true)
        let scroller = try page({
            VStack {
                if scrolls.wrappedValue { ScrollView { Text("Rows") } } else { Text("Still") }
            }
            .ignoresSafeArea(.top).safeAreaInset(edge: .top) { Text("Thirty") }.node
        }, recording: EdgeScroller())
        let rows = try XCTUnwrap(scroller.native as? NoView)
        XCTAssertEqual(rows.shownEdges.last?.isEmpty, false, "its edge under the heading")
        scrolls.wrappedValue = false
        try XCTUnwrap(benches.last).render()
        XCTAssertEqual(rows.shownEdges.last, [:], "none as it goes")
    }

    /// A WORD OF NO EDGE TAKES THE GROUND AWAY: a heading rows pass under draws its ground hard as the page says so,
    /// and none as it says `.none`, with no scroll between.
    func testAWordOfNoEdgeTakesTheGroundAway() throws {
        let treatment = State(wrappedValue: ScrollEdgeTreatment.hard)
        let recording = EdgeScroller()
        _ = try page({
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .scrollEdge(treatment.wrappedValue, at: .top)
                .node
        }, recording: recording)
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()
        let heading = try XCTUnwrap(layer(saying: "Thirty", under: benches.last?.element(.page)))
        XCTAssertEqual(heading.shownGrounds.last??.treatment, .hard)
        treatment.wrappedValue = .none
        try XCTUnwrap(benches.last).render()
        XCTAssertEqual(heading.shownGrounds.last, .some(nil), "the layer as written")
    }

    /// TWO PANES SHOW THEIR OWN EDGES: rows scrolled under one pane's heading draw that heading's ground, the pane beside
    /// it bare until its own rows scroll.
    func testTwoPanesShowTheirOwnEdges() throws {
        let bench = LayoutBench()
        benches.append(bench)
        bench.mounted {
            HStack {
                Grid { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) { Text("Thirty") }
                Grid { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) { Text("Twenty") }
            }.node
        }
        let panes = try XCTUnwrap(bench.element(.page)?.arrangedChildren.first).arrangedChildren
        XCTAssertEqual(panes.count, 2)
        let rows = [EdgeScroller(), EdgeScroller()]
        for (pane, rows) in zip(panes, rows) {
            (pane.first(type: .scrollView)?.native as? NoView)?.scroller = rows
            pane.placesChildren(by: try XCTUnwrap(
                pane.insetChainPlaces(in: whole, space: nil, measure: measure)))
        }
        let headings = [try XCTUnwrap(layer(saying: "Thirty", under: panes[0])),
                        try XCTUnwrap(layer(saying: "Twenty", under: panes[1]))]
        for (scrolled, drawn) in [(0, [true, false]), (1, [true, true])] {
            rows[scrolled].standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
            rows[scrolled].scrollEdgesChanged()
            XCTAssertEqual(headings.map { ($0.shownGrounds.last ?? nil) != nil }, drawn, "pane \(scrolled) scrolled")
        }
    }

    /// A HEADING OVER ROWS BESIDE A BAR DRAWS ITS OWN GROUND, the bar's apart: under a plain page's bar 60 deep, which
    /// its rows stand below, a heading 30 whose spacing of -10 stands it over them draws one its own depth at rest.
    func testAHeadingOverRowsBesideABarDrawsItsOwnGround() throws {
        let scroller = try page({
            Grid { ScrollView { Text("Rows") } }
                .safeAreaInset(edge: .top, spacing: -10) { Text("Thirty") }
                .node
        }, recording: EdgeScroller())
        let boundary = try XCTUnwrap(scroller.scrollEdges[.top]).boundary
        XCTAssertEqual(boundary.line, 10, "the heading's foot, 10 into the rows")
        let heading = try XCTUnwrap(layer(saying: "Thirty", under: benches.last?.element(.page)))
        XCTAssertEqual(heading.shownGrounds.last??.frame, Rect(x: 0, y: 0, width: 300, height: 30), "the bar draws its own")
    }

    /// ANOTHER SCROLLER IN A CHAIN'S CONTENT LAYS THE CHAIN OUT AGAIN, the view holding it standing as it stood: rows
    /// replaced by others, by a picture, and by rows again - each kept clear by the chain as it places - and not for
    /// a change leaving the scroller.
    func testAnotherScrollerInAChainsContentLaysTheChainOutAgain() throws {
        let shows = State(wrappedValue: 0)
        _ = try page({
            VStack {
                if shows.wrappedValue == 2 {
                    Text("Long")
                } else {
                    ScrollView { Text("Rows") }.id(shows.wrappedValue)
                }
            }
            .ignoresSafeArea(.top)
            .safeAreaInset(edge: .top) { Text("Thirty") }
            .node
        }, recording: EdgeScroller())
        let bench = try XCTUnwrap(benches.last)
        let head = try XCTUnwrap(bench.element(.page)?.roomChainHead)
        let native = try XCTUnwrap(head.native as? NoView)
        for shown in [1, 2, 3] {
            let laid = native.laidOutAgain
            shows.wrappedValue = shown
            bench.render()
            XCTAssertGreaterThan(native.laidOutAgain, laid, "content \(shown)")
            head.placesChildren(by: try XCTUnwrap(
                head.insetChainToPlaceChildren(in: whole, measure: measure)))
        }
        let laid = native.laidOutAgain
        bench.render()
        XCTAssertEqual(native.laidOutAgain, laid, "the same scroller")
    }

    /// STILL CONTENT STANDS UNDER WHAT REACHES OVER IT: a picture ignoring the top of a room under a heading has the
    /// heading draw its ground at once, with no scroller to follow; the picture clear of it, none.
    func testStillContentStandsUnderWhatReachesOverIt() throws {
        for (under, drawn) in [(SafeAreaEdges.top, true), ([], false)] {
            let bench = LayoutBench()
            benches.append(bench)
            bench.mounted {
                ZStack { Text("Rows") }.ignoresSafeArea(under)
                    .safeAreaInset(edge: .top) { Text("Thirty") }
                    .node
            }
            let head = try XCTUnwrap(bench.element(.page)?.arrangedChildren.first)
            head.placesChildren(by: try XCTUnwrap(
                head.insetChainPlaces(in: whole, space: nil, measure: measure)))
            let heading = try XCTUnwrap(layer(saying: "Thirty", under: head))
            XCTAssertEqual((heading.shownGrounds.last ?? nil) != nil, drawn, "ignoring \(under)")
        }
    }

    /// AN INSET OVERLAPPING ITS CONTENT DRAWS ITS GROUND AT REST: a heading 30 whose spacing of -10 stands it 10 over the
    /// rows, which ignore nothing, draws its ground before any scroll.
    func testAnInsetOverlappingItsContentDrawsItsGroundAtRest() throws {
        _ = try page({
            VStack { ScrollView { Text("Rows") } }
                .safeAreaInset(edge: .top, spacing: -10) { Text("Thirty") }
                .node
        }, recording: EdgeScroller())
        let heading = try XCTUnwrap(layer(saying: "Thirty", under: benches.last?.element(.page)))
        XCTAssertEqual(heading.shownGrounds.last??.frame, Rect(x: 0, y: 0, width: 300, height: 30))
    }

    /// A WORD COMING AND GOING TURNS THE EDGE: a stack coming to say `.hard` at its top shows its scroller's edge hard,
    /// and the platform's own again once it says nothing.
    func testAWordComingAndGoingTurnsTheEdge() throws {
        let says = State(wrappedValue: false)
        let recording = EdgeScroller()
        let scroller = try page({
            let rows = VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).id("rows")
            return says.wrappedValue ? rows.scrollEdge(.hard, at: .top).node : rows.node
        }, recording: recording)
        let native = try XCTUnwrap(scroller.native as? NoView)
        for (word, shown) in [(true, ScrollEdgeTreatment.hard), (false, .automatic)] {
            says.wrappedValue = word
            try XCTUnwrap(benches.last).render()
            XCTAssertTrue(benches.last?.element(.scrollView) === scroller, "the same scroller")
            XCTAssertEqual(native.shownEdges.last?[.top]?.treatment, shown, "said: \(word)")
        }
    }

    /// A ROOM'S BARS SHOW THE EDGE ITS ROWS MAKE, told once as it turns: bare while the rows rest clear of them, their
    /// edge with its line once the rows scroll under - its line an inset's that touches them, and theirs no more.
    func testARoomsBarsShowTheEdgeItsRowsMake() throws {
        for (inset, line) in [(false, true), (true, false)] {
            let recording = EdgeScroller()
            _ = try page({
                let rows = Grid { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                return inset ? rows.safeAreaInset(edge: .top) { Text("Thirty") }.node : rows.node
            }, recording: recording)
            let room = try XCTUnwrap(benches.last?.element(.page))
            let native = try XCTUnwrap(room.native as? NoView)
            XCTAssertNil(room.barEdges[.top], "at rest")
            let told = native.shownBarEdges.count
            recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
            recording.scrollEdgesChanged()
            recording.scrollEdgesChanged()
            XCTAssertEqual(room.barEdges[.top], BarEdge(treatment: .automatic, holdsLine: line), "an inset: \(inset)")
            XCTAssertEqual(native.shownBarEdges.count, told + 1, "told once")
        }
    }

    /// BARS BESIDE THE ROWS SHOW THEIR EDGE WHILE THE ROWS GO ON PAST THEM: at the top once scrolled past their start, at
    /// the foot while short of their end.
    func testBarsBesideTheRowsShowTheirEdgeWhileTheRowsGoOn() throws {
        let recording = EdgeScroller()
        let scroller = try page({ Grid { ScrollView { Text("Rows") } }.node }, recording: recording)
        let room = try XCTUnwrap(scroller.enclosingRoom)
        room.standsContent(in: LayoutSpace(
            whole: whole, safe: Rect(x: 0, y: 60, width: 300, height: 500), ground: whole))
        for (stands, sides) in [(0.0, [RoomSide.bottom]), (200, [.top, .bottom]), (400, [.top])] {
            recording.standing = (Point(x: 0, y: stands), Point(x: 0, y: 400))
            recording.scrollEdgesChanged()
            XCTAssertEqual(Set(room.barEdges.keys), Set(sides), "\(stands) on")
        }
    }

    /// A BAR STANDING OUTSIDE ITS ROOM SHOWS ITS EDGE AS ONE OVER IT: a page beneath its header bar, whose room begins at
    /// the bar's foot, tells the bar's edge while its rows go on past it - and the bar at its foot while they are short of
    /// their end - with an inset touching it holding the line.
    func testABarOutsideItsRoomShowsItsEdge() throws {
        for inset in [false, true] {
            let recording = EdgeScroller()
            let scroller = try page({
                let rows = Grid { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                return inset ? rows.safeAreaInset(edge: .top) { Text("Thirty") }.node : rows.node
            }, recording: recording)
            let room = try XCTUnwrap(scroller.enclosingRoom)
            room.standsContent(in: LayoutSpace(whole: whole, safe: whole, ground: whole))
            if let head = room.roomChainHead {
                head.placesChildren(by: try XCTUnwrap(head.insetChainToPlaceChildren(in: whole, measure: measure)))
            }
            for (stands, top, bottom) in [(0.0, false, true), (100, true, true), (400, true, false)] {
                recording.standing = (Point(x: 0, y: stands), Point(x: 0, y: 400))
                recording.scrollEdgesChanged()
                XCTAssertEqual(room.barEdges[.top] != nil, top, "\(stands) on, an inset: \(inset)")
                XCTAssertEqual(room.barEdges[.bottom] != nil, bottom, "\(stands) on, the foot")
            }
            XCTAssertEqual(room.barEdges[.top]?.holdsLine, !inset, "the line")
        }
    }

    /// CONTENT STANDING STILL UNDER A BAR SHOWS ITS EDGE AT ONCE, and none clear of it.
    func testStillContentUnderABarShowsItsEdge() throws {
        for (under, shown) in [(SafeAreaEdges.top, true), ([], false)] {
            let bench = LayoutBench()
            benches.append(bench)
            bench.mounted { ZStack { Text("Rows") }.ignoresSafeArea(under).node }
            let room = try XCTUnwrap(bench.element(.page))
            room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
            XCTAssertEqual(room.barEdges[.top] != nil, shown, "ignoring \(under)")
        }
    }

    /// A WORD ON AN ARRANGEMENT IS HEARD BY ITS PAGES' SCROLLERS, and one on a page's content before it: a stack keeps
    /// what is declared on it apart from its pages.
    func testAWordOnAnArrangementIsHeardByItsPagesScrollers() throws {
        func word(_ treatment: ScrollEdgeTreatment, _ id: String) -> HostPatch {
            var word = HostPatch(id: .named(id), type: .scrollEdge)
            word.properties = [ScrollEdgeContract.edges.token: SafeAreaEdges.top.memberValue,
                               ScrollEdgeContract.treatment.token: treatment.memberValue]
            return word
        }
        func stack(_ said: ScrollEdgeTreatment?, inside: ScrollEdgeTreatment? = nil) -> HostPatch {
            var rows = HostPatch(id: .named("rows"), type: .grid)
            rows.children = .arranged([HostPatch(id: .named("scroller"), type: .scrollView)]
                + (inside.map { [word($0, "inner")] } ?? []))
            var page = HostPatch(id: .named("page"), type: .page)
            page.children = .arranged([rows])
            var stack = HostPatch(id: .named("stack"), type: .navigationStack)
            stack.children = .arranged([page] + (said.map { [word($0, "outer")] } ?? []))
            return stack
        }
        let runtime = HostRuntime.still()
        for (said, inside, heard) in [(nil, nil, .automatic), (.hard, nil, .hard),
                                      (.hard, ScrollEdgeTreatment.none, ScrollEdgeTreatment.none)]
            as [(ScrollEdgeTreatment?, ScrollEdgeTreatment?, ScrollEdgeTreatment)] {
            runtime.tree.apply(stack(said, inside: inside), complete: true)
            let scroller = try XCTUnwrap(runtime.tree.root?.first(type: .scrollView))
            XCTAssertEqual(scroller.scrollEdgeTreatment(at: .top), heard, "said \(String(describing: said))")
        }
    }

    /// A WORD SAYS THE BARS' EDGES TOO, with no scroll between: hard, none, and the platform's own again.
    func testAWordSaysTheBarsEdgesToo() throws {
        let treatment = State<ScrollEdgeTreatment?>(wrappedValue: nil)
        let recording = EdgeScroller()
        _ = try page({
            let rows = Grid { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).id("rows")
            return treatment.wrappedValue.map { rows.scrollEdge($0, at: .top).node } ?? rows.node
        }, recording: recording)
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()
        let room = try XCTUnwrap(benches.last?.element(.page))
        for (word, shown) in [(ScrollEdgeTreatment.hard, ScrollEdgeTreatment.hard), (ScrollEdgeTreatment.none, nil), (nil, .automatic)]
            as [(ScrollEdgeTreatment?, ScrollEdgeTreatment?)] {
            treatment.wrappedValue = word
            try XCTUnwrap(benches.last).render()
            XCTAssertEqual(room.barEdges[.top]?.treatment, shown, "said \(String(describing: word))")
        }
    }

    /// EVERY LAYER OVER AN EDGE IS NAMED WITH IT, the outermost first: two headings under a page's bars.
    func testEveryLayerOverAnEdgeIsNamedWithIt() throws {
        let scroller = try page({
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Twenty") }
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }, recording: EdgeScroller())
        let top = try XCTUnwrap(scroller.scrollEdges[.top])
        let said = scroller.insetLayers(over: top).map { $0.first(type: .text)?.value(.text)?.string }
        XCTAssertEqual(said, ["Thirty", "Twenty"])
    }

    /// A SCROLLER MADE ANEW IN ITS PLACE LAYS THE CHAIN OUT AGAIN: a view showing rows in one branch of its body and words in
    /// the other stands one element replaced, its holder's children the same.
    func testAScrollerMadeAnewInItsPlaceLaysTheChainOutAgain() throws {
        let listed = State(wrappedValue: true)
        _ = try page({
            VStack { RowsOrWords(listed: listed.wrappedValue) }
                .ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }, recording: EdgeScroller())
        let bench = try XCTUnwrap(benches.last)
        let head = try XCTUnwrap(bench.element(.page)?.roomChainHead)
        let native = try XCTUnwrap(head.native as? NoView)
        for shows in [false, true] {
            let laid = native.laidOutAgain
            listed.wrappedValue = shows
            bench.render()
            XCTAssertGreaterThan(native.laidOutAgain, laid, "listed: \(shows)")
            head.placesChildren(by: try XCTUnwrap(head.insetChainToPlaceChildren(in: whole, measure: measure)))
        }
    }

    /// AN INSET THAT BEGINS ITS CHAIN NO MORE DRAWS NOTHING OF ITS OWN: a kept heading 20 over still content, then a heading
    /// 30 around it, draw one ground 50 deep - and one still as the page's background turns.
    func testAnInsetThatBeginsItsChainNoMoreDrawsNothingOfItsOwn() throws {
        let (outer, color) = (State(wrappedValue: false), State(wrappedValue: Color.red))
        @ViewBuilder func headed() -> some View {
            let inner = ZStack { Text("Rows") }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Twenty") }.id("inner")
            if outer.wrappedValue { inner.safeAreaInset(edge: .top) { Text("Thirty") } } else { inner }
        }
        let bench = LayoutBench()
        benches.append(bench)
        bench.mounted { headed().identityScope(keeping: ["inner"]).pageBackground(color.wrappedValue).node }
        func place() throws {
            let head = try XCTUnwrap(bench.element(.page)?.roomChainHead)
            head.placesChildren(by: try XCTUnwrap(head.insetChainPlaces(in: whole, space: nil, measure: measure)))
        }
        try place()
        let heading = try XCTUnwrap(layer(saying: "Twenty", under: bench.element(.page)))
        XCTAssertEqual(heading.shownGrounds.last??.frame, Rect(x: 0, y: 0, width: 300, height: 20), "alone")
        outer.wrappedValue = true
        bench.render()
        try place()
        let both = Rect(x: 0, y: -30, width: 300, height: 50)
        XCTAssertEqual(heading.shownGrounds.last??.frame, both, "one ground under both")
        color.wrappedValue = .blue
        bench.render()
        XCTAssertEqual(heading.shownGrounds.last??.frame, both, "one ground still, in the page's new hue")
    }

    /// A panel's bottom inset leaves the page's top bar in the same scroller's boundary.
    func testAPanelsChainKeepsThePagesOwnBarEdges() throws {
        let recording = EdgeScroller()
        let scroller = try page({
            ZStack {
                ScrollView { Text("Rows") }
                    .ignoresSafeArea(.bottom)
                    .safeAreaInset(edge: .bottom) { Text("Twenty") }
            }
            .ignoresSafeArea(.top)
            .node
        }, recording: recording)
        let room = try XCTUnwrap(benches.last?.element(.page))
        XCTAssertNil(room.roomChainHead)
        let panel = try XCTUnwrap(room.first(type: .safeAreaInset))
        let placed = try XCTUnwrap(panel.insetChainPlaces(in: whole, space: nil, measure: measure))
        panel.placesChildren(by: placed)

        XCTAssertEqual(recording.scrollClearances.room.top, 60)
        XCTAssertEqual(recording.scrollClearances.chain?.bottom, 20)
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()
        XCTAssertEqual(scroller.scrollEdges[.top]?.boundary.covered, true, "the page's bar")
        XCTAssertEqual(room.barEdges[.top]?.treatment, .automatic, "the bar over the panel")
        XCTAssertNotNil(scroller.scrollEdges[.bottom], "the panel's own inset")
    }

    /// A scroller reports one position for the edge and its bar.
    func testOneScrollReadsOneStandingForTheEdgesAndTheBars() throws {
        let bench = LayoutBench()
        benches.append(bench)
        bench.mounted { ZStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).node }
        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let scroller = try XCTUnwrap(room.pageScroller)
        let recording = CountingEdgeScroller()
        (scroller.native as? NoView)?.scroller = recording
        room.keepsScrollerClear(measure: measure)

        recording.reads = 0
        recording.scrollEdgesChanged()
        XCTAssertEqual(recording.reads, 1, "one native position per scroll report")
    }

    /// STILL CONTENT'S WORD IS ITS BAR'S AND ITS INSET'S ALIKE: a picture let under both, saying how its top shows inside the
    /// chain, has the bar and the heading touching it show that.
    func testStillContentsWordIsItsBarsAndItsInsetsAlike() throws {
        for (word, shown) in [(ScrollEdgeTreatment.hard, ScrollEdgeTreatment.hard), (.none, nil), (.automatic, .automatic)]
            as [(ScrollEdgeTreatment, ScrollEdgeTreatment?)] {
            let bench = LayoutBench()
            benches.append(bench)
            bench.mounted {
                ZStack { Text("Picture") }.ignoresSafeArea(.top).scrollEdge(word, at: .top)
                    .safeAreaInset(edge: .top) { Text("Thirty") }
                    .node
            }
            let room = try XCTUnwrap(bench.element(.page))
            room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
            let head = try XCTUnwrap(room.roomChainHead)
            head.placesChildren(by: try XCTUnwrap(head.insetChainToPlaceChildren(in: whole, measure: measure)))
            let ground = try XCTUnwrap(layer(saying: "Thirty", under: room)).shownGrounds.last ?? nil
            XCTAssertEqual(ground?.treatment, shown, "the heading, said \(word)")
            XCTAssertEqual(room.barEdges[.top]?.treatment, shown, "the bar, said \(word)")
        }
    }

    /// A BAR'S EDGE TAKES ITS PAGE'S HUE as an inset's ground does, and another as the background turns, with no scroll.
    func testABarsEdgeTakesItsPagesHue() throws {
        let color = State(wrappedValue: Color.red)
        let recording = EdgeScroller()
        _ = try page({
            Grid { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).pageBackground(color.wrappedValue).node
        }, recording: recording)
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()
        let page = try XCTUnwrap(benches.last?.element(.page))
        let native = try XCTUnwrap(page.native as? NoView)
        let told = native.shownBarEdges.count
        color.wrappedValue = .blue
        try XCTUnwrap(benches.last).render()
        XCTAssertEqual(native.shownBarEdges.count, told + 1, "told as the hue turned")
    }

    /// A SHEET'S GROUND TURNS WITH THE ARRANGEMENT PRESENTING IT: a sheet declared on a stack, its page saying no
    /// background, has its heading's ground take the stack's new one, with no scroll between.
    func testASheetsGroundTurnsWithTheArrangementPresentingIt() throws {
        func patch(_ id: String, _ type: NodeType, _ children: [HostPatch] = []) -> HostPatch {
            var patch = HostPatch(id: .named(id), type: type)
            patch.children = .arranged(children)
            return patch
        }
        func stack(_ color: Color) -> HostPatch {
            var rows = patch("rows", .grid, [patch("scroller", .scrollView)])
            rows.properties = [.ignoresSafeArea: SafeAreaEdges.top.memberValue]
            var words = patch("words", .text)
            words.properties = [.text: .string("Thirty")]
            var inset = patch("inset", .safeAreaInset, [rows, patch("layer", .zStack, [words])])
            inset.wrapsContent = true
            inset.properties = [SafeAreaInsetContract.edge.token: SafeAreaEdge.top.memberValue]
            var stack = patch("stack", .navigationStack, [
                patch("root", .page), patch("sheet", .sheet, [patch("page", .page, [inset])]),
            ])
            stack.properties = [.background: Material.color(color).memberValue]
            return stack
        }
        let runtime = HostRuntime.still()
        runtime.tree.apply(stack(.red), complete: true)
        let room = try XCTUnwrap(runtime.tree.root?.first(id: .named("page")))
        let recording = EdgeScroller()
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        (try XCTUnwrap(room.pageScroller).native as? NoView)?.scroller = recording
        room.keepsScrollerClear(measure: measure)
        let head = try XCTUnwrap(room.roomChainHead)
        head.placesChildren(by: try XCTUnwrap(head.insetChainToPlaceChildren(in: whole, measure: measure)))
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()
        let heading = try XCTUnwrap(layer(saying: "Thirty", under: room))
        XCTAssertEqual(heading.shownGrounds.last??.hue, room.pageHue)

        runtime.tree.apply(stack(.blue), complete: true)
        XCTAssertEqual(heading.shownGrounds.last??.hue, room.pageHue, "the stack's as it turned")
    }

    /// A WINDOW'S BAR STANDS PAST AN ARRANGEMENT'S INSET WHILE THE INSET SHOWS: the pages are told as its view hides and comes.
    func testPagesAreToldAsAnArrangementsInsetHides() throws {
        func patch(_ id: String, _ type: NodeType, _ children: [HostPatch] = []) -> HostPatch {
            var patch = HostPatch(id: .named(id), type: type)
            patch.children = .arranged(children)
            return patch
        }
        func stack(shows: Bool) -> HostPatch {
            var banner = patch("banner", .text)
            banner.properties = [.isVisible: .bool(shows)]
            var inset = patch("inset", .safeAreaInset, [patch("layer", .zStack, [banner])])
            inset.properties = [SafeAreaInsetContract.edge.token: SafeAreaEdge.top.memberValue]
            return patch("stack", .navigationStack, [patch("page", .page), inset])
        }
        let runtime = HostRuntime.still()
        runtime.tree.apply(stack(shows: true), complete: true)
        let page = try XCTUnwrap(runtime.tree.root?.first(id: .named("page")))
        XCTAssertTrue(page.standsPastAnArrangementsInset(at: .top))
        let native = try XCTUnwrap(page.native as? NoView)
        let told = native.shownBarEdges.count
        runtime.tree.apply(stack(shows: false), complete: true)
        XCTAssertFalse(page.standsPastAnArrangementsInset(at: .top))
        XCTAssertEqual(native.shownBarEdges.count, told + 1, "its window's bar reads its edges again")
    }

    /// A WORD THAT CHANGES ON STILL CONTENT REACHES THE INSET OVER IT, as it reaches the bar.
    func testStillContentsBoundWordTurnsTheInsetAlreadyOverIt() throws {
        let word = State(wrappedValue: ScrollEdgeTreatment.hard)
        let bench = LayoutBench()
        bench.mounted {
            ZStack { Text("Picture") }
                .ignoresSafeArea(.top)
                .scrollEdge(word.projectedValue, at: .top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }

        let room = try XCTUnwrap(bench.element(.page))
        room.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        let head = try XCTUnwrap(room.roomChainHead)
        head.placesChildren(by: try XCTUnwrap(
            head.insetChainToPlaceChildren(in: whole, measure: measure)))
        let heading = try XCTUnwrap(head.insetLayer)

        XCTAssertEqual(heading.shownGround?.treatment, .hard)
        XCTAssertEqual(room.barEdges[.top]?.treatment, .hard)

        word.wrappedValue = .none
        bench.frames(2)

        XCTAssertNil(room.barEdges[.top])
        XCTAssertNil(heading.shownGround,
                     "the heading heard the same new word as the bar")
    }
}

/// A scroller standing where a test says, keeping clear what it is told.
@MainActor
final class EdgeScroller: InsetScroller {
    var standing: (offset: Point, reach: Point) = (.zero, Point(x: 0, y: 400))
    var scrollClearances = ScrollClearances()
    func applyClearance(_ value: Clearance) {}
}

/// A view showing rows in one branch of its body, words in the other.
private struct RowsOrWords: View {
    let listed: Bool
    var body: some View { if listed { ScrollView { Text("Rows") } } else { Text("Long") } }
}

@MainActor
private final class CountingEdgeScroller: InsetScroller {
    var reads = 0
    var scrollClearances = ScrollClearances()

    var standing: (offset: Point, reach: Point) {
        reads += 1
        return (Point(x: 0, y: 10), Point(x: 0, y: 400))
    }

    func applyClearance(_ value: Clearance) {}
}
