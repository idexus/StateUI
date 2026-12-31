// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Where a view's insets stand along its edges and what they leave its content.
@MainActor
final class SafeAreaInsetArithmeticTests: XCTestCase {
    /// A phone's page: 800 tall, its bars over the top 60 and the home indicator over the bottom 30.
    private let whole = Rect(x: 0, y: 0, width: 400, height: 800)
    private let safe = Rect(x: 0, y: 60, width: 400, height: 710)

    private typealias Band = SafeAreaInsetArithmetic.Band

    /// The bands allocated in the page, each as deep as `depths` says, whatever it is measured across.
    private func allocate(_ bands: [Band], _ depths: [Double], safe: Rect? = nil, ground: Rect? = nil) -> InsetAllocation {
        SafeAreaInsetArithmetic.allocate(bands, whole: whole, safe: safe ?? self.safe, ground: ground ?? whole) { index, _ in
            depths[index]
        }
    }

    /// AN INSET TAKES ITS DEPTH NO DEEPER THAN THE ROOM, THEN ITS SPACING: a spacing below nothing overlaps the
    /// inset alone, never past it; one with nothing in it takes nothing, its spacing with it; no number counts as
    /// nothing.
    func testAnInsetTakesItsDepthNoDeeperThanTheRoomThenItsSpacing() {
        let reserved = SafeAreaInsetArithmetic.reserved
        XCTAssertEqual(reserved(40, 16, 700), 56, "its depth and its spacing")
        XCTAssertEqual(reserved(40, -16, 700), 24, "overlapped by what it leaves")
        XCTAssertEqual(reserved(40, -60, 700), 0, "overlapped whole, never past it")
        XCTAssertEqual(reserved(100, -20, 60), 40, "a depth past the room cut to it before its spacing")
        XCTAssertEqual(reserved(100, -60, 60), 0)
        XCTAssertEqual(reserved(0, 16, 60), 0, "nothing in it: no spacing either")
        XCTAssertEqual(reserved(40, 30, 60), 60, "no more than the room")
        XCTAssertEqual(reserved(40, .nan, 60), 40, "a spacing that is no number counts as nothing")
        XCTAssertEqual(reserved(.infinity, 0, 60), 0, "nor a depth")
        XCTAssertEqual(reserved(40, 8, .infinity), 48, "an unbounded room bounds nothing")
    }

    /// AN INSET STANDS AT THE EDGE OF THE SAFE AREA, ITS GROUND OUT TO THE ROOM'S: under the bars and clear of the
    /// sides, its ground reaching the room's edge behind them; the content stands clear of it - or, ignoring the
    /// safe area there, runs under it and the bars, keeping both clear.
    func testAnInsetStandsAtTheEdgeOfTheSafeAreaItsGroundOutToTheRooms() {
        let allocation = allocate([Band(side: .bottom, spacing: 0)], [50])
        let place = allocation.places[0]
        XCTAssertEqual(place.layer, Rect(x: 0, y: 720, width: 400, height: 50), "above the home indicator")
        XCTAssertEqual(place.ground, Rect(x: 0, y: 720, width: 400, height: 80), "its ground down to the room's foot")
        XCTAssertEqual(allocation.safe, Rect(x: 0, y: 60, width: 400, height: 660), "the content clear of it")

        let under = allocation.room(ignoring: .bottom, direction: .leftToRight)
        XCTAssertEqual(under, Rect(x: 0, y: 60, width: 400, height: 740), "run under it to the room's foot")
        XCTAssertEqual(SafeAreaArithmetic.clearance(room: under, safe: allocation.safe).bottom, 80,
                       "its last row stopping clear of the inset and the home indicator")
    }

    /// NESTED INSETS OVER CONTENT RUNNING UNDER THEM KEEP ALL THEY TAKE CLEAR: two at the top under the bars, the
    /// outer first, and a scroller under all of them keeping their depths and the bars' clear - its first row
    /// resting below the inner one.
    func testNestedInsetsOverContentRunningUnderThemKeepAllTheyTakeClear() {
        let allocation = allocate([Band(side: .top, spacing: 0), Band(side: .top, spacing: 0)], [30, 20])
        XCTAssertEqual(allocation.places[0].layer, Rect(x: 0, y: 60, width: 400, height: 30), "the outer under the bars")
        XCTAssertEqual(allocation.places[1].layer, Rect(x: 0, y: 90, width: 400, height: 20), "the inner under it")

        let room = allocation.room(ignoring: .top, direction: .leftToRight)
        XCTAssertEqual(room.y, 0, "the scroller under all of them")
        XCTAssertEqual(SafeAreaArithmetic.clearance(room: room, safe: allocation.safe).top, 110,
                       "its first row resting below the inner inset")
    }

