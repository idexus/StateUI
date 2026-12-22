// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A scroller's edges and an inset's ground, as the host layer tells them.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
extension UIKitElement {
    func showScrollEdges(_ edges: [RoomSide: ScrollEdge]) {
        guard let scroller = (view as? any UIKitPageScroller)?.scroller else { return }
        let shown = scrollEdges ?? UIKitScrollEdges()
        scrollEdges = shown
        shown.show(RoomSide.allCases.compactMap { side in
            edges[side].map { (side, $0.treatment, element.insetLayers(over: $0).compactMap(\.uiKit.view)) }
        }, on: scroller)
    }

    func showGround(_ ground: InsetGround?) {
        (view as? UIKitZStackView)?.showGround(ground)
    }
}
#endif
