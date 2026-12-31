// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One child as a layout's arithmetic takes it: its view, what the tree says of its place, and whether it shows.
@MainActor
struct UIKitLayoutChild: LayoutChild {
    let view: UIView

    var values = LayoutValues()

    var isShown = true

    /// The mounted element the view is, which a traveling place follows.
    var mount: UInt64 = 0

    /// The element that stands the view where it is placed; nil where the layout sets its frame itself.
    weak var placed: (any PlacedView)?

    /// How the view is drawn over its place, which a placing layout adds its own drawing to.
    weak var drawing: UIKitViewDrawing?

    var enter: ((LayoutEntry) -> Void)?

    /// The layouts its runtime places with, which bind a text's box while its room travels by itself.
    weak var layouts: TravelingLayouts?

    init(view: UIView, values: LayoutValues = LayoutValues(), isShown: Bool = true) {
        self.view = view
        self.values = values
        self.isShown = isShown
    }

    /// The view's size offered `width`, as the tree's values bound it: a layout's by its arithmetic, a control's
    /// as UIKit fits it.
    func size(offered width: Double?) -> Size { size(offered: width, height: nil) }

    func size(offered width: Double?, height: Double?) -> Size {
        let offer = values.offer(width)
        // A text's box while its room travels by itself grows between the box it stood in and the one it rests in.
        if let bound = layouts?.boundSize(of: mount, offered: offer) { return values.sized(bound) }
        if let layout = view as? UIKitLayoutView { return values.sized(layout.measuredSize(width: offer, height: values.offerHeight(height))) }
        let fitted = view.sizeThatFits(CGSize(width: offer ?? .greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
        return values.sized(Size(width: fitted.width, height: fitted.height))
    }

    func firstBaseline(offered width: Double?) -> Double? {
        if let layout = view as? UIKitLayoutView { return layout.firstBaseline(width: values.offer(width)) }
        return (view as? UIKitTextView)?.firstBaseline
    }

    func arranges(like other: UIKitLayoutChild) -> Bool {
        view === other.view && values == other.values && isShown == other.isShown
    }
}
#endif
