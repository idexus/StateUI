// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
extension NSView {
    /// Forgets the measurement of this view and of every ancestor whose size
    /// can follow it, and asks each of them to lay out again.
    ///
    /// The climb goes over the native views a container keeps inside itself -
    /// a scroller's clip view, a tab view - and stops below a room, or at the
    /// window's content; a room lays itself again for its bar at the foot and its
    /// arrangements' insets, the children it measures. A change that cannot alter a size never calls this,
    /// so nothing beside it moves.
    func invalidateMeasurements() {
        var current: NSView? = self

        while let view = current {
            (view as? AppKitMeasurementCaching)?.measurements.invalidate()
            view.needsLayout = true

            guard view !== view.window?.contentView, let above = view.superview else { break }
            if above is AppKitRoom {
                if view is AppKitFootBar || (above as? AppKitBarredRoom)?.insets.holds(view) == true {
                    above.needsLayout = true
                }
                break
            }

            // What the parent reads when it measures this view; a room does
            // not measure its child, so the view below one keeps its answer.
            view.invalidateIntrinsicContentSize()
            current = above
        }
    }
}
#endif
