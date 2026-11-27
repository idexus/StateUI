// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A VStack or an HStack: the host layer's stack arithmetic over a `StateUIViewGroup`.
@MainActor
final class AndroidStackView: AndroidTravelingLayout {
    /// The axis the stack runs along.
    let orientation: Orientation

    /// The room between two children, in points.
    var spacing = 0.0 {
        didSet { if spacing != oldValue { invalidateMeasurements() } }
    }

    /// The room inside the stack's own edge, in points.
    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidateMeasurements() } }
    }

    /// Whether a row stands on one line or wraps, and the room between its lines.
    var lines = StackArithmetic.Lines.one {
        didSet { if lines != oldValue { invalidateMeasurements() } }
    }

    init(orientation: Orientation) {
        self.orientation = orientation
        super.init()
    }

    override func firstBaseline(width: Double?) -> Double? {
        let size = measurements.size(offering: width) { contentSize(width: width) }
        return StackArithmetic.firstBaseline(
            of: items, orientation: orientation, spacing: spacing, lines: lines, padding: padding,
            in: Rect(x: 0, y: 0, width: size.width, height: size.height))
    }

    override func contentSize(width: Double?) -> LayoutSize {
        StackArithmetic.size(of: items, orientation: orientation, spacing: spacing, lines: lines, padding: padding,
            width: width)
    }

    override func arrange(in bounds: Rect) {
        beginArrangement(width: bounds.width, height: bounds.height)
        let places = StackArithmetic.places(
            of: items, orientation: orientation, spacing: spacing, lines: lines, padding: padding, in: bounds,
            direction: direction)
        for (item, place) in zip(items, places) {
            if let place { self.place(item, at: place) }
        }
    }
}
