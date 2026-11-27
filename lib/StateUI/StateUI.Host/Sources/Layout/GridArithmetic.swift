// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A grid's arithmetic: fixed, automatic and proportional tracks, and each shown child in its cells.
/// Design: docs/design/host/layout.md#grids
@_spi(Host) public enum GridArithmetic {
    /// The room the grid takes at its tracks' natural sizes. Where that is wider than the width offered, the
    /// columns share the offer as a placement would, and each row is as tall as its children at those widths.
    @MainActor
    public static func size<Child: LayoutChild>(
        of items: [Child], rows: [GridLength], columns: [GridLength],
        rowSpacing: Double, columnSpacing: Double, padding: Insets, width offered: Double? = nil
    ) -> LayoutSize {
        let (rowCount, columnCount) = counts(items.map(\.values), rows: rows, columns: columns)
        let columnDefinitions = completed(columns, count: columnCount)
        var columnSizes = trackSizes(
            items, definitions: columnDefinitions, count: columnCount,
            available: nil, spacing: columnSpacing, vertical: false)
        let width = padding.start + padding.end + columnSizes.reduce(0, +)
            + columnSpacing * Double(max(columnCount - 1, 0))

        if let offered, width > offered {
            columnSizes = trackSizes(
                items, definitions: columnDefinitions, count: columnCount,
                available: max(0, offered - padding.start - padding.end), spacing: columnSpacing, vertical: false)
        }
        let rowSizes = trackSizes(
            items, definitions: completed(rows, count: rowCount), count: rowCount,
            available: nil, spacing: rowSpacing, vertical: true, columns: (columnSizes, columnSpacing))

        return LayoutSize(
            width: width,
            height: padding.top + padding.bottom + rowSizes.reduce(0, +)
                + rowSpacing * Double(max(rowCount - 1, 0)))
    }

    /// Where each child stands in `bounds`, in order; nil for a hidden one. Right to left, column 0 is
    /// the rightmost.
    @MainActor
    public static func places<Child: LayoutChild>(
        of items: [Child], rows: [GridLength], columns: [GridLength],
        rowSpacing: Double, columnSpacing: Double, padding: Insets, in bounds: Rect,
        direction: LayoutDirection
    ) -> [Rect?] {
        leftToRight(
            of: items, rows: rows, columns: columns, rowSpacing: rowSpacing,
            columnSpacing: columnSpacing, padding: padding, in: bounds)
            .map { $0.map { direction.places($0, in: bounds) } }
    }

    /// The places as a grid written left to right has them.
    @MainActor
    private static func leftToRight<Child: LayoutChild>(
        of items: [Child], rows: [GridLength], columns: [GridLength],
        rowSpacing: Double, columnSpacing: Double, padding: Insets, in bounds: Rect
    ) -> [Rect?] {
        let content = bounds.inset(padding)
        let (rowCount, columnCount) = counts(items.map(\.values), rows: rows, columns: columns)
        let columnSizes = trackSizes(
            items, definitions: completed(columns, count: columnCount), count: columnCount,
            available: content.width, spacing: columnSpacing, vertical: false)
        let rowSizes = trackSizes(
            items, definitions: completed(rows, count: rowCount), count: rowCount,
            available: content.height, spacing: rowSpacing, vertical: true, columns: (columnSizes, columnSpacing))
        let rowOrigins = origins(of: rowSizes, start: content.y, spacing: rowSpacing)
        let columnOrigins = origins(of: columnSizes, start: content.x, spacing: columnSpacing)

        return items.map { item in
            guard item.isShown else { return nil }
            let values = item.values
            let margin = values.margin
            let standing = cell(of: values)
            let row = min(standing.row, rowCount - 1)
            let column = min(standing.column, columnCount - 1)
            let rowEnd = min(row + standing.rowSpan, rowCount)
            let columnEnd = min(column + standing.columnSpan, columnCount)
            let cellWidth = columnSizes[column..<columnEnd].reduce(0, +)
                + columnSpacing * Double(max(columnEnd - column - 1, 0))
            let cellHeight = rowSizes[row..<rowEnd].reduce(0, +)
                + rowSpacing * Double(max(rowEnd - row - 1, 0))
            let availableWidth = max(0, cellWidth - margin.start - margin.end)
            let availableHeight = max(0, cellHeight - margin.top - margin.bottom)
            let natural = item.size(offered: availableWidth)
            let width = ExtentArithmetic.of(
                option: values.horizontal, stated: values.width, natural: natural.width,
                available: availableWidth, minimum: values.minimumWidth, maximum: values.maximumWidth)
            let height = ExtentArithmetic.of(
                option: values.vertical, stated: values.height, natural: natural.height,
                available: availableHeight, minimum: values.minimumHeight, maximum: values.maximumHeight)

            return Rect(
                x: ExtentArithmetic.start(
                    option: values.horizontal, extent: width,
                    start: columnOrigins[column] + margin.start, available: availableWidth),
                y: ExtentArithmetic.start(
                    option: values.vertical, extent: height,
                    start: rowOrigins[row] + margin.top, available: availableHeight),
                width: width,
                height: height)
        }
    }

    /// The grid's rows and columns, each defined: those its definitions give and its children reach (`cell`), one
    /// share where it says none (`completed`) - what a host lays out a native grid by.
    /// Design: docs/design/host/layout.md#grids
    public static func tracks(
        reaching values: [LayoutValues], rows: [GridLength], columns: [GridLength]
    ) -> (rows: [GridLength], columns: [GridLength]) {
        let (rowCount, columnCount) = counts(values, rows: rows, columns: columns)
        return (completed(rows, count: rowCount), completed(columns, count: columnCount))
    }

