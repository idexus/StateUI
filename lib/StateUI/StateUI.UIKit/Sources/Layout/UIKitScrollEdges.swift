// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a scroller's edges hang on the insets standing over them: UIKit draws an edge itself, under every view an
/// interaction names as standing over it.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@MainActor
final class UIKitScrollEdges {
    /// One edge as UIKit shows it: its side, how rows passing it show, and the insets' views over it.
    typealias Edge = (side: RoomSide, treatment: ScrollEdgeTreatment, layers: [UIView])

    private var hung: [UIScrollEdgeElementContainerInteraction] = []

    /// Has `scroller` show `edges`, taking what it hung off a view that stands over none of them any more.
    func show(_ edges: [Edge], on scroller: UIScrollView) {
        for edge in edges { Self.effect(of: scroller, at: edge.side).show(edge.treatment) }
        let wanted = edges.flatMap { edge in edge.layers.map { (view: $0, edge: Self.edge(edge.side)) } }
        hung.removeAll { each in
            guard !wanted.contains(where: { $0.view === each.view && $0.edge == each.edge }) else { return false }
            let layer = each.view
            layer?.removeInteraction(each)
            (layer as? UIKitZStackView)?.drawGround()
            return true
        }
        for want in wanted where !hung.contains(where: { $0.view === want.view }) {
            let interaction = UIScrollEdgeElementContainerInteraction()
            interaction.edge = want.edge
            interaction.scrollView = scroller
            want.view.addInteraction(interaction)
            hung.append(interaction)
            (want.view as? UIKitZStackView)?.drawGround()
        }
    }

    /// The edge UIKit draws under `view`, a scroller passing under it; nil where none does.
    static func shown(under view: UIView) -> ScrollEdgeTreatment? {
        for case let named as UIScrollEdgeElementContainerInteraction in view.interactions {
            guard let scroller = named.scrollView,
                  let side = RoomSide.allCases.first(where: { edge($0) == named.edge }) else { continue }
            return effect(of: scroller, at: side).shown
        }
        return nil
    }

    private static func effect(of scroller: UIScrollView, at side: RoomSide) -> UIScrollEdgeEffect {
        switch side {
        case .top: scroller.topEdgeEffect
        case .left: scroller.leftEdgeEffect
        case .bottom: scroller.bottomEdgeEffect
        case .right: scroller.rightEdgeEffect
        }
    }

    private static func edge(_ side: RoomSide) -> UIRectEdge {
        switch side {
        case .top: .top
        case .left: .left
        case .bottom: .bottom
        case .right: .right
        }
    }
}
#endif
