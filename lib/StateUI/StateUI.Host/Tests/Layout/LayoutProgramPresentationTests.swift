// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// What an element shows of a layout program's answers: each child at its place, a change setting a child out from
/// where it was shown, a moving place carrying a child that follows it, and the bodies stepped to rest.
/// Design: docs/design/host/layout.md#bodies
final class LayoutProgramPresentationTests: XCTestCase {
    private let spring = LayoutBody.onChange(response: .milliseconds(160))
    private let follower = LayoutBody.followsLayout(response: .milliseconds(160))

    /// A child `x` across, ten points square, at `opacity`.
    private func place(_ x: Double, opacity: Double = 1) -> HostPlacement {
        HostPlacement(
            bounds: Rect(x: x, y: 0, width: 10, height: 10), translationX: 0, translationY: 0, rotation: 0, scaleX: 1,
            scaleY: 1, opacity: opacity, zIndex: 0, shade: HostPlacement.unshaded)
    }

    /// An answer of the children `views` names.
    private func answer(_ children: [HostLayoutChild]) -> HostLayoutAnswer {
        HostLayoutAnswer(children: children)
    }

    /// The change numbered `number`, which measures the way of each child it moves to `places`, by key.
    private func change(_ number: UInt64, _ places: [Int: HostPlacement] = [:]) -> LayoutProgramChange {
        LayoutProgramChange(number: number, places: places)
    }

    /// THE FIRST ANSWER SHOWS THE LAYOUT AS IT STANDS: nothing was shown for a change to set out from, whatever
    /// change is taken with it.
    func testTheFirstAnswerSetsNothingOut() {
        var shown = LayoutProgramPresentation()

        let placed = shown.take(
            answer([HostLayoutChild(key: 1, target: place(0), body: spring)]), change: change(7, [1: place(50)]),
            at: 0, reducesMotion: false)

        XCTAssertEqual(placed, [place(0)])
        XCTAssertFalse(shown.moves)
    }

    /// A CHANGE SETS A CHILD OUT FROM WHERE IT WAS SHOWN: at the change it stands where it stood, then comes onto
    /// its place on its body's spring, and is a body no more once there.
    func testAChangeSetsAChildOutFromWhereItWasShown() {
        var shown = LayoutProgramPresentation()
        _ = shown.take(answer([HostLayoutChild(key: 1, target: place(100), body: spring)]), at: 0, reducesMotion: false)

        let changed = answer([HostLayoutChild(key: 1, target: place(0), body: spring)])
        let placed = shown.take(changed, change: change(1, [1: place(0)]), at: 16, reducesMotion: false)
        XCTAssertEqual(placed[0].bounds.x, 100, accuracy: 0.001)
        XCTAssertTrue(shown.moves)

        let going = shown.step(to: 96)[0].bounds.x
        XCTAssertLessThan(going, 100, "on its way")
        XCTAssertGreaterThan(going, 0)

        var last = going
        for frame in 7...200 {
            guard shown.moves else { break }
            last = shown.step(to: Double(frame) * 16)[0].bounds.x
        }
        XCTAssertEqual(last, 0, accuracy: 0.001, "at its place")
        XCTAssertFalse(shown.moves, "and a body no more")
    }

