// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// AppKit's deterministic implementation of StateUI's row-and-column layout.
@MainActor
final class AppKitGridView: AppKitTravelingLayout, AppKitWidthConstrainedMeasuring,
    AppKitMeasurementCaching {
    let measurements = MeasurementCache()
    var rows: Thresholds<[GridLength]> = Thresholds([]) {
        didSet { if rows != oldValue { invalidateMeasurements() } }
    }
    var columns: Thresholds<[GridLength]> = Thresholds([]) {
        didSet { if columns != oldValue { invalidateMeasurements() } }
    }
    var rowSpacing: CGFloat = 0 {
        didSet { if rowSpacing != oldValue { invalidateMeasurements() } }
    }
    var columnSpacing: CGFloat = 0 {
        didSet { if columnSpacing != oldValue { invalidateMeasurements() } }
    }
    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidateMeasurements() } }
    }
    private var items: [AppKitLayoutChild] = []

    override var isFlipped: Bool { true }

    func setItems(_ items: [AppKitLayoutChild]) {
        setItems(items, presenting: items.map(\.view))
    }

    /// Takes `items` to measure and place, and `views` - theirs, and those of children kept as they leave - as its
    /// subviews in that order: a view no item names stands where it stood.
    /// Design: docs/design/platforms/appkit/views.md#a-view-kept-as-it-leaves
    func setItems(_ items: [AppKitLayoutChild], presenting views: [NSView]) {
        presented = views
        let same = AppKitLayoutChild.sameArrangement(self.items, items)
        if !same { self.items = items }
        orderChildren()
        if !same { invalidateMeasurements() }
    }

    /// A grid draws its children in the tree's order - its `zIndex` order - a child a shared entry carries last.
    override func orderChildren() {
        standInDrawingOrder(of: items, placedBy: [])
    }

    /// Applies a placed layout's shade to its guaranteed second child.
    func setShadeOpacity(_ opacity: Double) {
        guard items.count > 1 else { return }
        items[1].view.alphaValue = RangeArithmetic.clamped(opacity, lower: 0, upper: 1)
    }

    override var intrinsicContentSize: NSSize {
        fittingContentSize(width: nil)
    }

    /// The grid at its tracks' natural sizes, its rows as tall as their children at the widths the offer
    /// leaves the columns: measured once for each width and kept until something under it changes.
    func fittingContentSize(width availableWidth: CGFloat?) -> NSSize {
        fittingContentSize(width: availableWidth, height: nil)
    }

    func fittingContentSize(width availableWidth: CGFloat?, height: CGFloat?) -> NSSize {
        measurements.size(offering: availableWidth, height: height) { measuredContentSize(width: availableWidth, height: height) }
    }

    private func measuredContentSize(width: CGFloat?, height: CGFloat?) -> NSSize {
        NSSize(GridArithmetic.size(
            of: items, rows: rows, columns: columns, rowSpacing: Double(rowSpacing),
            columnSpacing: Double(columnSpacing), padding: padding, width: width.map(Double.init), height: height.map(Double.init)))
    }

    override func layout() {
        super.layout()

        beginArrangement()
        let places = GridArithmetic.places(
            of: items, rows: rows, columns: columns, rowSpacing: Double(rowSpacing),
            columnSpacing: Double(columnSpacing), padding: padding, in: arrangementBounds.placed,
            direction: direction)
        for (item, place) in zip(items, places) {
            if let place { self.place(item, at: NSRect(placed: place)) }
        }
    }
}

#endif
