// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension LayoutValues {
    /// Whether this child's place depends on the enclosing grid's available width.
    public var variesByWidth: Bool { !gridRules.isEmpty }

    /// Narrows a grid's stable width range to the widths that also keep this cell in place.
    public func gridInterval(at width: Double, within interval: Range<Double>) -> Range<Double> {
        gridRules.values.reduce(interval) { $0.clamped(to: $1.interval(at: width)) }
    }

    /// The cell at the same width the grid chooses its tracks at.
    public func inGrid(width: Double) -> Self {
        guard variesByWidth else { return self }
        var copy = self
        copy.row = gridRules[.gridRow]?.value(at: width) ?? row
        copy.column = gridRules[.gridColumn]?.value(at: width) ?? column
        copy.rowSpan = max(1, gridRules[.gridRowSpan]?.value(at: width) ?? rowSpan)
        copy.columnSpan = max(1, gridRules[.gridColumnSpan]?.value(at: width) ?? columnSpan)
        copy.gridRules = [:]
        return copy
    }
}

@MainActor private struct GridChild<Child: LayoutChild>: LayoutChild {
    let child: Child
    let values: LayoutValues
    var isShown: Bool { child.isShown }
    func size(offered width: Double?) -> Size { child.size(offered: width) }
    func size(offered width: Double?, height: Double?) -> Size { child.size(offered: width, height: height) }
    func firstBaseline(offered width: Double?) -> Double? { child.firstBaseline(offered: width) }
}

extension GridArithmetic {
    /// Interior width in points. An unbounded offer selects the base tracks and cells.
    public static func innerWidth(_ width: Double?, padding: Insets) -> Double {
        guard let width, width.isFinite else { return .infinity }
        return max(0, width - padding.start - padding.end)
    }

    /// Measures with one choice of tracks and cells before counting which tracks the children reach.
    @MainActor public static func size<Child: LayoutChild>(
        of items: [Child], rows: Thresholds<[GridLength]>, columns: Thresholds<[GridLength]>,
        rowSpacing: Double, columnSpacing: Double, padding: Insets, width: Double? = nil, height: Double? = nil
    ) -> Size {
        let w = innerWidth(width, padding: padding)
        let r = rows.value(at: w), c = columns.value(at: w)
        if items.contains(where: { $0.values.variesByWidth }) {
            let resolved = items.map { GridChild(child: $0, values: $0.values.inGrid(width: w)) }
            return size(of: resolved, rows: r, columns: c, rowSpacing: rowSpacing, columnSpacing: columnSpacing,
                        padding: padding, width: width, height: height)
        }
        return size(of: items, rows: r, columns: c, rowSpacing: rowSpacing, columnSpacing: columnSpacing,
                    padding: padding, width: width, height: height)
    }

    /// Places at the actual width, even when it differs from the original measurement offer.
    @MainActor public static func places<Child: LayoutChild>(
        of items: [Child], rows: Thresholds<[GridLength]>, columns: Thresholds<[GridLength]>,
        rowSpacing: Double, columnSpacing: Double, padding: Insets, in bounds: Rect, direction: LayoutDirection
    ) -> [Rect?] {
        let w = innerWidth(bounds.width, padding: padding)
        let r = rows.value(at: w), c = columns.value(at: w)
        if items.contains(where: { $0.values.variesByWidth }) {
            let resolved = items.map { GridChild(child: $0, values: $0.values.inGrid(width: w)) }
            return places(of: resolved, rows: r, columns: c, rowSpacing: rowSpacing, columnSpacing: columnSpacing,
                          padding: padding, in: bounds, direction: direction)
        }
        return places(of: items, rows: r, columns: c, rowSpacing: rowSpacing, columnSpacing: columnSpacing,
                      padding: padding, in: bounds, direction: direction)
    }
}
