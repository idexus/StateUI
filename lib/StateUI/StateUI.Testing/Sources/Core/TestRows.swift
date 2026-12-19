// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// How a list's entries stand in rows along it - a grid's side by side in its columns, a list's one a row - with the
/// room each keeps, by the host layer's arithmetic (`ItemsSpans`): the spacing before a row, and where each entry
/// stands across the list and how wide.
/// Design: docs/design/host/testing.md#a-lists-rows
struct TestRows {
    /// Where an entry stands across the list, and its row.
    struct Place {
        let row: Int
        let crossStart: Double
        let crossLength: Double
    }

    /// Each entry's place, in the order the entries show.
    private(set) var places: [Place] = []
    /// The first entry of each row.
    private(set) var starts: [Int] = []
    /// The room kept along the list before each row.
    private(set) var before: [Double] = []

    /// The rows `count` entries stand in, as `layout` sets them out `cross` points across.
    init(_ entries: ItemsEntries, count: Int, layout: ItemsLayout, cross: Double) {
        let spans = ItemsSpans(entries, layout: layout, width: cross, spanning: true)
        guard spans.spans.count == count, count > 0 else {
            for index in 0..<count { add(index, Place(row: index, crossStart: 0, crossLength: cross), before: 0) }
            return
        }
        let across = layout.isAcross
        let width = cross / Double(spans.columns)
        // The column the next entry takes in the row being filled; none taken yet starts a row.
        var column = 0
        for index in 0..<count {
            let (span, margin) = (spans.spans[index], spans.margins[index])
            if column > 0, column + span > spans.columns { column = 0 }
            let row = column == 0 ? starts.count : starts.count - 1
            let place = across
                ? Place(row: row, crossStart: 0, crossLength: cross)
                : Place(row: row, crossStart: Double(column) * width + margin.start,
                        crossLength: Double(span) * width - margin.start - margin.end)
            add(index, place, before: across ? margin.start : margin.top)
            column += span
            if column >= spans.columns { column = 0 }
        }
    }

    private mutating func add(_ index: Int, _ place: Place, before room: Double) {
        if place.row == starts.count {
            starts.append(index)
            before.append(room)
        } else {
            before[place.row] = max(before[place.row], room)
        }
        places.append(place)
    }

    /// How many rows.
    var count: Int { starts.count }

    /// The entries of `row`, in the order they show.
    func entries(in row: Int) -> Range<Int> {
        starts[row]..<(row + 1 < starts.count ? starts[row + 1] : places.count)
    }
}
