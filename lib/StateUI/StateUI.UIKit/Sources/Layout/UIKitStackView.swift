// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A stack: its children one after another along its axis (`StackArithmetic`).
@MainActor
final class UIKitStackView: UIKitLayoutView {
    var orientation: Orientation {
        didSet { if orientation != oldValue { invalidate() } }
    }

    var spacing = 0.0 {
        didSet { if spacing != oldValue { invalidate() } }
    }

    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidate() } }
    }

    /// Whether the stack stands on one line or wraps, and the room between its lines.
    var lines = StackArithmetic.Lines.one {
        didSet { if lines != oldValue { invalidate() } }
    }

    init(orientation: Orientation) {
        self.orientation = orientation
        super.init()
    }

    private func invalidate() {
        forgetMeasurements()
        setNeedsLayout()
    }

    override func firstBaseline(width: Double?) -> Double? {
        let size = measuredSize(width: width)
        return StackArithmetic.firstBaseline(
            of: items, orientation: orientation, spacing: spacing, lines: lines, padding: padding,
            in: Rect(x: 0, y: 0, width: size.width, height: size.height))
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        StackArithmetic.size(of: items, orientation: orientation, spacing: spacing, lines: lines, padding: padding,
            width: width, height: height)
    }

    override func arrange(in bounds: Rect) {
        let places = StackArithmetic.places(
            of: items, orientation: orientation, spacing: spacing, lines: lines, padding: padding, in: bounds,
            direction: direction)
        for (item, place) in zip(items, places) {
            if let place { self.place(item, at: place) }
        }
    }
}
#endif
