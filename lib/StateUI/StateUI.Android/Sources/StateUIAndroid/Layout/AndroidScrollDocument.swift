// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a ScrollView's Android scroller moves: its content where the host layer's scroll arithmetic puts it,
/// in a document the scroller makes at least as large as its viewport.
/// Design: docs/design/platforms/android/layout.md#scrolling
@MainActor
final class AndroidScrollDocument: AndroidLayoutView {
    /// The room inside the scroller's own edge, in points.
    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidateMeasurements() } }
    }

    var orientations = Orientations.vertical {
        didSet { if orientations != oldValue { invalidateMeasurements() } }
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        ScrollArithmetic.contentSize(of: items.first, padding: padding, orientations: orientations, width: width, height: height)
    }

    /// Its own size is the document's: never smaller than the viewport, which the scroller saw to.
    override func arrange(in bounds: Rect) {
        guard let item = items.first, item.isShown else { return }

        let arranged = ScrollArithmetic.arrange(
            item, padding: padding, orientations: orientations,
            in: Size(width: bounds.width, height: bounds.height), direction: direction)
        item.view.layout(arranged.place)
    }
}