    /// A PLACE JUMPING AS ITS ROOM MOVES BY ITSELF TRAVELS: two fields side by side while the room holds them, one
    /// under the other where it does not, the room narrowed a point a frame across that line. While they stand side by
    /// side each follows the room at once; the frame the row becomes a column the second field - put further than the
    /// room moved - sets out from where it was shown and is still on its way frames later, the room moving on.
    func testAPlaceJumpingAsItsRoomMovesTravels() {
        var shown = LayoutProgramPresentation()
        func fields(_ width: Double) -> HostLayoutAnswer {
            func at(_ x: Double, _ y: Double, _ wide: Double) -> HostPlacement {
                HostPlacement(
                    bounds: Rect(x: x, y: y, width: wide, height: 30), translationX: 0, translationY: 0, rotation: 0,
                    scaleX: 1, scaleY: 1, opacity: 1, zIndex: 0, shade: HostPlacement.unshaded)
            }
            let row = width >= 280
            let half = (width - 12) / 2
            return answer([
                HostLayoutChild(key: 1, target: row ? at(0, 0, half) : at(0, 0, width), body: nil),
                HostLayoutChild(key: 2, target: row ? at(half + 12, 0, half) : at(0, 40, width), body: nil),
            ])
        }
        var now = 0.0
        var width = 300.0
        _ = shown.take(fields(width), layoutBodies: spring, room: Size(width: width, height: 100), at: now,
                       reducesMotion: false)
        var jumped: Double?
        var onTheWay: [Double] = []
        while width > 250 {
            width -= 1
            now += 16
            let placed = shown.take(fields(width), layoutBodies: spring, room: Size(width: width, height: 100), at: now,
                                    reducesMotion: false)
            if width >= 280 {
                XCTAssertEqual(placed.map(\.bounds), fields(width).children.map(\.target.bounds),
                               "side by side, each follows the room at once: \(width)")
            } else if jumped == nil {
                jumped = now
            }
            if let jumped, now - jumped <= 80 { onTheWay.append(placed[1].bounds.y) }
        }
        XCTAssertTrue(onTheWay.dropFirst().allSatisfy { $0 > 0.5 && $0 < 39.5 }, "the second field on its way: \(onTheWay)")
        for frame in 1...200 {
            guard shown.moves else { break }
            _ = shown.step(to: now + Double(frame) * 16)
        }
        XCTAssertFalse(shown.moves, "and at its place")
    }

    /// A ROOM CHANGED BY ONE BIG STEP SETS EVERY CHANGED PLACE OUT: a window maximized in a frame - its places,
    /// even those following the room, travel there; a step of a point moves them at once.
    func testARoomChangedByOneBigStepSetsEveryChangedPlaceOut() {
        var shown = LayoutProgramPresentation()
        func centered(_ width: Double) -> HostLayoutAnswer {
            answer([HostLayoutChild(key: 1, target: HostPlacement(
                bounds: Rect(x: width / 2 - 50, y: 0, width: 100, height: 30), translationX: 0, translationY: 0,
                rotation: 0, scaleX: 1, scaleY: 1, opacity: 1, zIndex: 0, shade: HostPlacement.unshaded), body: nil)])
        }
        _ = shown.take(centered(300), layoutBodies: spring, room: Size(width: 300, height: 100), at: 0, reducesMotion: false)
        let stepped = shown.take(centered(301), layoutBodies: spring, room: Size(width: 301, height: 100), at: 16,
                                 reducesMotion: false)
        XCTAssertEqual(stepped[0].bounds.x, 100.5, accuracy: 0.001, "a point's step: at once")

        let leapt = shown.take(centered(701), layoutBodies: spring, room: Size(width: 701, height: 100), at: 32,
                               reducesMotion: false)
        XCTAssertEqual(leapt[0].bounds.x, 100.5, accuracy: 0.001, "a big step: where it was shown")
        let going = shown.step(to: 112)[0].bounds.x
        XCTAssertGreaterThan(going, 100.5, "on its way")
        XCTAssertLessThan(going, 300.5)
    }

    /// A CHANGE READ AGAIN SETS OUT ONCE: the same answer taken a second time moves nothing anew.
    func testAChangeReadTwiceSetsOutOnce() {
        var shown = LayoutProgramPresentation()
        _ = shown.take(answer([HostLayoutChild(key: 1, target: place(100), body: spring)]), at: 0, reducesMotion: false)
        let changed = answer([HostLayoutChild(key: 1, target: place(0), body: spring)])
        _ = shown.take(changed, change: change(1, [1: place(0)]), at: 16, reducesMotion: false)
        let going = shown.step(to: 96)[0].bounds.x

        let again = shown.take(changed, change: change(1, [1: place(0)]), at: 96, reducesMotion: false)[0].bounds.x

        XCTAssertEqual(again, going, accuracy: 0.001, "where it had got to, not where it set out")
    }

