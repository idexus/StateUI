// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a ScrollView's scroller moves: its content where the host layer's scroll arithmetic puts it, in a document
/// at least as large as the viewport.
/// Design: docs/design/platforms/uikit/layout.md#scrolling
@MainActor
final class UIKitScrollDocument: UIKitLayoutView {
    /// The room inside the scroller's own edge.
    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidate() } }
    }

    var orientations = Orientations.vertical {
        didSet { if orientations != oldValue { invalidate() } }
    }

    private func invalidate() {
        forgetMeasurements()
        setNeedsLayout()
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        ScrollArithmetic.contentSize(of: items.first, padding: padding, orientations: orientations, width: width, height: height)
    }

    /// The document's size in `viewport`.
    func documentSize(in viewport: Size) -> Size {
        guard let item = items.first, item.isShown else { return viewport }
        return ScrollArithmetic.arrange(
            item, padding: padding, orientations: orientations, in: viewport, direction: direction).document
    }

    override func arrange(in bounds: Rect) {
        guard let item = items.first, item.isShown else { return }
        let arranged = ScrollArithmetic.arrange(
            item, padding: padding, orientations: orientations, in: Size(width: bounds.width, height: bounds.height),
            direction: direction)
        place(item, at: arranged.place)
    }
}
#endif
