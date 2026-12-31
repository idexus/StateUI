// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The rules every host's collection keeps alike: the changes told one by one, the end reached, a grid's columns.
@MainActor
final class ItemsRulesTests: XCTestCase {
    /// Removals come last first from the old list, insertions first first into the new one, and a list applied
    /// that way comes out as the new list.
    func testChangesTurnTheOldListIntoTheNew() {
        let cases: [([String], [String])] = [
            ([], ["a", "b"]), (["a", "b"], []), (["a", "b", "c"], ["a", "c"]), (["a", "c"], ["a", "b", "c"]),
            (["a", "b", "c", "d"], ["d", "a", "b", "c"]), (["a", "b", "c"], ["c", "b", "a"]),
            (["a", "b", "c"], ["a", "b", "c"]), (["x", "a", "y", "b"], ["b", "a", "z"]),
        ]
        for (old, new) in cases {
            let changes = ItemsChanges(from: old, to: new)
            var list = old
            for position in changes.removed { list.remove(at: position) }
            for position in changes.inserted { list.insert(new[position], at: position) }
            XCTAssertEqual(list, new, "\(old) to \(new)")
            XCTAssertEqual(changes.removed, changes.removed.sorted(by: >), "removals last first")
            XCTAssertEqual(changes.inserted, changes.inserted.sorted(), "insertions first first")
        }
    }

    /// An entry that keeps its place against the others is neither removed nor inserted; one moved is both.
    func testOnlyWhatMovedIsRemovedAndInserted() {
        XCTAssertTrue(ItemsChanges(from: ["a", "b", "c"], to: ["a", "b", "c"]).isEmpty)
        let added = ItemsChanges(from: ["a", "b", "c"], to: ["a", "x", "b", "c"])
        XCTAssertEqual(added.removed, [])
        XCTAssertEqual(added.inserted, [1])
        let moved = ItemsChanges(from: ["a", "b", "c", "d"], to: ["d", "a", "b", "c"])
        XCTAssertEqual(moved.removed, [3])
        XCTAssertEqual(moved.inserted, [0])
    }

    /// Removals and insertions come as runs of neighbors, in the order they are told.
    func testChangesComeInRunsOfNeighbors() {
        let changes = ItemsChanges(from: ["a", "b", "c", "d", "e", "f"], to: ["a", "x", "y", "d", "z"])
        XCTAssertEqual(changes.removed, [5, 4, 2, 1])
        XCTAssertEqual(changes.removedRuns, [4..<6, 1..<3], "last first")
        XCTAssertEqual(changes.inserted, [1, 2, 4])
        XCTAssertEqual(changes.insertedRuns, [1..<3, 4..<5], "first first")
    }

    /// A tap selects the item as the list's mode says, and opens it unless it changes a selection of many.
    func testATapSelectsAndOpensAsTheModeSays() {
        let taps = [
            ItemsTap(on: "b", mode: .none, selected: [], count: 1),
            ItemsTap(on: "b", mode: .single, selected: ["a"], count: 1),
            ItemsTap(on: "b", mode: .multiple, selected: ["a"], count: 1),
            ItemsTap(on: "a", mode: .multiple, selected: ["a", "b"], count: 1),
        ]
        XCTAssertEqual(taps.map(\.selected), [nil, ["b"], ["a", "b"], ["b"]])
        XCTAssertEqual(taps.map(\.opens), [true, true, false, false])
        XCTAssertEqual([.none, .single, .multiple].map(ItemsTap.opens(in:)), [true, true, false], "a toolkit's own tap")
    }

    /// The second click of a double-click, and any later one of its run, neither selects nor opens: the first did.
    func testATapPastTheFirstOfItsRunDoesNothing() {
        for mode in [SelectionMode.none, .single, .multiple] {
            let tap = ItemsTap(on: "b", mode: mode, selected: ["b"], count: 2)
            XCTAssertNil(tap.selected, "\(mode)")
            XCTAssertFalse(tap.opens, "\(mode)")
        }
    }

