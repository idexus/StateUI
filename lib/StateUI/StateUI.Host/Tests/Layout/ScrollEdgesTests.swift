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
        room.keepClear(on: recording, standardSpacing: 8, measure: measure)
        if let head = room.roomChainHead {
            head.placesChildren(by: try XCTUnwrap(
                head.insetChainToPlaceChildren(in: whole, standardSpacing: 8, measure: measure)))
        }
        return scroller
    }

    /// A BAR AND AN INSET SHARE ONE BOUNDARY: bars 60 deep and a heading 30 below them, rows let under both, stand one
    /// ground 90 deep with its line at 90 - bare while the rows rest clear of them, shown once they scroll 10 under.
    func testABarAndAnInsetShareOneBoundary() throws {
        let recording = EdgeScroller()
        let scroller = try page({
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top, spacing: 0) { Text("Thirty") }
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
                .safeAreaInset(edge: .top, spacing: 0) { Text("Twenty") }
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
        recording.localEdgesChanged()
        XCTAssertEqual(native.shownEdges.count, shown + 1)
        XCTAssertEqual(native.shownEdges.last?[.top]?.boundary.covered, true, "covered as it stands on")
        recording.localEdgesChanged()
        XCTAssertEqual(native.shownEdges.count, shown + 1, "the same edges: nothing shown")
    }

    /// A WORD TURNED SHOWS ONLY THE EDGE: a page's word on its top turned from `.automatic` to `.hard` shows the edge
    /// hard, its chain laid out no more for it.
    func testAWordTurnedShowsOnlyTheEdge() throws {
        let treatment = State(wrappedValue: ScrollEdgeTreatment.automatic)
        let recording = EdgeScroller()
        let scroller = try page({
            VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top, spacing: 0) { Text("Thirty") }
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
}

/// A scroller standing where a test says, keeping clear what it is told.
@MainActor
final class EdgeScroller: InsetScroller {
    var standing: (offset: Point, reach: Point) = (.zero, Point(x: 0, y: 400))
    var scrollClearances = ScrollClearances()
    func applyClearance(_ value: Clearance) {}
}
