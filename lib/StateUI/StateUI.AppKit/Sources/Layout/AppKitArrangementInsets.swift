// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The insets of the arrangements a room shows, standing in the room itself, under the window's toolbar, which holds
/// every arrangement's bars: a page pushed or a tab chosen moves none of them.
/// Design: docs/design/platforms/appkit/runtime.md#an-arrangements-insets
@MainActor
final class AppKitArrangementInsets {
    private var held: [NSView] = []

    /// Whether `view` is an inset's standing in the room.
    func holds(_ view: NSView) -> Bool { held.contains { $0 === view } }

    /// Stands the insets of `places` in `room` over `page`, those standing there before and no more taken away; the
    /// space they leave the page - `space`, for none.
    func stand(_ places: ArrangementPlaces?, in room: NSView, over page: NSView?, of space: LayoutSpace) -> LayoutSpace {
        let standing = (places?.insets ?? []).compactMap { each in each.inset.appKit.view.map { ($0, each.frame) } }
        for gone in held where gone.superview === room && !standing.contains(where: { $0.0 === gone }) {
            gone.removeFromSuperview()
        }
        // From the innermost, each over the one inside it, whichever came first.
        var below = page
        for (view, frame) in standing.reversed() {
            if view.superview !== room { room.addSubview(view, positioned: .above, relativeTo: below) }
            view.translatesAutoresizingMaskIntoConstraints = true
            view.frame = NSRect(placed: frame)
            below = view
        }
        held = standing.map(\.0)
        return places?.space ?? space
    }
}
#endif