    /// A CHILD NEVER SHOWN JOINS FROM NOTHING: at its place, its opacity from nought.
    func testAChildJoiningFadesIn() {
        var shown = LayoutProgramPresentation()
        _ = shown.take(answer([HostLayoutChild(key: 1, target: place(0), body: spring)]), at: 0, reducesMotion: false)

        let joined = answer([
            HostLayoutChild(key: 1, target: place(0), body: spring),
            HostLayoutChild(key: 2, target: place(100, opacity: 0.8), body: spring),
        ])
        let placed = shown.take(
            joined, change: change(1, [2: place(100, opacity: 0.8)]), at: 16, reducesMotion: false)

        XCTAssertEqual(placed[1].bounds.x, 100, "where its layout puts it")
        XCTAssertEqual(placed[1].opacity, 0, accuracy: 0.001, "from nothing")
        XCTAssertEqual(placed[0], place(0), "the child the change moves nowhere stands")
    }

    /// A CHILD THAT SAYS NO BODY OF ITS OWN IS ITS LAYOUT'S: a spring answering a change where the layout says
    /// nothing, what the layout says where it does - and a child's own word wins over it either way.
    func testAChildIsItsOwnBodyElseItsLayouts() {
        func firstFrame(_ own: LayoutBody?, layout: LayoutBody?) -> Double {
            var shown = LayoutProgramPresentation()
            let bodies = layout ?? .onChange()
            _ = shown.take(
                answer([HostLayoutChild(key: 1, target: place(100), body: own)]), layoutBodies: bodies, at: 0,
                reducesMotion: false)
            let changed = answer([HostLayoutChild(key: 1, target: place(0), body: own)])
            return shown.take(
                changed, change: change(1, [1: place(0)]), layoutBodies: bodies, at: 16, reducesMotion: false)[0].bounds.x
        }

        XCTAssertEqual(firstFrame(nil, layout: nil), 100, "nothing said: a body answering the change")
        XCTAssertEqual(firstFrame(nil, layout: LayoutBody.none), 0, "the layout's none: at its place at once")
        XCTAssertEqual(firstFrame(spring, layout: LayoutBody.none), 100, "its own body in a layout of none")
        XCTAssertEqual(firstFrame(LayoutBody.none, layout: spring), 0, "its own none among bodies")
    }

    /// A CHILD OF NO BODY, AND EVERY CHILD UNDER LESS MOTION, STANDS AT ITS PLACE AT ONCE - one on its way too.
    func testNoBodyAndLessMotionLand() {
        var shown = LayoutProgramPresentation()
        let none = LayoutBody.none
        _ = shown.take(answer([HostLayoutChild(key: 1, target: place(100), body: none)]), at: 0, reducesMotion: false)
        let bare = answer([HostLayoutChild(key: 1, target: place(0), body: none)])
        XCTAssertEqual(
            shown.take(bare, change: change(1, [1: place(0)]), at: 16, reducesMotion: false), [place(0)], "no body")

        var reduced = LayoutProgramPresentation()
        _ = reduced.take(answer([HostLayoutChild(key: 1, target: place(100), body: spring)]), at: 0, reducesMotion: false)
        let changed = answer([HostLayoutChild(key: 1, target: place(0), body: spring)])
        let moved = change(1, [1: place(0)])
        _ = reduced.take(changed, change: moved, at: 16, reducesMotion: false)
        XCTAssertTrue(reduced.moves)
        XCTAssertEqual(
            reduced.take(changed, change: moved, at: 32, reducesMotion: true), [place(0)],
            "less motion asked for on its way")
        XCTAssertFalse(reduced.moves)
    }

    /// A CHILD FOLLOWING ITS PLACE IS CARRIED BY ITS PLACE'S MOVE; one answering a change alone goes with its place.
    func testOnlyAFollowingChildLagsBehindAMovingPlace() {
        var shown = LayoutProgramPresentation()
        _ = shown.take(
            answer([
                HostLayoutChild(key: 1, target: place(0), body: follower), HostLayoutChild(key: 2, target: place(0), body: spring),
            ]), at: 0, reducesMotion: false)

        let moved = shown.take(
            answer([
                HostLayoutChild(key: 1, target: place(100), body: follower),
                HostLayoutChild(key: 2, target: place(100), body: spring),
            ]), at: 16, reducesMotion: false)

        XCTAssertLessThan(moved[0].bounds.x, 50, "behind its place as it leaps")
        XCTAssertEqual(moved[1].bounds.x, 100, accuracy: 0.001, "with its place")
        XCTAssertTrue(shown.moves)
    }

