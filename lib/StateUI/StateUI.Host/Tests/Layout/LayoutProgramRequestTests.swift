// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// How an element measures a change of its layout's description as it asks the program in its own frame: another
/// description, or another place the motion set out from, asked where the last frame stood - and nothing of a
/// room, or of the parameters moving.
/// Design: docs/design/host/layout.md#asked-in-the-hosts-frame
@MainActor
final class LayoutProgramRequestTests: XCTestCase {
    /// What a program was asked, in order: its parameters' first number and its room's width.
    private final class Asked {
        var at: [(lane: Double, width: Double)] = []
    }

    /// A program numbered `revision` of the views `keys`, `gap` apart across, moved a gap a unit of its one
    /// parameter - shifted by where the motion set out, a `leap` a unit - the last of them at its room's right
    /// edge where `fills`.
    private func program(
        _ revision: UInt64, slot: UInt64 = 1, keys: [Int] = [1, 2, 3], gap: Double = 100, leap: Double = 0,
        fills: Bool = false, asked: Asked? = nil
    ) -> HostLayoutProgram {
        HostLayoutProgram(
            slot: slot, revision: revision, layOut: { _, _ in }, answered: { HostLayoutAnswer() }, frontItemUnit: nil,
            place: { lanes, from, width, _ in
                asked?.at.append((lanes[0], width))
                return HostLayoutAnswer(children: keys.enumerated().map { index, key in
                    let across = fills && index == keys.count - 1
                        ? width - 10 : (Double(index) - lanes[0]) * gap + from[0] * leap
                    return HostLayoutChild(key: key, target: Self.place(across))
                })
            },
            axes: [], measuredBy: { _ in }, measure: nil, run: nil)
    }

    private static func place(_ x: Double) -> HostPlacement {
        HostPlacement(
            bounds: Rect(x: x, y: 0, width: 10, height: 10), translationX: 0, translationY: 0, rotation: 0, scaleX: 1,
            scaleY: 1, opacity: 1, zIndex: 0, shade: HostPlacement.unshaded)
    }

    private let room = Size(width: 300, height: 200)

    /// THE FIRST ANSWER IS NO CHANGE: nothing stood for a view's way to be measured from.
    func testTheFirstAnswerIsNoChange() throws {
        var request = LayoutProgramRequest()

        let answer = try XCTUnwrap(request.ask(program(1), at: [0], from: [0], in: room))

        XCTAssertEqual(answer.children.map(\.target.bounds.x), [0, 100, 200])
        XCTAssertEqual(request.change, LayoutProgramChange())
    }

    /// A PROGRAM THAT ANSWERS AT NO PARAMETERS IS ASKED NONE.
    func testAProgramOfNoPlaceIsAskedNothing() {
        var request = LayoutProgramRequest()
        let plain = HostLayoutProgram(slot: 1, revision: 1, layOut: { _, _ in }, placed: { [] })

        XCTAssertNil(request.ask(plain, at: [0], from: [0], in: room))
    }

    /// ANOTHER DESCRIPTION IS MEASURED WHERE THE LAST FRAME STOOD: each view it puts elsewhere there is the
    /// change's, a view it leaves is not, and the frame's own places are asked last.
    func testAnotherDescriptionIsMeasuredWhereTheLastFrameStood() throws {
        var request = LayoutProgramRequest()
        _ = request.ask(program(1), at: [0.5], from: [0], in: room)

        let asked = Asked()
        let answer = try XCTUnwrap(request.ask(program(2, gap: 50, asked: asked), at: [1], from: [0], in: room))

        XCTAssertEqual(request.change.number, 1)
        XCTAssertEqual(request.change.places.mapValues(\.bounds.x), [1: -25, 2: 25, 3: 75], "at 0.5, the new gap")
        XCTAssertEqual(answer.children.map(\.target.bounds.x), [-50, 0, 50], "the frame's own places, at 1")
        XCTAssertEqual(asked.at.map(\.lane), [0.5, 1], "where the parameters stand, last")
    }