    /// Where the toolkit selects on a click itself, the click opens the item in a list selecting none, and the item
    /// it left selected in a list selecting one - not one a click with the platform's key took away - first of its
    /// run alone; a click on a list selecting many opens nothing.
    func testAToolkitsOwnClickOpensWhatItLeftSelected() {
        XCTAssertTrue(ItemsTap.opens("b", in: .none, selected: [], count: 1))
        XCTAssertTrue(ItemsTap.opens("b", in: .single, selected: ["b"], count: 1))
        XCTAssertFalse(ItemsTap.opens("b", in: .single, selected: [], count: 1), "a click taking the item away")
        XCTAssertFalse(ItemsTap.opens("b", in: .single, selected: ["b"], count: 2), "the second of a double-click")
        XCTAssertFalse(ItemsTap.opens("b", in: .none, selected: [], count: 2))
        XCTAssertFalse(ItemsTap.opens("b", in: .multiple, selected: ["b"], count: 1))
    }

    /// Return opens the selected item of a list selecting one, and nothing in a list selecting none or many - which
    /// takes it all the same.
    func testReturnOpensTheSelectedItemOfAListSelectingOne() {
        let items = ["a", "b", "c"]
        let one = ItemsKey(.return, items: items, layout: .list(), mode: .single, selected: ["b"])
        XCTAssertEqual(one.opens, "b")
        XCTAssertNil(one.selected)
        XCTAssertTrue(one.isTaken)
        for key in [
            ItemsKey(.return, items: items, layout: .list(), mode: .single, selected: []),
            ItemsKey(.return, items: items, layout: .list(), mode: .none, selected: []),
            ItemsKey(.return, items: items, layout: .list(), mode: .multiple, selected: ["a", "b"]),
            ItemsKey(.return, items: items, layout: .list(), mode: .multiple, selected: ["b"]),
        ] {
            XCTAssertNil(key.opens)
            XCTAssertNil(key.selected)
            XCTAssertTrue(key.isTaken, "Return is the list's whole: nothing else hears it")
        }
    }

    /// Down and up move a selection of one in a list to the next and the previous item - from none, to the first and
    /// the last - and stop at the ends; they move nothing in a list selecting none or many, nor across a row or a grid.
    func testTheArrowsMoveASelectionOfOne() {
        let items = ["a", "b", "c"]
        let move = { (key: Key, selected: [String]) in
            ItemsKey(key, items: items, layout: .list(), mode: .single, selected: selected).selected
        }
        XCTAssertEqual(move(.downArrow, ["a"]), ["b"])
        XCTAssertEqual(move(.upArrow, ["c"]), ["b"])
        XCTAssertEqual(move(.downArrow, []), ["a"])
        XCTAssertEqual(move(.upArrow, []), ["c"])
        XCTAssertNil(move(.downArrow, ["c"]), "at the end")
        XCTAssertNil(move(.upArrow, ["a"]), "at the start")
        XCTAssertNil(ItemsKey(.downArrow, items: items, layout: .list(), mode: .single, selected: ["a"]).opens)
        XCTAssertFalse(ItemsKey(.downArrow, items: items, layout: .list(), mode: .single, selected: ["c"]).isTaken)
        for key in [
            ItemsKey(.downArrow, items: items, layout: .list(), mode: .none, selected: []),
            ItemsKey(.downArrow, items: items, layout: .list(), mode: .multiple, selected: ["a"]),
            ItemsKey(.downArrow, items: items, layout: .grid(minimumItemWidth: 80), mode: .single, selected: ["a"]),
            ItemsKey(.downArrow, items: items, layout: .row(), mode: .single, selected: ["a"]),
            ItemsKey(.escape, items: items, layout: .list(), mode: .single, selected: ["a"]),
        ] {
            XCTAssertNil(key.selected)
            XCTAssertFalse(key.isTaken)
        }
        XCTAssertNil(ItemsKey(.downArrow, items: [], layout: .list(), mode: .single, selected: []).selected, "no items")
    }

