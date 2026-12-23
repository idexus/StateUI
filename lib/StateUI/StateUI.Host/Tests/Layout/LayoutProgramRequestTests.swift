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

    /// WHAT MOVED EACH VIEW COSTS NOTHING WHERE ONE NUMBER MOVES, and an ask a number, and one of them all, where several things move at once - only
    /// where a view follows its place, which is who asks.
    func testWhatMovedEachViewIsAskedOnlyWhereSeveralThingsMoveAtOnce() {
        func asks(_ samples: [Double], in room: Size, follows: Bool) -> (count: Int, moves: LayoutProgramMoves) {
            let asked = Asked()
            let board = HostLayoutProgram(
                slot: 1, revision: 1, layOut: { _, _ in }, answered: { HostLayoutAnswer() }, frontItemUnit: nil,
                place: { lanes, _, width, _ in
                    asked.at.append((lanes[0], width))
                    return HostLayoutAnswer(children: [
                        HostLayoutChild(key: 1, target: Self.place(lanes[0])),
                        HostLayoutChild(key: 2, target: Self.place(lanes[1] + width)),
                    ])
                },
                axes: [], measuredBy: { _ in }, measure: nil, run: nil)
            var request = LayoutProgramRequest()
            _ = request.ask(board, at: [0, 0], from: [0, 0], in: self.room, follows: { follows })
            _ = request.takeAsked()
            asked.at = []
            _ = request.ask(board, at: samples, from: [0, 0], in: room, follows: { follows })
            return (asked.at.count, request.takeAsked().moves)
        }

        let one = asks([5, 0], in: room, follows: true)
        XCTAssertEqual(one.count, 1)
        XCTAssertEqual(one.moves.of(1), Lanes([0]))

        let two = asks([5, 5], in: room, follows: true)
        XCTAssertEqual(two.count, 4)
        XCTAssertEqual([two.moves.of(1), two.moves.of(2)], [Lanes([0]), Lanes([1])])
        XCTAssertEqual(asks([5, 5], in: room, follows: false).count, 1, "nobody asks")

        let resized = asks([5, 0], in: Size(width: 500, height: 200), follows: true)
        XCTAssertEqual([resized.moves.of(1), resized.moves.of(2)], [Lanes([0]), []], "the second by the room alone")
        XCTAssertEqual(asks([0, 0], in: Size(width: 500, height: 200), follows: true).count, 1, "no number moved")
    }
}