    /// ANOTHER LAYOUT IS ANOTHER DESCRIPTION, though both number their builds from one.
    func testAnotherLayoutOfTheSameNumberIsAnotherDescription() {
        var request = LayoutProgramRequest()
        _ = request.ask(program(1), at: [0], from: [0], in: room)

        _ = request.ask(program(1, slot: 2, gap: 50), at: [0], from: [0], in: room)

        XCTAssertEqual(request.takeAsked().described, [2, 3])
        XCTAssertEqual(request.change.places.mapValues(\.bounds.x), [2: 50, 3: 100])
    }

    /// A VIEW JOINING IS THE CHANGE'S, AT ITS PLACE; the views the change moves nowhere are not.
    func testAViewJoiningIsTheChanges() {
        var request = LayoutProgramRequest()
        _ = request.ask(program(1, keys: [1, 2]), at: [0], from: [0], in: room)

        _ = request.ask(program(2, keys: [1, 2, 3]), at: [0], from: [0], in: room)

        XCTAssertEqual(request.change.places.mapValues(\.bounds.x), [3: 200])
    }

    /// A DESCRIPTION THAT MOVES NO VIEW IS NO CHANGE: the change before it stands, under its number.
    func testADescriptionThatMovesNoViewIsNoChange() {
        var request = LayoutProgramRequest()
        _ = request.ask(program(1), at: [0], from: [0], in: room)
        _ = request.ask(program(2, gap: 50), at: [0], from: [0], in: room)
        let changed = request.change

        _ = request.ask(program(3, gap: 50), at: [0], from: [0], in: room)

        XCTAssertEqual(request.change, changed)
    }

    /// THE SAME DESCRIPTION BUILT AGAIN DESCRIBES NOTHING ANEW, though the motion set out from another place meanwhile and its
    /// views moved by that; another description does.
    func testTheSameDescriptionBuiltAgainDescribesNothingAnew() {
        var request = LayoutProgramRequest()
        _ = request.ask(program(1, leap: 10), at: [0], from: [0], in: room)
        XCTAssertEqual(request.takeAsked().described, [], "the first sends nothing anywhere")

        _ = request.ask(program(2, leap: 10), at: [0.5], from: [1], in: room)
        XCTAssertEqual(request.change.number, 1, "its views moved")
        XCTAssertEqual(request.takeAsked().described, [], "by where the motion set out alone")

        _ = request.ask(program(3, gap: 50, leap: 10), at: [0.5], from: [2], in: room)
        XCTAssertEqual(request.change.number, 2)
        XCTAssertEqual(request.takeAsked().described, [1, 2, 3], "said otherwise")

        _ = request.ask(program(3, gap: 50, leap: 10), at: [0.5], from: [3], in: room)
        XCTAssertNil(request.takeAsked().described, "no other description was asked")
    }

    /// EACH CHANGE HAS A NUMBER OF ITS OWN: one changed again sets its views out anew.
    func testEachChangeHasItsOwnNumber() {
        var request = LayoutProgramRequest()
        _ = request.ask(program(1), at: [0], from: [0], in: room)
        _ = request.ask(program(2, gap: 50), at: [0], from: [0], in: room)

        _ = request.ask(program(3), at: [0], from: [0], in: room)

        XCTAssertEqual(request.change.number, 2)
        XCTAssertEqual(request.change.places.mapValues(\.bounds.x), [2: 100, 3: 200])
    }

    /// THE PARAMETERS MOVING, AND A NEW ROOM, ARE NO CHANGE: the layout follows both at once, asked once a frame.
    func testTheParametersAndTheRoomAreNoChange() throws {
        var request = LayoutProgramRequest()
        let asked = Asked()
        let filling = program(1, fills: true, asked: asked)
        _ = request.ask(filling, at: [0], from: [0], in: room)

        _ = request.ask(filling, at: [1], from: [0], in: room)
        let wider = try XCTUnwrap(request.ask(filling, at: [1], from: [0], in: Size(width: 500, height: 200)))

        XCTAssertEqual(wider.children.map(\.target.bounds.x), [-100, 0, 490])
        XCTAssertEqual(request.change, LayoutProgramChange())
        XCTAssertEqual(asked.at.count, 3, "once a frame")
    }