    /// THE ORDER DECIDES THE CORNERS: the outer of a top inset and a start rail runs the whole of its edge, the inner
    /// stands within what the outer left.
    func testTheOrderDecidesTheCorners() {
        let topFirst = allocate([Band(side: .top, spacing: 0), Band(side: .left, spacing: 0)], [40, 100])
        XCTAssertEqual(topFirst.places[0].layer, Rect(x: 0, y: 60, width: 400, height: 40), "the top across the room")
        XCTAssertEqual(topFirst.places[1].layer, Rect(x: 0, y: 100, width: 100, height: 670), "the rail below it")

        let railFirst = allocate([Band(side: .left, spacing: 0), Band(side: .top, spacing: 0)], [100, 40])
        XCTAssertEqual(railFirst.places[0].layer, Rect(x: 0, y: 60, width: 100, height: 710), "the rail down the room")
        XCTAssertEqual(railFirst.places[1].layer, Rect(x: 100, y: 60, width: 300, height: 40), "the top beside it")
        XCTAssertEqual(topFirst.safe, railFirst.safe, "the content left the same room either way")
    }

    /// AN INSET INSIDE ANOTHER GROUNDS NOTHING OF THE OUTER OR OF THE GAP BETWEEN THEM: its ground stops where the
    /// outer's spacing ends, and beside a rail it stops at the rail.
    func testAnInsetInsideAnotherGroundsNothingOfTheOuterOrTheGap() {
        let stacked = allocate([Band(side: .top, spacing: 8), Band(side: .top, spacing: 0)], [30, 20])
        XCTAssertEqual(stacked.places[0].ground, Rect(x: 0, y: 0, width: 400, height: 90), "the outer's out to the top")
        XCTAssertEqual(stacked.places[1].ground, Rect(x: 0, y: 98, width: 400, height: 20), "the inner's below the gap")

        let beside = allocate([Band(side: .left, spacing: 0), Band(side: .top, spacing: 0)], [100, 40])
        XCTAssertEqual(beside.places[1].ground, Rect(x: 100, y: 0, width: 300, height: 100), "beside the rail")
    }

    /// A SPACING BELOW NOTHING LETS THE CONTENT OVER THE INSET, NEVER UNDER THE BARS: the content's safe edge goes
    /// no further out than the inset's own.
    func testASpacingBelowNothingNeverLetsTheContentUnderTheBars() {
        let overlapped = allocate([Band(side: .top, spacing: -16)], [40])
        XCTAssertEqual(overlapped.safe.y, 84, "over the inset's last 16")
        let past = allocate([Band(side: .top, spacing: -100)], [40])
        XCTAssertEqual(past.safe.y, 60, "never under the bars")
    }

    /// AN INSET DEEPER THAN ITS ROOM TAKES THE ROOM, AND THOSE INSIDE IT NOTHING: each still stands somewhere - its
    /// layer nothing deep - so a host places every view.
    func testAnInsetDeeperThanItsRoomTakesTheRoom() {
        let allocation = allocate([Band(side: .top, spacing: 0), Band(side: .bottom, spacing: 0)], [900, 50])
        XCTAssertEqual(allocation.places[0].layer, Rect(x: 0, y: 60, width: 400, height: 710), "the whole safe area")
        XCTAssertEqual(allocation.places[1].layer.height, 0, "nothing left for the inner")
        XCTAssertEqual(allocation.places[1].reserved, 0)
        XCTAssertEqual(allocation.safe.height, 0, "nor for the content")
    }

    /// AN INSET HIDDEN OR WITH NOTHING IN IT TAKES NOTHING AND GIVES NO SPACING, and leaves the ground of those inside
    /// it out to the room's edge.
    func testAnInsetHiddenOrEmptyTakesNothing() {
        let hidden = allocate([Band(side: .top, spacing: 16, shows: false), Band(side: .top, spacing: 0)], [40, 20])
        XCTAssertEqual(hidden.places[0].reserved, 0)
        XCTAssertEqual(hidden.places[0].layer.height, 0)
        XCTAssertEqual(hidden.places[1].layer, Rect(x: 0, y: 60, width: 400, height: 20), "the next at the safe edge")
        XCTAssertEqual(hidden.places[1].ground.y, 0, "its ground out to the room's top")

        let empty = allocate([Band(side: .top, spacing: 16)], [0])
        XCTAssertEqual(empty.safe, safe, "nothing in it: nothing taken")
    }

