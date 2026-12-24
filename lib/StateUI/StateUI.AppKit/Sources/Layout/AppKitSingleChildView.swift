// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A one-child native container used by pages and content-bearing controls.
@MainActor
class AppKitSingleChildView: AppKitPanelView, AppKitWidthConstrainedMeasuring,
    AppKitMeasurementCaching, AppKitDirectedLayout {
    let measurements = MeasurementCache()
    var direction = LayoutDirection.leftToRight {
        didSet { if direction != oldValue { needsLayout = true } }
    }

    private(set) var item: AppKitLayoutChild?

    override var isFlipped: Bool { true }

    /// Holds `item` where it is another than the one held; answers whether it was.
    @discardableResult
    func setItem(_ item: AppKitLayoutChild?) -> Bool {
        guard !AppKitLayoutChild.sameArrangement(self.item, item) else { return false }

        replaceSubviews(with: item.map { [$0.view] } ?? [])
        self.item = item
        invalidateMeasurements()
        return true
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

    private func measuredContentSize(width availableWidth: CGFloat?, height: CGFloat?) -> NSSize {
        NSSize(SingleChildArithmetic.size(of: item, width: availableWidth.map(Double.init), height: height.map(Double.init)))
    }

    override func layout() {
        super.layout()
        guard let item, item.isShown else { return }

        item.view.frame = NSRect(placed: SingleChildArithmetic.place(of: item, in: childRoom, direction: direction))
    }

    /// The room the child stands in: the whole view.
    var childRoom: Rect { bounds.placed }
}

#endif