    /// An item stands at the start, the center or the end of the room; nearest moves it only where it is not wholly
    /// in view, the shorter way.
    func testAnAlignmentPlacesTheItem() {
        XCTAssertEqual(ScrollAlignment.start.place(of: 500, length: 40, in: 300, at: 0), 500)
        XCTAssertEqual(ScrollAlignment.center.place(of: 500, length: 40, in: 300, at: 0), 370)
        XCTAssertEqual(ScrollAlignment.end.place(of: 500, length: 40, in: 300, at: 0), 240)
        XCTAssertNil(ScrollAlignment.nearest.place(of: 100, length: 40, in: 300, at: 0), "wholly in view")
        XCTAssertEqual(ScrollAlignment.nearest.place(of: 500, length: 40, in: 300, at: 0), 240, "below: to the end")
        XCTAssertEqual(ScrollAlignment.nearest.place(of: 100, length: 40, in: 300, at: 400), 100, "above: to the start")
    }

    /// A scroller's offset for an item is the alignment's place, past the bar over it and held within its reach: no
    /// further back than the bar, no further on than its content's end and the bar under it.
    func testAScrollerTakesTheAnchorsPlaceWithinItsReach() {
        let offset = { (alignment: ScrollAlignment, start: Double) in
            alignment.offset(of: start, length: 40, side: 300, content: 1_000, before: 20, after: 10, at: 0)
        }
        XCTAssertEqual(offset(.start, 500), 480, "the place, less the bar before it")
        XCTAssertEqual(offset(.start, 0), -20, "never before the bar")
        XCTAssertEqual(offset(.start, 980), 710, "never past the content's end and the bar after it")
        XCTAssertNil(offset(.nearest, 100), "wholly in view")
    }

    /// In a list the items of a group stand `spacing` apart, a header or a footer keeps no room, and a row spaces
    /// its items across.
    func testAListSpacesTheItemsOfAGroup() {
        let entries = ItemsEntries(sections: [
            .init("0", header: "h", items: ["a", "b"]), .init("1", items: ["c", "d"]),
        ])
        let list = ItemsSpans(entries, layout: .list(spacing: 6), width: 300, spanning: true)
        XCTAssertEqual(list.edges, [true, false, false, false, false])
        XCTAssertEqual(list.margins.map(\.top), [0, 0, 6, 0, 6])
        XCTAssertEqual(list.spans, [1, 1, 1, 1, 1])
        let row = ItemsSpans(entries, layout: .row(spacing: 8), width: 300, spanning: true)
        XCTAssertEqual(row.margins.map(\.start), [0, 0, 8, 0, 8])
    }

    /// Spanning, a grid's header spans every column and a group's last item what its row has left; each item is a
    /// column's width, `spacing` from the next.
    func testAGridGroupStartsARowWhereEntriesSpan() {
        let entries = ItemsEntries(sections: [.init("0", items: ["a", "b", "c", "d"]), .init("1", header: "h", items: ["e"])])
        let grid = ItemsSpans(entries, layout: .grid(minimumItemWidth: 90, spacing: 10), width: 300, spanning: true)
        XCTAssertEqual(grid.columns, 3)
        XCTAssertEqual(grid.spans, [1, 1, 1, 3, 3, 3], "the fourth fills its row; the header all; the last its row")
        let itemWidth = (300.0 - 20) / 3
        for (place, margin) in grid.margins.enumerated() where !grid.edges[place] {
            let width = Double(grid.spans[place]) * 100 - margin.start - margin.end
            XCTAssertEqual(width, itemWidth, accuracy: 0.001, "entry \(place) a column's width")
        }
        XCTAssertEqual(grid.margins[1].start, 10.0 / 3, accuracy: 0.001, "ten from the first")
        XCTAssertEqual(grid.margins.map(\.top), [0, 0, 0, 10, 0, 0])
    }