    /// AN INSET AT THE FOOT STANDS ON THE KEYBOARD: the room's foot is the keyboard's top while it is the higher, so
    /// the inset stands on it, in its order.
    func testAnInsetAtTheFootStandsOnTheKeyboard() {
        let keyboard = 300.0
        let bottom = SafeAreaArithmetic.bottom(system: 30, keyboard: keyboard)
        let typing = Rect(x: 0, y: 60, width: 400, height: 800 - 60 - bottom)
        let allocation = allocate([Band(side: .bottom, spacing: 0), Band(side: .bottom, spacing: 0)], [44, 50], safe: typing)
        XCTAssertEqual(allocation.places[0].layer, Rect(x: 0, y: 456, width: 400, height: 44), "the outer on the keyboard")
        XCTAssertEqual(allocation.places[1].layer, Rect(x: 0, y: 406, width: 400, height: 50), "the inner over it")
    }

    /// AN INSET IS MEASURED ACROSS WHAT STAYS SAFE AND GROUNDED ACROSS THE ROOM: in landscape beside a notch, a top
    /// inset's words stand clear of the notch while its ground runs under it.
    func testAnInsetIsMeasuredAcrossWhatStaysSafe() {
        let landscape = Rect(x: 0, y: 0, width: 800, height: 400)
        let clear = Rect(x: 44, y: 24, width: 712, height: 355)
        var across: Double?
        let allocation = SafeAreaInsetArithmetic.allocate(
            [Band(side: .top, spacing: 0)], whole: landscape, safe: clear, ground: landscape
        ) { _, width in
            across = width
            return 30
        }
        XCTAssertEqual(across, 712, "measured across what stays safe")
        XCTAssertEqual(allocation.places[0].layer, Rect(x: 44, y: 24, width: 712, height: 30))
        XCTAssertEqual(allocation.places[0].ground, Rect(x: 0, y: 0, width: 800, height: 54), "grounded under the notch")
    }

    /// A VIEW'S START AND END ARE ITS DIRECTION'S: right to left, the start is the right side.
    func testAViewsStartAndEndAreItsDirections() {
        XCTAssertEqual(RoomSide(.start, direction: .leftToRight), .left)
        XCTAssertEqual(RoomSide(.start, direction: .rightToLeft), .right)
        XCTAssertEqual(RoomSide(.end, direction: .rightToLeft), .left)
        XCTAssertEqual(RoomSide(.top, direction: .rightToLeft), .top)
        XCTAssertNil(RoomSide(.vertical, direction: .leftToRight), "one edge, not two")
    }

    /// A VIEW ASKS ROOM FOR ITS INSETS AND ITS CONTENT, EACH MEASURED IN WHAT THE OUTER LEFT: a start rail narrows
    /// the room a heading wraps in, so the heading grows taller; content running under an inset takes none of its room.
    func testAViewAsksRoomForItsInsetsAndItsContent() {
        let bands = [Band(side: .left, spacing: 0), Band(side: .top, spacing: 8)]
        var headingWidth: Double?
        let size = SafeAreaInsetArithmetic.size(
            bands, proposal: (width: 300, height: nil), runsUnder: (false, false, false, false),
            band: { index, width, height in
                if index == 0 { return Size(width: 100, height: height ?? 200) }
                headingWidth = width
                return Size(width: width ?? 0, height: (width ?? 0) < 250 ? 40 : 20)
            },
            content: { width, _ in Size(width: width ?? 0, height: 100) })
        XCTAssertEqual(headingWidth, 200, "the heading measured beside the rail")
        XCTAssertEqual(size, Size(width: 300, height: 200), "the rail's height, the heading two lines over the content")

        let under = SafeAreaInsetArithmetic.size(
            [Band(side: .top, spacing: 0)], proposal: (width: 300, height: 500), runsUnder: (true, false, false, false),
            band: { _, width, _ in Size(width: width ?? 0, height: 40) },
            content: { width, height in Size(width: width ?? 0, height: height ?? 0) })
        XCTAssertEqual(under, Size(width: 300, height: 500), "the content under the inset takes the whole room")
    }
}
