// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What an edge of a scroller's room shows as its rows pass the bar and the insets over it, and which word on it
/// counts.
@MainActor
final class ScrollBoundaryTests: XCTestCase {
    private typealias Surface = ScrollBoundary.Surface

    /// A BAR OVER ROWS RUNNING UNDER IT SHOWS ITS EDGE ONCE THEY SCROLL PAST THEIR REST: the first row rests clear
    /// below it, and a half point is still at rest.
    func testABarShowsItsEdgeOnceTheRowsScrollPastTheirRest() {
        let bar = [Surface(outer: 0, inner: 60)]
        XCTAssertFalse(ScrollBoundary(surfaces: bar, resting: 60, scrolled: 0, runsUnder: true).covered)
        XCTAssertFalse(ScrollBoundary(surfaces: bar, resting: 60, scrolled: 0.5, runsUnder: true).covered)
        XCTAssertTrue(ScrollBoundary(surfaces: bar, resting: 60, scrolled: 1, runsUnder: true).covered)
        XCTAssertEqual(ScrollBoundary(surfaces: bar, resting: 60, scrolled: 1, runsUnder: true).line, 60)
    }

    /// AN INSET STANDING APART FROM THE ROWS SHOWS ITS EDGE ONLY ONCE THEY REACH IT, AND ONE THEY OVERLAP SHOWS IT
    /// AT REST: a 40-point heading 16 apart is covered past 16 scrolled; 16 over its foot, covered at once.
    func testAnInsetShowsItsEdgeWhenTheRowsActuallyReachIt() {
        let heading = [Surface(outer: 0, inner: 40)]
        XCTAssertFalse(ScrollBoundary(surfaces: heading, resting: 56, scrolled: 10, runsUnder: true).covered,
                       "rows scrolled into the gap, not under the heading yet")
        XCTAssertTrue(ScrollBoundary(surfaces: heading, resting: 56, scrolled: 17, runsUnder: true).covered)
        XCTAssertTrue(ScrollBoundary(surfaces: heading, resting: 24, scrolled: 0, runsUnder: true).covered,
                      "overlapped at rest")
    }

    /// SURFACES TOUCHING ONE ANOTHER SHARE ONE GROUND, A GAP BETWEEN THEM IS NONE, AND ONE LINE STANDS ALONG THE
    /// INNERMOST: a bar and an inset under it are one group; an inset 8 below them is another, covered alone first.
    func testTouchingSurfacesShareOneGroundAndTheLineStandsAlongTheInnermost() {
        let surfaces = [Surface(outer: 0, inner: 60), Surface(outer: 60, inner: 90), Surface(outer: 98, inner: 118)]
        let boundary = ScrollBoundary(surfaces: surfaces, resting: 118, scrolled: 10, runsUnder: true)
        XCTAssertEqual(boundary.groups.map(\.outer), [0, 98], "the bar and the inset under it one group")
        XCTAssertEqual(boundary.groups.map(\.inner), [90, 118])
        XCTAssertEqual(boundary.groups.map(\.covered), [false, true], "the inner covered, the rows short of the gap")
        XCTAssertEqual(boundary.line, 118, "one line, along the innermost")
        XCTAssertEqual(ScrollBoundary(surfaces: surfaces, resting: 118, scrolled: 40, runsUnder: true).groups.map(\.covered),
                       [true, true], "past the gap, under both")
    }

    /// A BAR STANDING BESIDE THE ROWS SHOWS ITS EDGE WHILE THEY GO ON PAST THEIR REST, the ones further out never;
    /// content that scrolls not at all stands under every surface it runs under.
    func testABarBesideTheRowsShowsItsEdgeWhileTheyGoOnPastIt() {
        let bars = [Surface(outer: 0, inner: 56), Surface(outer: 56, inner: 104)]
        let beside = ScrollBoundary(surfaces: [bars[0]], resting: 0, scrolled: 3, runsUnder: false)
        XCTAssertTrue(beside.covered, "rows gone on past the bar beside them")
        XCTAssertFalse(ScrollBoundary(surfaces: [bars[0]], resting: 0, scrolled: 0, runsUnder: false).covered)
        let stacked = [Surface(outer: 0, inner: 56), Surface(outer: 64, inner: 104)]
        XCTAssertEqual(ScrollBoundary(surfaces: stacked, resting: 0, scrolled: 3, runsUnder: false).groups.map(\.covered),
                       [false, true], "the innermost alone")
        XCTAssertTrue(ScrollBoundary(surfaces: bars, resting: 104, scrolled: nil, runsUnder: true).covered,
                      "a still view under them always")
    }

    /// HOW FAR ROWS HAVE GONE PAST THEIR REST IS READ FROM THE EDGE: from the top and the left how far they went
    /// on, from the bottom and the right how far they stand short of their end.
    func testHowFarRowsWentPastTheirRestIsReadFromTheEdge() {
        let (offset, reach) = (Point(x: 30, y: 200), Point(x: 100, y: 1000))
        XCTAssertEqual(ScrollBoundary.scrolled(at: .top, offset: offset, reach: reach), 200)
        XCTAssertEqual(ScrollBoundary.scrolled(at: .bottom, offset: offset, reach: reach), 800)
        XCTAssertEqual(ScrollBoundary.scrolled(at: .left, offset: offset, reach: reach), 30)
        XCTAssertEqual(ScrollBoundary.scrolled(at: .right, offset: offset, reach: reach), 70)
    }

    /// THE NEAREST VIEW NAMING AN EDGE SAYS HOW IT SHOWS, THE LAST IT WROTE: one further out is not heard, nor one
    /// naming other edges; a word of `.automatic` stops the ones further out; with no word at all, `.automatic`.
    func testTheNearestViewNamingAnEdgeSaysHowItShows() {
        let word = { (edges: SafeAreaEdges, treatment: ScrollEdgeTreatment) in
            ScrollEdgeDeclaration(edges: edges, treatment: treatment, direction: .leftToRight)
        }
        let panel = [word(.vertical, .hard), word(.bottom, .none)]
        let page = [word(.all, .none)]
        XCTAssertEqual(ScrollEdgeDeclaration.treatment(at: .top, owners: [panel, page]), .hard)
        XCTAssertEqual(ScrollEdgeDeclaration.treatment(at: .bottom, owners: [panel, page]), .none, "the last it wrote")
        XCTAssertEqual(ScrollEdgeDeclaration.treatment(at: .left, owners: [panel, page]), .none, "the page's")
        XCTAssertEqual(ScrollEdgeDeclaration.treatment(at: .top, owners: [[word(.top, .automatic)], page]), .automatic,
                       "its own `.automatic` heard over the page's")
        XCTAssertEqual(ScrollEdgeDeclaration.treatment(at: .top, owners: [[], []]), .automatic, "no word")
    }

    /// A WORD'S START AND END ARE ITS OWN VIEW'S: right to left, its start is the right edge.
    func testAWordsStartAndEndAreItsOwnViews() {
        let rail = ScrollEdgeDeclaration(edges: .start, treatment: .hard, direction: .rightToLeft)
        XCTAssertEqual(ScrollEdgeDeclaration.treatment(at: .right, owners: [[rail]]), .hard)
        XCTAssertEqual(ScrollEdgeDeclaration.treatment(at: .left, owners: [[rail]]), .automatic)
    }
}
