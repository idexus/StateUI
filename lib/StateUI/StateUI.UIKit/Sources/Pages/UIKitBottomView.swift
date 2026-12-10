// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page's bottom view over the page's foot: its view as tall as it lays out across the safe area, on the keyboard
/// while one shows (`BottomViewPlace`); what scrolls under it shows at its edge as UIKit draws the edge it asks for.
/// Design: docs/design/host/layout.md#a-bar-at-the-foot
@MainActor
final class UIKitBottomView: UIKitLayoutView {
    /// Shows `bar` - the visible page's bottom view - in place of what it showed; nil for none.
    func show(_ bar: MountedElement?) {
        setItems(bar?.uiKit.layoutItem.map { [$0] } ?? [])
    }

    /// Where the bar stands at the foot of `safe` in `whole`, measured again - what it shows may have changed its
    /// size; nil where it shows nothing.
    func place(safe: Rect, whole: Rect) -> BottomViewPlace? {
        forgetMeasurements()
        guard let item = items.first, item.isShown else { return nil }
        return BottomViewPlace(height: measuredSize(width: safe.width).height, safe: safe, whole: whole)
    }

    /// Whether the bar comes to stand at `place`: from no height to a height. What its arrival changes in its page
    /// stands at once, outside any animation (`UIKitPageController`); a bar showing nothing arrives nowhere, and one
    /// standing moves with its page.
    /// Design: docs/design/platforms/uikit/pages.md#the-bar-at-the-foot
    func arrives(at place: BottomViewPlace?) -> Bool {
        frame.height == 0 && (place?.bar.height ?? 0) > 0
    }

    /// Lays out `view` and every view in it now, each in turn: one laid out later, inside an animation, would travel.
    static func layOutWhole(_ view: UIView) {
        var laying: [UIView] = [view]
        while let each = laying.popLast() {
            each.layoutIfNeeded()
            laying += each.subviews
        }
    }

    /// Stands the bar at `place` and has `scroller` show `edge` under it; nowhere for no place.
    func stand(at place: BottomViewPlace?, edge: ScrollEdgeTreatment, scroller: UIScrollView?) {
        guard let bar = place?.bar else { return frame = .zero }
        frame = CGRect(x: bar.x, y: bar.y, width: bar.width, height: bar.height)
        let interaction = interactions.compactMap { $0 as? UIScrollEdgeElementContainerInteraction }.first ?? {
            let made = UIScrollEdgeElementContainerInteraction()
            made.edge = .bottom
            addInteraction(made)
            return made
        }()
        if interaction.scrollView !== scroller { interaction.scrollView = scroller }
        scroller?.bottomEdgeEffect.show(edge)
    }

    /// The edge the scroller under the bar shows, read off the scroller: what a test reads.
    var shownEdge: ScrollEdgeTreatment? {
        let scroller = interactions.compactMap { ($0 as? UIScrollEdgeElementContainerInteraction)?.scrollView }.first
        return scroller?.bottomEdgeEffect.shown
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        SingleChildArithmetic.size(of: items.first, width: width, height: height)
    }

    override func arrange(in bounds: Rect) {
        guard let item = items.first else { return }
        place(item, at: SingleChildArithmetic.place(of: item, in: bounds, direction: direction))
    }
}
#endif
