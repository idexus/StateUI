// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Grid: its children in rows and columns (`GridArithmetic`).
@MainActor
final class UIKitGridView: UIKitLayoutView {
    var rows: Thresholds<[GridLength]> = Thresholds([]) {
        didSet { if rows != oldValue { invalidate() } }
    }

    var columns: Thresholds<[GridLength]> = Thresholds([]) {
        didSet { if columns != oldValue { invalidate() } }
    }

    /// The room between two rows, and between two columns.
    var rowSpacing = 0.0 {
        didSet { if rowSpacing != oldValue { invalidate() } }
    }

    var columnSpacing = 0.0 {
        didSet { if columnSpacing != oldValue { invalidate() } }
    }

    /// The room inside the grid's own edge.
    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidate() } }
    }

    /// Draws the shade a placed layout lays over its card - the grid's second child - `opacity` opaque.
    /// Design: docs/design/platforms/uikit/drawing.md#a-placed-child
    func setShadeOpacity(_ opacity: Double) {
        guard items.count > 1 else { return }
        items[1].drawing?.placedOpacity = RangeArithmetic.clamped(opacity, lower: 0, upper: 1)
    }

    private func invalidate() {
        forgetMeasurements()
        setNeedsLayout()
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        GridArithmetic.size(
            of: items, rows: rows, columns: columns,
            rowSpacing: rowSpacing, columnSpacing: columnSpacing, padding: padding, width: width, height: height)
    }

    override func arrange(in bounds: Rect) {
        let places = GridArithmetic.places(
            of: items, rows: rows, columns: columns,
            rowSpacing: rowSpacing, columnSpacing: columnSpacing, padding: padding, in: bounds, direction: direction)
        for (item, place) in zip(items, places) {
            if let place { self.place(item, at: place) }
        }
    }
}
#endif
