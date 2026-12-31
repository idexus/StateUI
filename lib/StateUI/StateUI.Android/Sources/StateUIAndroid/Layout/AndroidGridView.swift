// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Grid: the host layer's grid arithmetic over a `StateUIViewGroup`.
@MainActor
final class AndroidGridView: AndroidTravelingLayout {
    var rows: Thresholds<[GridLength]> = Thresholds([]) {
        didSet { if rows != oldValue { invalidateMeasurements() } }
    }

    var columns: Thresholds<[GridLength]> = Thresholds([]) {
        didSet { if columns != oldValue { invalidateMeasurements() } }
    }

    /// The room between two rows, and between two columns, in points.
    var rowSpacing = 0.0 {
        didSet { if rowSpacing != oldValue { invalidateMeasurements() } }
    }

    var columnSpacing = 0.0 {
        didSet { if columnSpacing != oldValue { invalidateMeasurements() } }
    }

    /// The room inside the grid's own edge, in points.
    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidateMeasurements() } }
    }

    /// Draws the shade a placed layout lays over its card - the grid's second child - `opacity` opaque.
    /// Design: docs/design/platforms/android/drawing.md#a-placed-child
    func setShadeOpacity(_ opacity: Double) {
        guard items.count > 1 else { return }
        items[1].view.setOpacity(RangeArithmetic.clamped(opacity, lower: 0, upper: 1))
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        GridArithmetic.size(
            of: items, rows: rows, columns: columns,
            rowSpacing: rowSpacing, columnSpacing: columnSpacing, padding: padding, width: width, height: height)
    }

    override func arrange(in bounds: Rect) {
        beginArrangement(width: bounds.width, height: bounds.height)
        let places = GridArithmetic.places(
            of: items, rows: rows, columns: columns,
            rowSpacing: rowSpacing, columnSpacing: columnSpacing, padding: padding, in: bounds, direction: direction)
        for (item, place) in zip(items, places) {
            if let place { self.place(item, at: place) }
        }
    }
}
