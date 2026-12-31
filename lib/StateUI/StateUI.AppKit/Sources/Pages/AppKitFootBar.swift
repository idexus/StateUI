// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page's bar at its foot in its room - a window's, a sheet's, a sidebar view's pane (`.toolbar(.bottom)`): across the
/// safe area at the room's foot (`FootBarPlace`), on the page while nothing stands under it and on its edge while the
/// page's rows pass there, down to the room's edge.
/// Design: docs/design/host/layout.md#a-bar-at-the-foot
@MainActor
final class AppKitFootBar: NSView {
    /// What the page's rows passing under the bar show it on.
    private let edge = AppKitBarEdgeView(at: .bottom)

    /// The bar's items.
    let toolbar = AppKitBottomToolbar()

    /// Two adjacent bars align even when only one holds a search field.
    weak var neighbor: AppKitFootBar?

    /// The page whose bar it shows.
    private(set) weak var page: MountedElement?

    init() {
        super.init(frame: .zero)
        addSubview(edge)
        addSubview(toolbar)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitFootBar is made in code")
    }

    override var isFlipped: Bool { true }

    /// Shows `page`'s bar at its foot in place of what it showed; nothing for none.
    func show(_ page: MountedElement?) {
        self.page = page
        toolbar.show(page?.chromeBottomActions ?? ChromeActions(), inSidebar: page?.splitBarPane?.pane == .sidebar)
    }

    /// Whether the bar holds anything.
    var showsAnything: Bool { toolbar.holdsItems }

    /// Where the bar stands at the foot of `safe` in `whole`; nil where it shows nothing.
    func place(safe: Rect, whole: Rect) -> FootBarPlace? {
        guard showsAnything else { return nil }
        let other = neighbor.flatMap { $0.showsAnything ? $0.toolbar.preferredHeight : nil } ?? 0
        return FootBarPlace(height: max(toolbar.preferredHeight, other), safe: safe, whole: whole)
    }

    /// Stands the bar at `place`, its ground across the room's foot; nowhere for no place.
    func stand(at place: FootBarPlace?) {
        guard let place else { return frame = .zero }
        frame = NSRect(placed: place.ground)
        toolbar.frame = NSRect(x: place.bar.x - place.ground.x, y: 0, width: place.bar.width, height: place.bar.height)
        edge.frame = bounds
        showEdge()
    }

    /// Shows the edge the page's bar at its foot shows now.
    func showEdge() {
        edge.showEdge(of: page)
    }
}
#endif
