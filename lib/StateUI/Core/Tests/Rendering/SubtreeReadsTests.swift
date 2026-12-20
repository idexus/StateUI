// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A walk enters only what a write can change: a kept subtree nobody reads the written states in stands as it is,
// not entered - counted by the tally's `visited`.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
private final class Cell {
    @State var words = "cell"
}

/// A row's cells, one object: a row built with the same line is carried.
@MainActor
private final class Line {
    let cells: [Cell]

    init(_ count: Int) {
        cells = (0..<count).map { _ in Cell() }
    }
}

/// Shows one cell's words.
private struct Leaf: View {
    let cell: Cell

    var body: some View { AnyView(node: label(cell.words)) }
}

/// A line's cells in a stack, reading none of them itself.
private struct Row: View {
    let line: Line

    var body: some View { AnyView(node: stack(line.cells.map { Leaf(cell: $0).node })) }
}

@MainActor
private final class Choice {
    @State var second = false
}

/// Shows one cell or the other, as the choice says.
private struct Either: View {
    let choice: Choice
    let first: Cell
    let second: Cell

    var body: some View { AnyView(node: label(choice.second ? second.words : first.words)) }
}

/// A stack around a view, reading nothing.
private struct Wrap<Content: View>: View {
    let content: Content

    var body: some View { AnyView(node: stack([content.node])) }
}

/// A view an identity scope keeps, under a stack of its own.
private struct Noted: View {
    var body: some View { VStack { Text("note").id("note") } }
}

/// Holds the kept view one composed view deeper.
private struct Shelf: View {
    var body: some View { VStack { Noted() } }
}

/// An identity scope a composed view stands, over the kept view's holders and a cell's reader beside them.
private struct Desk: View {
    let cell: Cell

    var body: some View {
        VStack {
            Shelf()
            Leaf(cell: cell)
        }
        .identityScope(keeping: ["note"])
    }
}