    /// How many rows and columns the grid has: its definitions, or as many as its children reach - one at least.
    private static func counts(
        _ values: [LayoutValues], rows: [GridLength], columns: [GridLength]
    ) -> (rows: Int, columns: Int) {
        let cells = values.map(cell(of:))
        return (max(rows.count, cells.map { $0.row + $0.rowSpan }.max() ?? 1, 1),
                max(columns.count, cells.map { $0.column + $0.columnSpan }.max() ?? 1, 1))
    }

    /// The most tracks a grid reaches by its children's cells: a row or a column past them stands in the last.
    static let mostTracks = 1000

    /// The cell a child stands in, within a grid: a row or a column before the first is the first, a span of none
    /// is one, and nothing reaches past the most tracks - so measuring and placing read one cell.
    /// Design: docs/design/host/layout.md#grids
    public static func cell(of values: LayoutValues) -> (row: Int, column: Int, rowSpan: Int, columnSpan: Int) {
        let row = min(max(values.row, 0), mostTracks - 1)
        let column = min(max(values.column, 0), mostTracks - 1)
        return (row, column, min(max(values.rowSpan, 1), mostTracks - row),
                min(max(values.columnSpan, 1), mostTracks - column))
    }

    /// `definitions`, with a proportional track of one share for every track they do not define - a length or a
    /// share that is no finite number defining none.
    /// Design: docs/design/host/layout.md#tracks
    private static func completed(_ definitions: [GridLength], count: Int) -> [GridLength] {
        let defined = definitions.map { definition -> GridLength in
            switch definition {
            case .fixed(let amount), .proportional(let amount): amount.isFinite ? definition : .proportional(1)
            case .automatic: definition
            }
        }
        return defined + Array(repeating: .proportional(1), count: max(0, count - definitions.count))
    }

    /// Each track's size: fixed as stated, automatic as its children ask, proportional by share. A child spanning
    /// tracks asks of them what they lack together. A row measures each child at the width of the `columns` it
    /// stands in, where they are known.
    /// Design: docs/design/host/layout.md#tracks
    @MainActor
    private static func trackSizes<Child: LayoutChild>(
        _ items: [Child], definitions: [GridLength], count: Int,
        available: Double?, spacing: Double, vertical: Bool,
        columns: (sizes: [Double], spacing: Double)? = nil
    ) -> [Double] {
        var sizes = Array(repeating: 0.0, count: count)

        for index in 0..<count {
            if case .fixed(let length) = definitions[index] { sizes[index] = max(0, length) }
        }

        func extent(_ item: Child) -> Double {
            let margin = item.values.margin
            let measured = item.size(offered: columns.map { columns in
                let standing = cell(of: item.values)
                let first = min(standing.column, columns.sizes.count - 1)
                let last = min(first + standing.columnSpan, columns.sizes.count)
                let room = columns.sizes[first..<last].reduce(0, +)
                    + columns.spacing * Double(max(last - first - 1, 0))
                return max(0, room - margin.start - margin.end)
            })
            return vertical
                ? measured.height + margin.top + margin.bottom
                : measured.width + margin.start + margin.end
        }

        func share(_ index: Int) -> Double? {
            if case .proportional(let share) = definitions[index] { return max(share, 0) }
            return nil
        }

        func lack(_ item: Child, in tracks: Range<Int>) -> Double {
            extent(item) - tracks.reduce(0) { $0 + sizes[$1] } - spacing * Double(tracks.count - 1)
        }

        let shown = items.enumerated().filter { $0.element.isShown }.map { order, item in
            let standing = cell(of: item.values)
            let first = min(vertical ? standing.row : standing.column, count - 1)
            let span = vertical ? standing.rowSpan : standing.columnSpan
            return (item: item, tracks: first..<min(first + span, count), order: order)
        }

        // Fewest tracks first, a child with no proportional track shares its lack alike among its automatic ones.
        for (item, tracks, _) in shown.sorted(by: { ($0.tracks.count, $0.order) < ($1.tracks.count, $1.order) }) {
            let automatic = tracks.filter { definitions[$0] == .automatic }
            guard !automatic.isEmpty, !tracks.contains(where: { share($0) != nil }) else { continue }
            let lacking = lack(item, in: tracks)
            guard lacking > 0 else { continue }
            for index in automatic { sizes[index] += lacking / Double(automatic.count) }
        }

        let fixed = sizes.reduce(0, +) + spacing * Double(max(count - 1, 0))
        let starWeight = definitions.reduce(0.0) { weight, definition in
            if case .proportional(let share) = definition { return weight + max(share, 0.000_001) }
            return weight
        }
        // With no room given, the remainder is the least whose shares hold every child spanning a proportional track.
        var remainder = max(0, (available ?? fixed) - fixed)
        if available == nil {
            remainder = shown.reduce(0.0) { least, child in
                let shares = child.tracks.reduce(0.0) { $0 + (share($1) ?? 0) }
                guard shares > 0 else { return least }
                return max(least, lack(child.item, in: child.tracks) * starWeight / shares)
            }
        }

        for index in 0..<count {
            guard case .proportional(let share) = definitions[index] else { continue }
            sizes[index] = remainder * max(share, 0.000_001) / starWeight
        }

        return sizes
    }

    /// Where each track starts, from `start`, with `spacing` between them.
    private static func origins(of sizes: [Double], start: Double, spacing: Double) -> [Double] {
        var answer: [Double] = []
        var cursor = start

        for size in sizes {
            answer.append(cursor)
            cursor += size + spacing
        }

        return answer
    }
}
