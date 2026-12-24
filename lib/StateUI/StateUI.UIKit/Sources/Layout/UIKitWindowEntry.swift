// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit

/// Whether a scroller came into its window in this turn: UIKit makes the blur at its edges in the layout that follows,
/// inside its own slide or push, and it would grow there from nothing.
/// Design: docs/design/platforms/uikit/layout.md#an-inset-arriving
@MainActor
final class UIKitWindowEntry {
    private var isNew = false

    /// The scroller stands in `window` now, or in none.
    func moved(to window: UIWindow?) {
        isNew = window != nil
        guard isNew else { return }
        Task { [weak self] in self?.isNew = false }
    }

    /// The scroller was laid out, UIKit placing its blur with it: while the scroller is new in its window the blur stands
    /// there at once, its own layers laid with it. The layout itself is UIKit's: a collection first laid out outside the
    /// animation loses its place and comes to stand at its end.
    func laid(_ scroller: UIScrollView) {
        guard isNew else { return }
        let edges = scroller.subviews.filter { !($0 is UICollectionReusableView || $0 is UIKitScrollDocument) }
        UIView.performWithoutAnimation { edges.forEach { $0.layoutIfNeeded() } }
        edges.forEach { Self.stand($0.layer) }
    }

    /// Takes the travel UIKit gave `layer`, and all it holds, away.
    private static func stand(_ layer: CALayer) {
        for key in layer.animationKeys() ?? [] where key.hasPrefix("position") || key.hasPrefix("bounds") {
            layer.removeAnimation(forKey: key)
        }
        layer.sublayers?.forEach(stand)
    }
}

/// UIKit's scroll view, its edges standing from the first frame of the window it comes into.
@MainActor
final class UIKitEnteringScroller: UIScrollView {
    private let entry = UIKitWindowEntry()

    override func didMoveToWindow() {
        super.didMoveToWindow()
        entry.moved(to: window)
    }

    override func layoutSublayers(of layer: CALayer) {
        super.layoutSublayers(of: layer)
        entry.laid(self)
    }
}

/// UIKit's collection, its edges standing from the first frame of the window it comes into.
@MainActor
final class UIKitEnteringCollection: UICollectionView {
    /// Runs once the collection laid out what it shows.
    var laidOut: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        laidOut?()
    }

    private let entry = UIKitWindowEntry()

    override func didMoveToWindow() {
        super.didMoveToWindow()
        entry.moved(to: window)
    }

    override func layoutSublayers(of layer: CALayer) {
        super.layoutSublayers(of: layer)
        entry.laid(self)
    }
}
#endif
