// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// How an ItemsView's entries stand in AndroidX's recycler, as the host layer places them in a collection without
/// sections (`ItemsSpans`), in the relay's numbers: its layout kind, each entry's kind and columns, and its room in
/// pixels.
/// Design: docs/design/platforms/android/items.md#the-layout
struct AndroidItemsPlacement: Equatable {
    /// The relay's layout kind: down, across, or in columns (`AndroidItemsLayoutKind`).
    let layoutKind: Int32

    /// The grid's columns; one for a list or a row.
    let columns: Int

    /// Each entry's kind - an item, or a header or a footer (`AndroidItemKind`) - and columns, in the order the
    /// entries show.
    let kinds: [Int32]
    let spans: [Int32]

    /// Each entry's room around it - leading, top, trailing, bottom - in pixels.
    let insets: [Int32]

    /// How `entries` stand as `layout` says in `width` points, `density` pixels a point.
    init(_ entries: ItemsEntries, layout: ItemsLayout, width: Double, density: Double) {
        let itemsSpans = ItemsSpans(entries, layout: layout, width: width, spanning: true)
        layoutKind = switch layout {
        case .list: AndroidItemsLayoutKind.list.rawValue
        case .row: AndroidItemsLayoutKind.row.rawValue
        case .grid: AndroidItemsLayoutKind.grid.rawValue
        }
        columns = itemsSpans.columns
        kinds = itemsSpans.edges.map { ($0 ? AndroidItemKind.edge : .item).rawValue }
        spans = itemsSpans.spans.map { Int32(exactly: $0) ?? 1 }
        insets = itemsSpans.margins.flatMap { margin in
            [margin.start, margin.top, margin.end, 0].map { AndroidPixels.distance($0, density: density) }
        }
    }
}
