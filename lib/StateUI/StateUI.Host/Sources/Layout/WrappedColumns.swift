// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The columns of a vertical stack, measured at physical widths before any item is placed.
/// Design: docs/design/host/layout.md#a-column-that-wraps
struct WrappedColumns {
    private struct Cell {
        let index: Int
        let values: LayoutValues
        let natural: Size
    }

    private struct Column {
        var cells: [Cell] = []
        var width = 0.0
        var height = 0.0
        var growth = StackGrowth()
    }

    private var columns: [Column] = []
    private let count: Int

    @MainActor
    init<Child: LayoutChild>(_ items: [Child], width: Double?, height: Double, spacing: Double) {
        count = items.count
        var column = Column()
        for (index, item) in items.enumerated() where item.isShown {
            let values = item.values
            let margin = values.margin
            let size = item.size(offered: width.map { max(0, $0 - margin.start - margin.end) })
            let grows = values.grows(along: .vertical)
            let needed = margin.top + (grows ? values.boundedHeight(0) : size.height) + margin.bottom
            if !column.cells.isEmpty, column.height + spacing + needed > height {
                columns.append(column)
                column = Column()
            }
            column.height += (column.cells.isEmpty ? 0 : spacing) + needed
            column.width = max(column.width, margin.start + size.width + margin.end)
            if grows { column.growth.add(minimum: values.minimumHeight, maximum: values.maximumHeight) }
            column.cells.append(Cell(index: index, values: values, natural: size))
        }
        if !column.cells.isEmpty { columns.append(column) }
    }

    func size(lineSpacing: Double) -> Size {
        Size(width: columns.reduce(0) { $0 + $1.width } + Double(max(0, columns.count - 1)) * lineSpacing,
             height: columns.map(\.height).max() ?? 0)
    }

    func places(in room: Rect, spacing: Double, lineSpacing: Double, alignment: TextAlignment) -> [Rect?] {
        var places = [Rect?](repeating: nil, count: count)
        var x = room.x
        for column in columns {
            let share = column.growth.share(in: room.height - column.height + column.growth.minimum)
            var y = room.y
            for cell in column.cells {
                let values = cell.values
                let margin = values.margin
                let available = max(0, column.width - margin.start - margin.end)
                let width = ExtentArithmetic.of(
                    option: values.horizontal, stated: values.width, natural: cell.natural.width, available: available,
                    minimum: values.minimumWidth, maximum: values.maximumWidth)
                let start = ExtentArithmetic.start(
                    option: values.horizontal, extent: width, start: x + margin.start, available: available)
                let height = values.grows(along: .vertical) ? values.boundedHeight(share) : cell.natural.height
                places[cell.index] = Rect(x: start, y: y + margin.top, width: width, height: height)
                y += margin.top + height + margin.bottom + spacing
            }
            let left = max(0, room.y + room.height - (y - spacing))
            let shift = alignment == .end ? left : alignment == .center ? left / 2 : 0
            if shift != 0 {
                for cell in column.cells { places[cell.index]?.y += shift }
            }
            x += column.width + lineSpacing
        }
        return places
    }
}
