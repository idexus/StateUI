// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A deterministic frame-based stack shared by horizontal and vertical stacks.
@MainActor
final class AppKitStackView: AppKitTravelingLayout, AppKitWidthConstrainedMeasuring, AppKitBaselineMeasuring,
    AppKitMeasurementCaching {
    var orientation: Orientation {
        didSet { if orientation != oldValue { invalidateMeasurements() } }
    }
    let measurements = MeasurementCache()
    var spacing: CGFloat = 0 {
        didSet { if spacing != oldValue { invalidateMeasurements() } }
    }
    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidateMeasurements() } }
    }
    /// Whether the stack stands on one line or wraps, and the room between its lines.
    var lines = StackArithmetic.Lines.one {
        didSet { if lines != oldValue { invalidateMeasurements() } }
    }
    private(set) var items: [AppKitLayoutChild] = []
    private(set) var arrangementCountForTesting = 0

    init(orientation: Orientation) {
        self.orientation = orientation
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitStackView is created in code")
    }

    override var isFlipped: Bool { true }

    func setItems(_ items: [AppKitLayoutChild]) {
        setItems(items, presenting: items.map(\.view))
    }

    /// Takes `items` to measure and place, and `views` - theirs, and those of children kept as they leave - as its
    /// subviews in that order: a view no item names stands where it stood.
    /// Design: docs/design/platforms/appkit/views.md#a-view-kept-as-it-leaves
    func setItems(_ items: [AppKitLayoutChild], presenting views: [NSView]) {
        arrangementCountForTesting += 1
        presented = views
        let same = AppKitLayoutChild.sameArrangement(self.items, items)
        if !same { self.items = items }
        orderChildren()
        if !same { invalidateMeasurements() }
    }

    /// A stack draws its children in the tree's order, a child a shared entry carries last.
    override func orderChildren() {
        standInDrawingOrder(of: items, placedBy: [])
    }

    override var intrinsicContentSize: NSSize {
        fittingContentSize(width: nil)
    }

    func fittingContentSize(width availableWidth: CGFloat?) -> NSSize {
        fittingContentSize(width: availableWidth, height: nil)
    }

    func fittingContentSize(width availableWidth: CGFloat?, height: CGFloat?) -> NSSize {
        measurements.size(offering: availableWidth, height: height) {
            measuredContentSize(width: availableWidth, height: height)
        }
    }

    /// Measures each visible child once for the width this stack offers it.
    private func measuredContentSize(width availableWidth: CGFloat?, height: CGFloat?) -> NSSize {
        NSSize(StackArithmetic.size(
            of: items, orientation: orientation, spacing: Double(spacing), lines: lines, padding: padding,
            width: availableWidth.map(Double.init), height: height.map(Double.init)))
    }

    func firstBaseline(width: CGFloat?) -> CGFloat? {
        let size = fittingContentSize(width: width)
        return StackArithmetic.firstBaseline(
            of: items, orientation: orientation, spacing: Double(spacing), lines: lines, padding: padding,
            in: Rect(x: 0, y: 0, width: Double(size.width), height: Double(size.height))).map { CGFloat($0) }
    }

    override func layout() {
        super.layout()

        beginArrangement()
        let places = StackArithmetic.places(
            of: items, orientation: orientation, spacing: Double(spacing), lines: lines, padding: padding,
            in: arrangementBounds.placed,
            direction: direction)
        for (item, place) in zip(items, places) {
            if let place { self.place(item, at: NSRect(placed: place)) }
        }
    }
}

#endif