    /// Without spanning, every entry takes the next cell, a header too.
    func testAGridWithoutSpanningTakesTheNextCell() {
        let entries = ItemsEntries(sections: [.init("0", header: "h", items: ["a", "b", "c"])])
        let grid = ItemsSpans(entries, layout: .grid(minimumItemWidth: 90, spacing: 10), width: 300, spanning: false)
        XCTAssertEqual(grid.spans, [1, 1, 1, 1])
        XCTAssertEqual(grid.margins.map(\.top), [0, 0, 0, 10])
        XCTAssertEqual(grid.margins[3].start, 0, "the fourth cell starts the second row")
    }

    /// The end is told once as the last item in view comes within reach of the last of all; again only after the
    /// user scrolled away, or once items came or went.
    func testTheEndIsToldOnceUntilTheUserLeavesItOrItemsComeOrGo() {
        var watch = EndReachedWatch()
        XCTAssertFalse(watch.reached(count: 30, last: 20, within: 5))
        XCTAssertTrue(watch.reached(count: 30, last: 24, within: 5), "within five of the last")
        XCTAssertFalse(watch.reached(count: 30, last: 29, within: 5), "told once")
        XCTAssertFalse(watch.reached(count: 30, last: 10, within: 5))
        XCTAssertTrue(watch.reached(count: 30, last: 26, within: 5), "again, after leaving it")
        XCTAssertFalse(watch.reached(count: 60, last: 29, within: 30), "a count alone is no reason")
        watch.itemsCameOrWent()
        XCTAssertTrue(watch.reached(count: 60, last: 29, within: 30), "again, once items came or went")
        XCTAssertFalse(watch.reached(count: 0, last: -1, within: 5), "an empty list has no end")
    }

    /// No item in view is no end reached, however short the list: the end is told as its last rows come into
    /// view, and a view emptied for a moment after tells it no second time.
    func testAViewShowingNoItemReachesNoEnd() {
        var watch = EndReachedWatch()
        XCTAssertFalse(watch.reached(count: 3, last: -1, within: 3), "nothing in view yet")
        XCTAssertTrue(watch.reached(count: 3, last: 2, within: 3), "the rows came into view")
        XCTAssertFalse(watch.reached(count: 3, last: -1, within: 3))
        XCTAssertFalse(watch.reached(count: 3, last: 2, within: 3), "an emptied moment is no scrolling away")
    }

    /// A grid holds as many columns as fit its narrowest item, one at least, the columns sharing the rest.
    func testAGridHoldsTheColumnsItsWidthFits() {
        XCTAssertEqual(ItemsGridArithmetic.columns(width: 400, minimumItemWidth: 120, spacing: 8), 3)
        XCTAssertEqual(ItemsGridArithmetic.columns(width: 376, minimumItemWidth: 120, spacing: 8), 3, "exactly three")
        XCTAssertEqual(ItemsGridArithmetic.columns(width: 375, minimumItemWidth: 120, spacing: 8), 2)
        XCTAssertEqual(ItemsGridArithmetic.columns(width: 80, minimumItemWidth: 120, spacing: 8), 1, "one at least")
        XCTAssertEqual(ItemsGridArithmetic.columnWidth(width: 400, columns: 3, spacing: 8), 128)
    }

    /// Any numbers count the columns, and none traps: a spacing below nought or not finite is nought, a width not
    /// finite holds one column, and no column is narrower than a point.
    func testAGridCountsItsColumnsForAnyNumbers() {
        XCTAssertEqual(ItemsGridArithmetic.columns(width: 400, minimumItemWidth: 100, spacing: -100), 4,
            "below nought is nought")
        XCTAssertEqual(ItemsGridArithmetic.columns(width: 400, minimumItemWidth: 100, spacing: .nan), 4)
        XCTAssertEqual(ItemsGridArithmetic.columns(width: 400, minimumItemWidth: 100, spacing: .infinity), 4)
        XCTAssertEqual(ItemsGridArithmetic.columns(width: .infinity, minimumItemWidth: 100, spacing: 8), 1)
        XCTAssertEqual(ItemsGridArithmetic.columns(width: 400, minimumItemWidth: 1e-300, spacing: 0), 400,
            "a point at least")
        XCTAssertEqual(ItemsGridArithmetic.columnWidth(width: 400, columns: 4, spacing: -100), 100)
    }
}
