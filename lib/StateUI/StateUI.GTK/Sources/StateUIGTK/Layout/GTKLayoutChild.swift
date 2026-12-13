// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One child as its GTK layout places it: its view, and what the layout reads of it.
@MainActor
struct GTKLayoutChild: LayoutChild {
    let view: GTKView

    /// What the layout reads of the child.
    var values = LayoutValues()

    /// Whether the child is shown; a hidden child takes no room.
    var isShown = true

    /// The mounted element whose place its layout animates; 0 for none.
    var mount: UInt64 = 0

    /// Brings the view in as it is given its first place; nil for a view that simply appears.
    var enter: ((LayoutEntry) -> Void)?

    /// The layouts its runtime places with, which bind a text's box while its room travels by itself.
    weak var layouts: TravelingLayouts?

    /// The view's size for the width offered it, margin taken out (`LayoutValues.offer`, `sized`).
    func size(offered width: Double?) -> Size { size(offered: width, height: nil) }

    func size(offered width: Double?, height: Double?) -> Size {
        // A text's box while its room travels by itself grows between the box it stood in and the one it rests in.
        if let bound = layouts?.boundSize(of: mount, offered: values.offer(width)) { return values.sized(bound) }
        // A view holding new words back is measured at their size.
        if let held = view.heldWords { return held }
        return values.sized(view.measure(width: values.offer(width), height: values.offerHeight(height)))
    }

    /// Design: docs/design/host/layout.md#a-first-baseline
    func firstBaseline(offered width: Double?) -> Double? {
        view.firstBaseline(width: values.offer(width))
    }

    /// Whether a parent would place this item as it places `other`.
    func arranges(like other: GTKLayoutChild) -> Bool {
        view === other.view && values == other.values && isShown == other.isShown
    }
}
