// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One child as its Android layout places it: its view, and what the layout reads of it.
@MainActor
struct AndroidLayoutChild: LayoutChild {
    /// The child's view.
    let view: AndroidView

    /// What the layout reads of the child.
    var values = LayoutValues()

    /// Whether the child is shown; a hidden child takes no room.
    var isShown = true

    /// The mounted element the view presents, whose place its layout animates; 0 for none.
    var mount: UInt64 = 0

    /// The layouts its runtime places with, which bind a text's box while its room travels by itself.
    weak var layouts: TravelingLayouts?

    /// Brings the view in as it is given its first place; nil for a view that simply appears.
    var enter: ((LayoutEntry) -> Void)?

    /// The view's size for the width offered it, as the host layer measures a child (`LayoutValues.offer`,
    /// `sized`): a stated width, within its room, is the width it is measured at, so words wrap to it.
    func size(offered width: Double?) -> Size { size(offered: width, height: nil) }

    func size(offered width: Double?, height: Double?) -> Size {
        // A text's box while its room travels by itself grows between the box it stood in and the one it rests in.
        if let bound = layouts?.boundSize(of: mount, offered: values.offer(width)) { return values.sized(bound) }
        let widthSpec = values.offer(width).map {
            AndroidViewConstants.spec(
                values.width == nil ? AndroidViewConstants.atMost : AndroidViewConstants.exactly,
                AndroidPixels.size($0, density: view.density))
        } ?? AndroidViewConstants.unspecified
        let offeredHeight = view is AndroidLayoutView ? values.offerHeight(height) : nil
        let heightSpec = offeredHeight.map {
            AndroidViewConstants.spec(
                values.height == nil ? AndroidViewConstants.atMost : AndroidViewConstants.exactly,
                AndroidPixels.size($0, density: view.density))
        } ?? AndroidViewConstants.unspecified
        let measured = view.measure(width: widthSpec, height: heightSpec)
        return values.sized(
            Size(width: Double(measured.width) / view.density, height: Double(measured.height) / view.density))
    }

    /// How far below its top its first line of words rests at the width offered it: a layout's by its arithmetic, a
    /// view's as Android reads it once measured there; nil for a view with none.
    /// Design: docs/design/host/layout.md#a-first-baseline
    func firstBaseline(offered width: Double?) -> Double? {
        if let layout = view as? AndroidLayoutView { return layout.firstBaseline(width: values.offer(width)) }
        _ = size(offered: width)
        let baseline = Java.callInt(view.reference, JavaAPI.getBaseline)
        return baseline >= 0 ? Double(baseline) / view.density : nil
    }

    /// Whether a parent would place this item as it places `other`.
    func arranges(like other: AndroidLayoutChild) -> Bool {
        view === other.view && values == other.values && isShown == other.isShown
    }
}