    /// A NEW ROOM WITH A NEW DESCRIPTION MEASURES THE DESCRIPTION ALONE: in the room the last frame stood in.
    func testAChangeIsMeasuredInTheRoomTheLastFrameStoodIn() {
        var request = LayoutProgramRequest()
        _ = request.ask(program(1, fills: true), at: [0], from: [0], in: room)

        _ = request.ask(program(2, gap: 50, fills: true), at: [0], from: [0], in: Size(width: 500, height: 200))

        XCTAssertEqual(request.change.places.mapValues(\.bounds.x), [2: 50], "the last, at its room's edge, stood")
    }

    /// ANOTHER PLACE THE MOTION SET OUT FROM IS A CHANGE WHERE THE ARITHMETIC READS IT, and none where it does not.
    func testAnotherSetOutIsAChangeWhereTheArithmeticReadsIt() {
        var reading = LayoutProgramRequest()
        _ = reading.ask(program(1, leap: 10), at: [1.25], from: [0], in: room)
        _ = reading.ask(program(1, leap: 10), at: [1.5], from: [1], in: room)
        XCTAssertEqual(reading.change.number, 1)
        XCTAssertEqual(reading.change.places.mapValues(\.bounds.x), [1: -115, 2: -15, 3: 85], "at 1.25, from 1")

        var blind = LayoutProgramRequest()
        _ = blind.ask(program(1), at: [1.25], from: [0], in: room)
        _ = blind.ask(program(1), at: [1.5], from: [1], in: room)
        XCTAssertEqual(blind.change, LayoutProgramChange())
    }

    /// A CHILD THAT STANDS WHERE IT STOOD IS SENT NOWHERE, though its description and the place the motion set out from each moved
    /// it by itself.
    func testAStartingPointCanCancelADescriptionsMove() {
        var request = LayoutProgramRequest()
        _ = request.ask(
            program(1, gap: 100, leap: 50),
            at: [0], from: [0], in: room)
        _ = request.takeAsked().described

        _ = request.ask(
            program(2, gap: 50, leap: 50),
            at: [0], from: [1], in: room)

        XCTAssertEqual(request.change.places.mapValues(\.bounds.x),
                       [1: 50, 3: 150])
        XCTAssertEqual(request.takeAsked().described, [3],
                       "the middle child is still going to 100")
        XCTAssertEqual(request.change.carried, [1])
    }

    /// A board of three views: the first by the first number, the second by the second and the room, the third by whichever of
    /// the first two is more.
    private func board(asked: Asked, build: UInt64 = 1) -> HostLayoutProgram {
        HostLayoutProgram(
            slot: 1, revision: build, layOut: { _, _ in }, answered: { HostLayoutAnswer() }, frontItemUnit: nil,
            place: { lanes, _, width, _ in
                asked.at.append((lanes[0], width))
                return HostLayoutAnswer(children: [
                    HostLayoutChild(key: 1, target: Self.place(lanes[0])),
                    HostLayoutChild(key: 2, target: Self.place(lanes[1] + width)),
                    HostLayoutChild(key: 3, target: Self.place(max(lanes[0], lanes[1]))),
                ])
            },
            axes: [], measuredBy: { _ in }, measure: nil, run: nil)
    }

    /// What the board says as its numbers go from nought to `samples`, for the changes `watches`; and how often it is asked.
    private func moves(
        _ samples: [Double], in other: Size? = nil, build: UInt64 = 1, follows: Bool = true, for watches: LayoutProgramWatch...
    ) -> (asks: Int, moves: LayoutProgramMoves) {
        let (asked, nought) = (Asked(), samples.map { _ in 0.0 })
        var request = LayoutProgramRequest()
        _ = request.ask(board(asked: asked), at: nought, from: nought, in: room, for: watches)
        _ = request.takeAsked()
        asked.at = []
        _ = request.ask(
            board(asked: asked, build: build), at: samples, from: nought, in: other ?? room, for: watches, follows: { follows })
        return (asked.at.count, request.takeAsked().moves)
    }

