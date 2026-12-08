// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SpacerContract` on a host: a spacer takes the room its stack's other children leave, so the child after it
/// stands at the stack's far end - each case made for both stacks.
@_spi(Host) public enum SpacerFamily: ConformanceFamily {
    public static let name = "Spacer"

    public static var cases: [ConformanceCase] {
        [MemberCases.standsAlone("Spacer"), takesTheRoomLeft(.horizontal), takesTheRoomLeft(.vertical),
         asksItsPreferredLength(.horizontal), asksItsPreferredLength(.vertical),
         growsFromItsPreferredLengthAndGivesItBack(.horizontal), growsFromItsPreferredLengthAndGivesItBack(.vertical),
         followsItsPreferredLengthsState(), givesWayBeforeWords(), breaksAWrappingLine(.horizontal),
         breaksAWrappingLine(.vertical)]
    }

    /// In a stack 200 long, two boxes of 20 and a space between them: the second box stands at 180.
    @MainActor
    static func takesTheRoomLeft(_ orientation: Orientation) -> ConformanceCase {
        ConformanceCase("\(orientation).aSpacerTakesTheRoomItsStackLeaves", proves: [
            VerdictSubject(SpacerContract.self),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle")]) { s in
            let last = Received<[Double]>()
            s.start {
                VStack {
                    Stack(orientation) {
                        Rectangle()
                            .fill(.red)
                            .width(20)
                            .height(20)
                        Spacer()
                        Rectangle()
                            .fill(.blue)
                            .width(20)
                            .height(20)
                            .onEvent(ViewContract.layoutFrameChanged) { last.values.append($0) }
                    }
                    .spacing(8)
                    .width(orientation == .horizontal ? 200 : 40)
                    .height(orientation == .horizontal ? 40 : 200)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let along = orientation == .horizontal ? 0 : 1
            s.settle { last.values.last.map(ViewFrameReport.place)?[along] == 180 }
            s.expect(last.values.last.map(ViewFrameReport.place)?[along], 180, "at the stack's far end")
        }
    }

    /// A stack measured by its children - two boxes of 20 and a spacer asking 40 - stands its second box at 60.
    @MainActor
    static func asksItsPreferredLength(_ orientation: Orientation) -> ConformanceCase {
        ConformanceCase("\(orientation).aStackMeasuredByItsChildrenCountsASpacersPreferredLength", proves: [
            preferred(orientation),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle")]) { s in
            let last = Received<[Double]>()
            s.start {
                VStack {
                    Stack(orientation) {
                        box(.red)
                        asking(40, along: orientation)
                        box(.blue).onEvent(ViewContract.layoutFrameChanged) { last.values.append($0) }
                    }
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let along = orientation == .horizontal ? 0 : 1
            s.settle { last.values.last.map(ViewFrameReport.place)?[along] == 60 }
            s.expect(last.values.last.map(ViewFrameReport.place)?[along], 60, "after the spacer's 40")
        }
    }

    /// Spacers asking 40 and 10, each before a box of 10: in 170 they grow alike to 90 and 60, in 50 they give back
    /// in proportion to 24 and 6.
    @MainActor
    static func growsFromItsPreferredLengthAndGivesItBack(_ orientation: Orientation) -> ConformanceCase {
        ConformanceCase("\(orientation).spacersGrowFromTheirPreferredLengthsAndGiveThemBackInProportion", proves: [
            preferred(orientation),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle")]) { s in
            let boxes = (0..<4).map { _ in Received<[Double]>() }
            let along = orientation == .horizontal ? 0 : 1
            let pair = { (room: Double, first: Int) in
                Stack(orientation) {
                    asking(40, along: orientation)
                    box(.red, 10).onEvent(ViewContract.layoutFrameChanged) { boxes[first].values.append($0) }
                    asking(10, along: orientation)
                    box(.blue, 10).onEvent(ViewContract.layoutFrameChanged) { boxes[first + 1].values.append($0) }
                }
                .width(orientation == .horizontal ? room : 10)
                .height(orientation == .horizontal ? 10 : room)
            }
            s.start {
                VStack {
                    pair(170, 0)
                    pair(50, 2)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let places = { boxes.map { $0.values.last.map(ViewFrameReport.place)?[along] } }
            s.settle { places() == [90, 160, 24, 40] }
            s.expect(places()[0], 90, "in room, 40 grown by 50")
            s.expect(places()[1], 160, "and 10 grown by 50")
            s.expect(places()[2], 24, "short of room, 40 given back to 24")
            s.expect(places()[3], 40, "and 10 to 6")
        }
    }

    /// A spacer asking a length from a state: the box after it stands at 60, and at 30 once the state says 10.
    @MainActor
    static func followsItsPreferredLengthsState() -> ConformanceCase {
        ConformanceCase("aSpacersPreferredLengthFollowsItsState", proves: [
            VerdictSubject(SpacerContract.preferredWidth),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle")]) { s in
            let last = Received<[Double]>()
            let gap = State(wrappedValue: 40.0)
            s.start {
                VStack {
                    Stack(.horizontal) {
                        box(.red)
                        Spacer().preferredWidth(gap.projectedValue)
                        box(.blue).onEvent(ViewContract.layoutFrameChanged) { last.values.append($0) }
                    }
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            s.settle { last.values.last.map(ViewFrameReport.place)?[0] == 60 }
            s.expect(last.values.last.map(ViewFrameReport.place)?[0], 60, "after the spacer's 40")
            gap.wrappedValue = 10
            s.settle { last.values.last.map(ViewFrameReport.place)?[0] == 30 }
            s.expect(last.values.last.map(ViewFrameReport.place)?[0], 30, "after the spacer's 10")
        }
    }

    /// Words, a spacer asking 16 and a box of 20 in a row first roomy, then only 26 wider than the words: the spacer
    /// gives 10 of its 16 back and the words keep their width.
    @MainActor
    static func givesWayBeforeWords() -> ConformanceCase {
        ConformanceCase("aRowShortOfRoomTakesItFromItsSpacerBeforeItsWords", proves: [
            VerdictSubject(SpacerContract.preferredWidth),
        ], needs: [
            VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle"),
            VerdictSubject(ViewContract.layoutFrameChanged, on: "Text"),
        ]) { s in
            let words = Received<[Double]>()
            let last = Received<[Double]>()
            let room = State(wrappedValue: 400.0)
            s.start {
                VStack {
                    Stack(.horizontal) {
                        Text("Short of room").onEvent(ViewContract.layoutFrameChanged) { words.values.append($0) }
                        Spacer().preferredWidth(16)
                        box(.blue).onEvent(ViewContract.layoutFrameChanged) { last.values.append($0) }
                    }
                    .width(room.projectedValue)
                    .height(40)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let width = { words.values.last.map(ViewFrameReport.size)?[0] }
            let place = { last.values.last.map(ViewFrameReport.place)?[0] }
            s.settle { width() != nil && place() == 380 }
            let natural = width() ?? 0
            s.expect(place(), 380, "in room, the box at the row's end")
            room.wrappedValue = natural + 26
            s.settle { place().map { abs($0 - (natural + 6)) <= 0.5 } ?? false }
            s.expect(width(), natural, within: 0.5, "the words keep their width")
            s.expect(place(), natural + 6, within: 0.5, "the spacer keeps 6 of its 16")
        }
    }

    /// A box of 120, a spacer asking 40 and a box of 40 in a wrapping stack of 170: the last box breaks onto the next
    /// line, as the spacer's 40 leaves it no room on the first.
    @MainActor
    static func breaksAWrappingLine(_ orientation: Orientation) -> ConformanceCase {
        ConformanceCase("\(orientation).aWrappingStackBreaksAtTheLengthASpacerAsks", proves: [
            preferred(orientation),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle")]) { s in
            let last = Received<[Double]>()
            let horizontal = orientation == .horizontal
            s.start {
                VStack {
                    Stack(orientation) {
                        Rectangle().fill(.red).width(horizontal ? 120 : 20).height(horizontal ? 20 : 120)
                        asking(40, along: orientation)
                        Rectangle().fill(.blue).width(horizontal ? 40 : 20).height(horizontal ? 20 : 40)
                            .onEvent(ViewContract.layoutFrameChanged) { last.values.append($0) }
                    }
                    .spacing(0)
                    .wraps(true)
                    .width(horizontal ? 170 : 60)
                    .height(horizontal ? 60 : 170)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let expected: [Double] = horizontal ? [0, 20] : [20, 0]
            let corner = { last.values.last.map { Array(ViewFrameReport.place($0).prefix(2)) } }
            s.settle { corner() == expected }
            s.expect(corner(), expected, "at the next line's start")
        }
    }

    private static func preferred(_ orientation: Orientation) -> VerdictSubject {
        orientation == .horizontal
            ? VerdictSubject(SpacerContract.preferredWidth) : VerdictSubject(SpacerContract.preferredHeight)
    }

    @MainActor
    private static func asking(_ length: Double, along orientation: Orientation) -> Spacer {
        orientation == .horizontal ? Spacer().preferredWidth(length) : Spacer().preferredHeight(length)
    }

    @MainActor
    private static func box(_ color: Color, _ side: Double = 20) -> Rectangle {
        Rectangle().fill(color).width(side).height(side)
    }
}