@MainActor
final class SubtreeReadsTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
    }

    private var changed: Set<ObjectIdentifier> { Renderer.shared.pendingChanges }

    /// The words `patch` says, in the tree's order.
    private func words(in patch: HostPatch) -> [String] {
        patch.subtree.compactMap { $0.properties[.text]?.string }
    }

    private func rows(_ lines: [Line]) -> Node {
        stack(lines.map { Row(line: $0).node }, id: "root")
    }

    /// One cell written among a hundred rows of four: the walk enters the root, the cell's row and the cell.
    func testAWriteVisitsThePathToItsReader() {
        let renders = Renders()
        let lines = (0..<100).map { _ in Line(4) }
        renders.render(rows(lines))

        lines[40].cells[2].words = "written"
        let visited = Renderer.shared.visited
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(words(in: patch), ["written"])
        XCTAssertEqual(Renderer.shared.visited - visited, 3, "the root, the row, the cell")
    }

    /// A row whose cells read more states than a subtree's set holds is entered by every walk, and its cells asked
    /// one by one: none but the written one is entered.
    func testARowReadingManyStatesIsEnteredAndItsOtherCellsAreNot() {
        let renders = Renders()
        let lines = (0..<100).map { _ in Line(SubtreeReads.limit + 2) }
        renders.render(rows(lines))

        lines[40].cells[2].words = "written"
        let visited = Renderer.shared.visited
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(words(in: patch), ["written"])
        XCTAssertEqual(Renderer.shared.visited - visited, 1 + 100 + 1, "the root, every row, the cell")
    }

    /// A parent built again over rows carried as they were: no row is entered, nothing being written below it.
    func testACarriedViewNobodyWroteBelowIsNotEntered() {
        let renders = Renders()
        let lines = (0..<100).map { _ in Line(4) }
        renders.render(rows(lines))

        let visited = Renderer.shared.visited
        let again = renders.render(rows(lines))

        XCTAssertEqual(again.subtree.count, 1, "the root alone, saying nothing")
        XCTAssertEqual(Renderer.shared.visited - visited, 0)
    }

    /// The same with one cell written: its row, carried, is entered for it, and the cell.
    func testACarriedViewIsEnteredForAWriteBelowIt() {
        let renders = Renders()
        let lines = (0..<100).map { _ in Line(4) }
        renders.render(rows(lines))

        lines[7].cells[0].words = "written"
        let visited = Renderer.shared.visited
        let again = renders.render(rows(lines), changed: changed)

        XCTAssertEqual(words(in: again), ["written"])
        XCTAssertEqual(Renderer.shared.visited - visited, 2, "the row and the cell")
    }

    /// A view three kept levels down that comes to read another state is found by a write to that state, and no
    /// longer entered for the one it read before: every element above it says what stands below it now.
    func testAReaderWhoseReadsMovedIsFoundByWhatItReadsNow() {
        let renders = Renders()
        let choice = Choice(), first = Cell(), second = Cell()
        renders.render(stack([Wrap(content: Wrap(content: Either(choice: choice, first: first, second: second))).node], id: "root"))

        first.words = "first"
        let firstWritten = changed
        XCTAssertEqual(words(in: renders.revisit(changed: firstWritten)), ["first"])

        Renderer.shared.clearInvalidation()
        choice.second = true
        XCTAssertEqual(words(in: renders.revisit(changed: changed)), ["cell"])

        Renderer.shared.clearInvalidation()
        second.words = "second"
        XCTAssertEqual(words(in: renders.revisit(changed: changed)), ["second"], "the state it reads now reaches it")

        let visited = Renderer.shared.visited
        let patch = renders.revisit(changed: firstWritten)
        XCTAssertEqual(words(in: patch), [])
        XCTAssertEqual(Renderer.shared.visited - visited, 1, "the root alone: nothing below reads the first cell now")
    }

    /// A view an identity scope keeps, two composed views below it, stays where it stands as a walk for a state
    /// elsewhere leaves its holders alone, and as they are carried: nothing is parked.
    func testAViewAScopeKeepsStaysInItsPlaceUnderHoldersLeftAlone() throws {
        let renders = Renders()
        let cell = Cell()
        func page() -> Node { Node.page(Desk(cell: cell)) }
        // The scope's hidden holder, its last child, holds what the scope parked.
        func parked() throws -> [RenderedNode] {
            let scope = try XCTUnwrap(renders.elements.first { $0.scopedEntries != nil })
            XCTAssertNotNil(scope.placeholder, "a scope a walk builds again")
            return try XCTUnwrap(scope.children.last).children
        }
        func noteHolder() throws -> RenderedNode {
            try XCTUnwrap(renders.elements.first { $0.children.contains { $0.identity == AuthoredIdentity(AnyHashable("note")) } })
        }
        renders.render(page())
        let holder = try noteHolder()
        XCTAssertEqual(try parked().count, 0)

        cell.words = "written"
        XCTAssertEqual(words(in: renders.revisit(changed: changed)), ["written"])
        XCTAssertEqual(try parked().count, 0, "a clean walk parks nothing")
        XCTAssertTrue(try noteHolder() === holder, "the kept view stands under the holder it stood under")

        Renderer.shared.clearInvalidation()
        renders.render(page())
        XCTAssertEqual(try parked().count, 0, "nor does a build that carries its holders")
        XCTAssertTrue(try noteHolder() === holder)
    }

    // MARK: - The set

    private final class Marker {}

    private func states(_ count: Int) -> (kept: [Marker], ids: Set<ObjectIdentifier>) {
        let kept = (0..<count).map { _ in Marker() }
        return (kept, Set(kept.map(ObjectIdentifier.init)))
    }

    private func element(reading reads: Set<ObjectIdentifier>, children: [RenderedNode] = []) -> RenderedNode {
        let node = RenderedNode(id: .numbered(0), type: .text, properties: [:], events: [:], reads: reads, children: children)
        node.summarize()
        return node
    }

    /// A subtree's set is its element's reads and its children's, exactly, while they are few.
    func testASubtreesSetHoldsItsOwnReadsAndItsChildrens() {
        let (kept, ids) = states(4)
        let each = kept.map { element(reading: [ObjectIdentifier($0)]) }

        XCTAssertEqual(SubtreeReads(own: [], children: []), .states([]))
        XCTAssertEqual(SubtreeReads(own: [], children: each), .states(ids))
        XCTAssertEqual(SubtreeReads(own: ids, children: each), .states(ids))
        XCTAssertEqual(SubtreeReads(own: [ObjectIdentifier(kept[0])], children: [each[1]]),
                       .states([ObjectIdentifier(kept[0]), ObjectIdentifier(kept[1])]))
    }

    /// Past the limit a subtree's set is `many`, and so is every set above it; `many` is disjoint with nothing.
    func testASubtreeReadingMoreThanTheLimitIsMany() {
        let (kept, ids) = states(SubtreeReads.limit + 1)
        let (_, other) = states(1)
        let each = kept.map { element(reading: [ObjectIdentifier($0)]) }

        XCTAssertEqual(SubtreeReads(own: ids, children: []), .many)
        XCTAssertEqual(SubtreeReads(own: [], children: each), .many)
        XCTAssertEqual(SubtreeReads(own: [], children: Array(each.dropLast())), .states(ids.subtracting([ObjectIdentifier(kept.last!)])))
        XCTAssertEqual(SubtreeReads(own: [], children: [element(reading: [], children: each)]), .many)

        XCTAssertFalse(SubtreeReads.many.isDisjoint(with: other))
        XCTAssertTrue(SubtreeReads(own: [], children: Array(each.dropLast())).isDisjoint(with: other))
        XCTAssertFalse(SubtreeReads(own: [], children: Array(each.dropLast())).isDisjoint(with: [ObjectIdentifier(kept[0])]))
    }
}
