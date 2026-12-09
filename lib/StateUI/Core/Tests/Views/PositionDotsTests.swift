// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The row of dots is made of rectangles every host already draws, so there
// is nothing in a host to check it against and everything worth pinning is
// here.

import XCTest

@_spi(Host) @testable import StateUI

@MainActor
final class PositionDotsTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// Every node of `type` in a patch, in order, however deep.
    private func nodes(_ type: NodeType, in patch: HostPatch) -> [HostPatch] {
        (patch.type == type ? [patch] : []) + patch.children.flatMap { nodes(type, in: $0) }
    }

    /// The dots a view describes.
    private func dots(_ view: some View) -> [HostPatch] {
        nodes(.rectangle, in: Renders().render(VStack { view }.node))
    }

    /// As many dots as the count, each the size it is given, the current one in its own color.
    func testTheCountIsTheDotsTheCurrentOneMarked() {
        let row = dots(PositionDots(count: 5, position: 2).dotColor(.gray).currentDotColor(.red)
            .dotSize(10))

        XCTAssertEqual(row.count, 5)
        XCTAssertEqual(row.map { $0.properties[.fill] }, [Color.gray, .gray, .red, .gray, .gray].map { Material.color($0).memberValue })
        XCTAssertEqual(row.map { $0.properties["VisualElement.width"] }, Array(repeating: .number(10), count: 5))
        XCTAssertEqual(row.map { $0.properties["VisualElement.height"] }, Array(repeating: .number(10), count: 5))
    }

    /// No more dots show than the cap lets, a run holding the position as near its middle as the ends allow.
    func testNoMoreDotsShowThanTheCapTheCurrentAmongThem() {
        let shown = { (position: Int) in
            PositionDots.shown(count: 12, position: position, maximumVisible: 5, hidesSingle: true)
        }
        XCTAssertEqual(shown(0), 0..<5)
        XCTAssertEqual(shown(6), 4..<9)
        XCTAssertEqual(shown(11), 7..<12)
        XCTAssertEqual(PositionDots.shown(count: 3, position: 1, maximumVisible: 5, hidesSingle: true), 0..<3)
        XCTAssertEqual(PositionDots.shown(count: 4, position: 0, maximumVisible: 0, hidesSingle: true), 0..<1)
    }

    /// A position outside the items - below the first, past the last, as far as an integer goes - shows the run
    /// at that end, a run of as many marks as are visible, within the items.
    func testAPositionOutsideTheItemsShowsTheRunAtThatEnd() {
        for count in [1, 2, 5, 12, Int.max] {
            for most in [0, 1, 5, Int.max] {
                let shown = [Int.min, -1, count, Int.max].map { position in
                    PositionDots.shown(count: count, position: position, maximumVisible: most, hidesSingle: false)
                }
                let run = min(count, max(1, most))
                XCTAssertEqual(shown[0...1].map(\.lowerBound), [0, 0], "\(count) \(most)")
                XCTAssertEqual(shown[2...3].map(\.upperBound), [count, count], "\(count) \(most)")
                XCTAssertTrue(shown.allSatisfy { $0.count == run }, "\(count) \(most)")
            }
        }

        let row = dots(PositionDots(count: 12, position: 6).maximumVisible(5).currentDotColor(.red))
        XCTAssertEqual(row.count, 5)
        XCTAssertEqual(row.firstIndex { $0.properties[.fill] == Material.color(.red).memberValue }, 2)
    }

    /// One lonely dot is hidden unless the row asks for it; no items, no dots.
    func testALoneDotIsHiddenUnlessAskedFor() {
        XCTAssertEqual(dots(PositionDots(count: 1, position: 0)).count, 0)
        XCTAssertEqual(dots(PositionDots(count: 1, position: 0).hidesForSingleItem(false)).count, 1)
        XCTAssertEqual(dots(PositionDots(count: 0, position: 0)).count, 0)
    }

    /// A LONE ITEM IS COUNTED AMONG THE ITEMS, NOT THE MARKS SHOWN: twelve items under `maximumVisible(1)` still show
    /// their one mark; one item hides its own mark as it hides its dot; a count or the choice from a state is heard
    /// as it is written.
    func testALoneItemIsCountedAmongTheItemsNotTheMarksShown() {
        XCTAssertEqual(PositionDots.shown(count: 12, position: 4, maximumVisible: 1, hidesSingle: true), 4..<5)
        XCTAssertEqual(dots(PositionDots(count: 12, position: 4).maximumVisible(1)).count, 1)

        let marks = { (names: [String]) in PositionDots(names, position: 0) { name in Text(name) } }
        let texts = { (view: PositionDots) in self.nodes(.text, in: Renders().render(VStack { view }.node)).count }
        XCTAssertEqual(texts(marks(["one"])), 0, "one item's own mark hidden")
        XCTAssertEqual(texts(marks(["one"]).hidesForSingleItem(false)), 1)
        XCTAssertEqual(texts(marks(Array(repeating: "mark", count: 12)).maximumVisible(1)), 1)

        let count = State(wrappedValue: 1)
        let hides = State(wrappedValue: true)
        let renders = Renders()
        let tree = {
            VStack { PositionDots(count: count.projectedValue, position: 0).hidesForSingleItem(hides.projectedValue) }
                .node
        }
        XCTAssertEqual(nodes(.rectangle, in: renders.render(tree())).count, 0)
        Renderer.shared.clearInvalidation()
        hides.wrappedValue = false
        XCTAssertEqual(
            nodes(.rectangle, in: renders.settled(tree(), changed: Renderer.shared.pendingChanges)).count, 1,
            "the lone dot asked for")
        Renderer.shared.clearInvalidation()
        hides.wrappedValue = true
        count.wrappedValue = 2
        let second = nodes(.rectangle, in: renders.settled(tree(), changed: Renderer.shared.pendingChanges))
        XCTAssertEqual(second.filter(\.fresh).count, 1, "a second item: its dot comes")
    }

    /// The room between the marks of a row: its stack's spacing - the innermost stack, the column around it first.
    private func room(in patch: HostPatch) -> MemberValue? {
        nodes(StackContract.nodeType, in: patch).last?.properties[StackElementContract.spacing.token]
    }

    /// THE ROOM BETWEEN THE MARKS is the dots' size where nothing else is said and what `spacing` says where it is -
    /// whatever the size, in either order, for dots and the items' own marks alike.
    func testTheRoomBetweenTheMarksIsTheirSizeUnlessSaid() {
        let room = { (view: PositionDots) in self.room(in: Renders().render(VStack { view }.node)) }
        let marks = { PositionDots(["one", "two"], position: 0) { name in Text(name) } }

        XCTAssertEqual(room(PositionDots(count: 3, position: 0)), .number(7), "the dots' own size")
        XCTAssertEqual(room(PositionDots(count: 3, position: 0).dotSize(10)), .number(10))
        XCTAssertEqual(room(PositionDots(count: 3, position: 0).dotSize(10).spacing(3)), .number(3))
        XCTAssertEqual(room(PositionDots(count: 3, position: 0).spacing(3).dotSize(10)), .number(3))
        XCTAssertEqual(
            dots(PositionDots(count: 3, position: 0).dotSize(10).spacing(3)).map { $0.properties["VisualElement.width"] },
            Array(repeating: .number(10), count: 3), "each dot its size")
        XCTAssertEqual(room(marks()), .number(7))
        XCTAssertEqual(room(marks().spacing(3)), .number(3))
    }

    /// The items' own marks, their position from a state: one item hides its row, and the room from a state reaches
    /// the row of marks as it stands.
    func testOwnMarksFromAStateHideAloneAndTakeTheirRoom() {
        let place = State(wrappedValue: 0)
        let gap = State(wrappedValue: 3.0)
        XCTAssertEqual(
            nodes(.text, in: Renders().render(VStack {
                PositionDots(["one"], position: place.projectedValue) { name in Text(name) }
            }.node)).count, 0, "one item's own mark hidden")

        let renders = Renders()
        let tree = {
            VStack {
                PositionDots(["one", "two"], position: place.projectedValue) { name in Text(name) }
                    .spacing(gap.projectedValue)
            }.node
        }
        XCTAssertEqual(room(in: renders.render(tree())), .number(3))
        Renderer.shared.clearInvalidation()
        gap.wrappedValue = 12
        XCTAssertEqual(room(in: renders.settled(tree(), changed: Renderer.shared.pendingChanges)), .number(12))
    }

    /// The room from a state: a write reaches the row as it stands.
    func testTheRoomFromAStateReachesTheRow() {
        let gap = State(wrappedValue: 3.0)
        let renders = Renders()
        let tree = { VStack { PositionDots(count: 3, position: 0).dotSize(10).spacing(gap.projectedValue) }.node }

        XCTAssertEqual(room(in: renders.render(tree())), .number(3))
        Renderer.shared.clearInvalidation()
        gap.wrappedValue = 12
        XCTAssertEqual(room(in: renders.settled(tree(), changed: Renderer.shared.pendingChanges)), .number(12))
    }

    /// A dot is round, a square has square corners.
    func testADotIsRoundASquareIsNot() {
        let round = dots(PositionDots(count: 2, position: 0).dotSize(8)).first?.properties[.cornerRadius]
        let square = dots(PositionDots(count: 2, position: 0).dotSize(8).dotShape(.square)).first?
            .properties[.cornerRadius]

        XCTAssertNotEqual(round, square)
        XCTAssertEqual(square, dots(Rectangle().cornerRadius(0)).first?.properties[.cornerRadius])
        XCTAssertEqual(round, dots(Rectangle().cornerRadius(4)).first?.properties[.cornerRadius])
    }

    /// Items are their own marks: one each, the current one whole and the others faded.
    func testItemsAreTheirOwnMarks() {
        let patch = Renders().render(VStack {
            PositionDots(["one", "two", "three"], position: 1) { name in Text(name) }
        }.node)
        let marks = nodes(.text, in: patch)

        XCTAssertEqual(marks.map { $0.properties[.text] }, ["one", "two", "three"].map { .string($0) })
        XCTAssertEqual(marks.map { $0.properties[.opacity] }, [.number(0.4), .number(1), .number(0.4)])
    }

    /// A count given from a state builds the row again as the state changes.
    func testACountFromAStateBuildsTheRowAgain() {
        let count = State(wrappedValue: 2)
        let renders = Renders()
        let tree = { VStack { PositionDots(count: count.projectedValue, position: 0) }.node }
        XCTAssertEqual(nodes(.rectangle, in: renders.render(tree())).count, 2)

        count.wrappedValue = 4
        XCTAssertEqual(nodes(.rectangle, in: renders.renderFromScratch(tree())).count, 4)
    }
}
