// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A bar's surfaces as a host reports them: which stand over a viewport, cut to its span, and what its content keeps
/// clear of them.
@MainActor
final class BarSurfaceTests: XCTestCase {
    /// Two panes side by side, 300 and 500 wide, 800 tall.
    private let left = Rect(x: 0, y: 0, width: 300, height: 800)
    private let right = Rect(x: 300, y: 0, width: 500, height: 800)

    private func surface(
        _ side: RoomSide, _ frame: Rect, overlaps: Bool = true, inSafeArea: Bool = false
    ) -> BarSurface {
        BarSurface(owners: [.named("page")], side: side, frame: frame, overlapsContent: overlaps,
                   inNativeSafeArea: inSafeArea, joinsScrollEdge: true)
    }

    /// A BAR SPANNING TWO PANES STANDS OVER EACH BY ITS OWN PART: each pane's surface cut to its span, so one pane
    /// scrolled shows nothing over the other.
    func testABarSpanningTwoPanesStandsOverEachByItsOwnPart() {
        let bar = surface(.top, Rect(x: 0, y: 0, width: 800, height: 60))
        XCTAssertEqual(BarSurface.over(left, on: .top, among: [bar]).map(\.frame), [Rect(x: 0, y: 0, width: 300, height: 60)])
        XCTAssertEqual(BarSurface.over(right, on: .top, among: [bar]).map(\.frame), [Rect(x: 300, y: 0, width: 500, height: 60)])
    }

    /// A SURFACE OVER ANOTHER PANE STANDS OVER NONE OF THIS ONE, nor a surface on another side.
    func testASurfaceOverAnotherPaneStandsOverNoneOfThisOne() {
        let leftBar = surface(.top, Rect(x: 0, y: 0, width: 300, height: 60))
        let foot = surface(.bottom, Rect(x: 300, y: 770, width: 500, height: 30))
        XCTAssertTrue(BarSurface.over(right, on: .top, among: [leftBar, foot]).isEmpty)
        XCTAssertEqual(BarSurface.over(right, on: .bottom, among: [leftBar, foot]).count, 1)
    }

    /// CONTENT KEEPS CLEAR WHAT OVERLAPS IT, AS DEEP AS IT REACHES IN, COUNTED ONCE: a surface beside the content asks
    /// nothing, nor one the toolkit's safe area holds already.
    func testContentKeepsClearWhatOverlapsItCountedOnce() {
        let surfaces = [
            surface(.top, Rect(x: 0, y: 0, width: 800, height: 60)),
            surface(.top, Rect(x: 0, y: 60, width: 800, height: 20)),
            surface(.bottom, Rect(x: 0, y: 770, width: 800, height: 30), inSafeArea: true),
            surface(.left, Rect(x: 0, y: 0, width: 40, height: 800), overlaps: false),
        ]
        XCTAssertEqual(BarSurface.clearance(of: right, among: surfaces),
                       Clearance(top: 80, left: 0, bottom: 0, right: 0), "the deeper reach, the safe area's foot once")
        XCTAssertEqual(BarSurface.clearance(of: left, among: surfaces).left, 0, "a rail beside the content asks nothing")
    }

    /// A SURFACE IN ANOTHER ROW, OR BEYOND ANY SIDE, OVERLAPS NOTHING OF THE VIEWPORT AND ASKS NOTHING; one only
    /// touching it asks nothing either.
    func testASurfaceInAnotherRowClearsNothing() {
        let upper = Rect(x: 0, y: 0, width: 400, height: 300)
        let beyond = [
            surface(.top, Rect(x: 0, y: 400, width: 400, height: 40)),
            surface(.bottom, Rect(x: 0, y: -100, width: 400, height: 40)),
            surface(.left, Rect(x: 500, y: 0, width: 40, height: 300)),
            surface(.right, Rect(x: -100, y: 0, width: 40, height: 300)),
            surface(.top, Rect(x: 0, y: 300, width: 400, height: 20)),
        ]
        XCTAssertEqual(BarSurface.clearance(of: upper, among: beyond), .none)
    }
}