    /// A FOLLOWING CHILD DAMPED BELOW ONE PASSES ITS PLACE AND SETTLES ONTO IT.
    func testALighterDampedFollowerPassesItsPlaceAndSettles() {
        let swaying = LayoutBody.followsLayout(response: .milliseconds(400), damping: 0.5)
        var shown = LayoutProgramPresentation()
        _ = shown.take(answer([HostLayoutChild(key: 1, target: place(0), body: swaying)]), at: 0, reducesMotion: false)
        _ = shown.take(answer([HostLayoutChild(key: 1, target: place(100), body: swaying)]), at: 16, reducesMotion: false)

        var (farthest, last) = (0.0, 0.0)
        for frame in 2...400 {
            guard shown.moves else { break }
            last = shown.step(to: Double(frame) * 16)[0].bounds.x
            farthest = max(farthest, last)
        }

        XCTAssertGreaterThan(farthest, 101, "past it")
        XCTAssertEqual(last, 100, accuracy: 0.01, "onto it")
        XCTAssertFalse(shown.moves)
    }

    /// A CHILD THE HAND LET GO SETS OUT AT THE HAND'S SPEED, from where the hand held it; held, it stood exactly
    /// there, whatever its body.
    func testAChildLetGoSetsOutAtTheHandsVelocity() {
        var shown = LayoutProgramPresentation()
        _ = shown.take(answer([HostLayoutChild(key: 1, target: place(0), body: spring)]), at: 0, reducesMotion: false)
        var hand = HandOffsetSprings()
        hand.held = Point(x: 60, y: 0)
        XCTAssertEqual(shown.step(to: 16, locals: [hand]).map(\.bounds.x), [60], "where the hand holds it")
        XCTAssertFalse(shown.moves)

        hand.held = nil
        hand.letGo = Point(x: 2_000, y: 0)
        XCTAssertEqual(shown.step(to: 32, locals: [hand])[0].bounds.x, 60, accuracy: 0.001)
        XCTAssertGreaterThan(
            shown.step(to: 48, locals: [hand])[0].bounds.x, 60, "carried on by the hand's speed before it turns back")
    }

    /// A HELD CHILD IS RANKED OVER EVERY OTHER HOWEVER HIGH THEY STAND - the highest rank an integer holds, several
    /// alike - and the others keep their order beneath it.
    func testAHeldChildIsRankedOverChildrenAtTheHighestRank() {
        func ranked(_ x: Double, _ rank: Int) -> HostPlacement { place(x).ranked(rank) }
        var shown = LayoutProgramPresentation()
        let layout = answer([
            HostLayoutChild(key: 1, target: ranked(0, .max)), HostLayoutChild(key: 2, target: ranked(50, .max)),
            HostLayoutChild(key: 3, target: ranked(200, .max - 1)),
        ])
        _ = shown.take(layout, at: 0, reducesMotion: false)
        var hand = HandOffsetSprings()
        hand.held = Point(x: 10, y: 0)

        let held = shown.step(to: 16, locals: [hand, HandOffsetSprings(), HandOffsetSprings()])

        XCTAssertEqual(held.map(\.zIndex), [2, 1, 0], "the first held over the second, the second over the third as they stood")
    }

    /// A HELD CHILD WEARS ITS PLACE'S LOOK WHERE THE HAND HOLDS IT: the layout may lift it meanwhile - larger - and
    /// it stays under the hand.
    func testAHeldChildWearsItsPlacesLookWhereTheHandHoldsIt() {
        func lifted(_ scale: Double) -> HostPlacement {
            HostPlacement(
                bounds: Rect(x: 50, y: 0, width: 100, height: 100), translationX: 0, translationY: 0, rotation: 0,
                scaleX: scale, scaleY: scale, opacity: 1, zIndex: 0, shade: HostPlacement.unshaded)
        }
        var shown = LayoutProgramPresentation()
        _ = shown.take(answer([HostLayoutChild(key: 1, target: lifted(1))]), at: 0, reducesMotion: false)
        var hand = HandOffsetSprings()
        hand.held = Point(x: 30, y: 40)
        _ = shown.step(to: 16, locals: [hand])

        let held = shown.take(answer([HostLayoutChild(key: 1, target: lifted(1.2))]), locals: [hand], at: 32, reducesMotion: false)

        XCTAssertEqual(held[0].scaleX, 1.2, "lifted as its place says")
        XCTAssertEqual(held[0].bounds, Rect(x: 80, y: 40, width: 100, height: 100), "under the hand")
    }