    /// WHOSE NUMBERS MOVED A VIEW IS ASKED ONCE A CHANGE THAT WAITS, and only where something else moved too: nobody waiting, or
    /// nothing else moving, the board is asked where its numbers stand alone.
    func testWhoMovedAViewIsAskedForTheChangesThatWait() {
        let (x, y) = (Lanes([0]), Lanes([1]))
        XCTAssertEqual(moves([5, 5]).asks, 1, "nobody waits")

        let one = moves([5, 0], for: LayoutProgramWatch(change: 7, coming: x))
        XCTAssertEqual(one.asks, 1)
        XCTAssertEqual(one.moves.sent, [7: .all])

        let beside = moves([5, 6], for: LayoutProgramWatch(change: 7, coming: x))
        XCTAssertEqual(beside.asks, 3, "without its number, and with its number alone")
        XCTAssertEqual(beside.moves.sent, [7: .these([1])], "the third goes where the second number sends it")

        let resized = moves([5, 0], in: Size(width: 500, height: 200), for: LayoutProgramWatch(change: 7, coming: x))
        XCTAssertEqual(resized.moves.sent, [7: .these([1, 3])], "the second by the room alone")
        XCTAssertEqual(moves([0, 0], in: Size(width: 500, height: 200), for: LayoutProgramWatch(change: 7, coming: x)).asks, 1)

        let alongside = moves([5, 6], follows: false, for: LayoutProgramWatch(change: 7, coming: x))
        XCTAssertEqual(alongside.asks, 1, "no view comes on behind its place: there is nothing to wait for")

        // But a view a jumping room sends off comes on behind, and one another description has follow its place from now on.
        let jumping = moves([5, 0], in: Size(width: 500, height: 200), follows: false, for: LayoutProgramWatch(change: 7, coming: x))
        XCTAssertEqual(jumping.moves.sent, [7: .these([1, 3])], "the room moved too")
        let described = moves([5, 0], build: 2, follows: false, for: LayoutProgramWatch(change: 7, coming: x))
        XCTAssertEqual(described.moves.sent, [7: .these([1, 3])], "described anew")

        let sentOn = moves([5, 6], for: LayoutProgramWatch(change: 7, coming: x, come: y))
        XCTAssertEqual(sentOn.moves.sent, [7: .these([1])])
        XCTAssertEqual(sentOn.moves.sentOn, [7: .these([2, 3])])
    }

    /// A VIEW TWO NUMBERS MOVE, EITHER OF THEM ENOUGH, IS THE CHANGE'S THAT SENT BOTH, and each one's where two changes sent one
    /// each; a third number it never reads moves it for nobody.
    func testAViewEitherOfTwoNumbersMovesIsEachSenders() {
        let both = moves([5, 5, 9], for: LayoutProgramWatch(change: 7, coming: Lanes([0, 1])), LayoutProgramWatch(change: 8, coming: Lanes([2])))
        XCTAssertEqual(both.moves.sent, [7: .these([1, 2, 3]), 8: .these([])])

        let each = moves([5, 5, 9], for: LayoutProgramWatch(change: 7, coming: Lanes([0])), LayoutProgramWatch(change: 8, coming: Lanes([1])))
        XCTAssertEqual(each.moves.sent, [7: .these([1, 3]), 8: .these([2, 3])])

        let three = moves(
            [5, 5, 9], for: LayoutProgramWatch(change: 7, coming: Lanes([0])), LayoutProgramWatch(change: 8, coming: Lanes([1])),
            LayoutProgramWatch(change: 9, coming: Lanes([2])))
        XCTAssertEqual(three.moves.sent, [7: .these([1, 3]), 8: .these([2, 3]), 9: .these([])])
    }

    /// WHOSE CHILD IT IS DOES NOT TURN ON WHETHER ANOTHER WRITER AWAITS ANYTHING: a number enough to bring it there is its own.
    func testAnUnwatchedWriterDoesNotChangeWhoseChildItIs() {
        let x = LayoutProgramWatch(change: 7, coming: Lanes([0]))
        let y = LayoutProgramWatch(change: 8, coming: Lanes([1]))

        let watched = moves([5, 5], for: x, y).moves
        let plain = moves([5, 5], for: x).moves

        XCTAssertEqual(watched.sent[7], .these([1, 3]))
        XCTAssertEqual(plain.sent[7], watched.sent[7],
                       "the other writer asked for no receipt")

        let farther = moves([5, 6], for: x).moves
        XCTAssertEqual(farther.sent[7], .these([1]))
    }
}
