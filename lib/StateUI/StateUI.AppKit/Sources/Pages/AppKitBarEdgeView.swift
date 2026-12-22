// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The band under a room's bar, showing the edge the host layer tells the page (`barEdges`): a blur in the page's hue,
/// a line along it where the edge is hard - AppKit's toolbar offering no style for it, and macOS drawing one itself
/// only over a sidebar, where the automatic edge stays its own.
/// Design: docs/design/host/layout.md#a-bar-at-the-top
@MainActor
final class AppKitBarEdgeView: NSView {
    /// The side of the room the bar stands at.
    let side: RoomSide
    private let ground = AppKitInsetGround()

    /// Whether macOS draws its own automatic edge under the bar over this room - a sidebar's toolbar's.
    var macOSDrawsItsEdge = false

    init(at side: RoomSide) {
        self.side = side
        super.init(frame: .zero)
        isHidden = true
        for view in [ground.blur, ground.line] { addSubview(view) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitBarEdgeView is made in code")
    }

    override var isFlipped: Bool { true }

    /// A click on the band goes on to the page under it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Shows the edge `page`'s bar at this side shows, over the whole of the band; none where an arrangement's inset
    /// stands between the window's toolbar and the page.
    func showEdge(of page: MountedElement?) {
        let apart = side == .top && page?.standsPastAnArrangementsInset(at: .top) == true
        let edge = (apart ? nil : page)?.barEdges[side].flatMap { macOSDrawsItsEdge && $0.treatment == .automatic ? nil : $0 }
        isHidden = edge == nil
        ground.show(edge?.ground(over: bounds.placed, at: side, hue: page?.pageHue), in: window)
    }
}
#endif