    /// A CHILD GONE FROM THE ANSWER IS FORGOTTEN: come again, it joins from nothing.
    func testAChildGoneIsForgotten() {
        var shown = LayoutProgramPresentation()
        _ = shown.take(answer([HostLayoutChild(key: 1, target: place(0), body: spring)]), at: 0, reducesMotion: false)
        _ = shown.take(answer([]), change: change(1), at: 16, reducesMotion: false)

        let back = shown.take(
            answer([HostLayoutChild(key: 1, target: place(0), body: spring)]), change: change(2, [1: place(0)]),
            at: 32, reducesMotion: false)

        XCTAssertEqual(back[0].opacity, 0, accuracy: 0.001)
    }

    /// A CHILD LEAVING TAKES THE OFFSET OF ITS PRESS: a layout keeps nothing of a view gone from it.
    func testAChildLeavingTakesItsPressOffset() throws {
        var shown = LayoutProgramPresentation()
        var hand = HandOffsetSprings()
        hand.pressed = PresentationOffset(scaleX: 0.9, scaleY: 0.9)

        for key in 1...64 {
            _ = shown.take(
                answer([HostLayoutChild(key: key, target: place(0))]),
                locals: [hand], at: Double(key * 32),
                reducesMotion: false)
            _ = shown.take(
                answer([]), at: Double(key * 32 + 16),
                reducesMotion: false)
        }

        let offsets = try XCTUnwrap(
            Mirror(reflecting: shown).descendant("offsets")
                as? [Int: PresentationOffset])
        XCTAssertEqual(offsets.count, 0,
                       "no child remains to keep a press offset")
    }

    /// A PRESS OR A ROOM THAT CARRIES A CHILD ALONG SENDS IT BY NO NUMBER: whoever waits for a number's children takes none.
    func testAPressAndARoomSendAChildByNoNumber() {
        let following = LayoutBody.followsLayout(response: .milliseconds(300))
        for pressed in [true, false] {
            var shown = LayoutProgramPresentation()
            var hand = HandOffsetSprings()
            _ = shown.take(
                answer([HostLayoutChild(key: 1, target: place(0))]), layoutBodies: following, locals: [hand],
                room: Size(width: 300, height: 100), at: 0, reducesMotion: false)
            if pressed { hand.pressed = PresentationOffset(scaleX: 0.9, scaleY: 0.9) }
            _ = shown.take(
                answer([HostLayoutChild(key: 1, target: place(pressed ? 0 : 5))]), layoutBodies: following, locals: [hand],
                room: Size(width: pressed ? 300 : 310, height: 100), at: 16, reducesMotion: false)
            XCTAssertTrue(shown.moves, "pressed: \(pressed)")
            XCTAssertEqual(shown.ways(sentBy: 1), [], "pressed: \(pressed)")
        }
    }

    /// A CHILD A NUMBER MOVES AS THE ROOM JUMPS IS SENT BY THAT NUMBER still, whoever waits for it - a child that would go
    /// with its place too: it travels as one a change put elsewhere.
    func testAJumpDuringAResizeKeepsTheNumberThatMovedIt() {
        for body in [follower, spring] {
            var shown = LayoutProgramPresentation()
            _ = shown.take(
                answer([HostLayoutChild(key: 1, target: place(0))]),
                layoutBodies: body,
                room: Size(width: 300, height: 100),
                at: 0, reducesMotion: false)

            _ = shown.take(
                answer([HostLayoutChild(key: 1, target: place(100))]),
                moves: LayoutProgramMoves(sent: [7: .these([1])]),
                layoutBodies: body,
                room: Size(width: 302, height: 100),
                at: 16, reducesMotion: false)

            XCTAssertTrue(shown.moves)
            XCTAssertEqual(shown.ways(sentBy: 7).count, 1, "the room changed too, but the change moved this child: \(body)")
        }
    }
}
