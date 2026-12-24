// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One child as its AppKit layout places it: its view, and what the layout reads of it.
@MainActor
struct AppKitLayoutChild: LayoutChild {
    let view: NSView

    /// What the layout reads of the child.
    var values = LayoutValues()

    /// Whether the element stands shown; one that does not takes no room.
    var isShown = true

    /// The mounted identity of the element the view presents; 0 for a view no element presents.
    var mount: UInt64 = 0

    /// The element that places the view as its layout animates it; nil for a view no element presents.
    weak var placed: (any PlacedView)?

    /// Brings the view in as it is given its first place; nil for a view that simply appears.
    var enter: ((LayoutEntry) -> Void)?

    /// The layouts its runtime places with, which bind a text's box while its room travels by itself.
    weak var layouts: TravelingLayouts?

    /// How the view is drawn over its frame, for a layout that places it.
    var drawing: AppKitViewDrawing?

    init(view: NSView, values: LayoutValues = LayoutValues()) {
        self.view = view
        self.values = values
    }

    /// A child stating its own size.
    init(view: NSView, width: CGFloat?, height: CGFloat?) {
        self.view = view
        values.width = width.map(Double.init)
        values.height = height.map(Double.init)
    }

    func size(offered width: Double?) -> Size { size(offered: width, height: nil) }

    func size(offered width: Double?, height: Double?) -> Size {
        // A text's box while its room travels by itself grows between the box it stood in and the one it rests in.
        if let bound = layouts?.boundSize(of: mount, offered: values.offer(width)) { return values.sized(bound) }
        return Size(fittingSize(width: width.map { CGFloat($0) }, height: height.map { CGFloat($0) }))
    }

    func firstBaseline(offered width: Double?) -> Double? {
        if let measuring = view as? AppKitBaselineMeasuring {
            return measuring.firstBaseline(width: width.map { CGFloat($0) }).map(Double.init)
        }
        // A control's own, as AppKit reads it; a view AppKit reads none of has no words.
        let offset = view.firstBaselineOffsetFromTop
        return offset > 0 ? Double(offset) : nil
    }

    /// The view's size for the width offered to it, its margin already taken out: measured at the width it takes of
    /// the offer, its stated sizes and bounds applied (`LayoutValues.offer`, `sized`).
    /// Design: docs/design/host/layout.md#a-child-measured
    func fittingSize(width available: CGFloat? = nil, height: CGFloat? = nil) -> NSSize {
        let offer = values.offer(available.map { Double($0) }).map { CGFloat($0) }
        let measured: NSSize
        if let measurable = view as? AppKitWidthConstrainedMeasuring {
            measured = measurable.fittingContentSize(width: offer, height: values.offerHeight(height.map(Double.init)).map { CGFloat($0) })
        } else {
            if let label = view as? NSTextField, let offer, offer.isFinite {
                label.preferredMaxLayoutWidth = offer
            }
            measured = view.fittingSize
        }
        let sized = values.sized(Size(width: Double(measured.width), height: Double(measured.height)))
        return NSSize(width: sized.width, height: sized.height)
    }

    /// Whether a parent would place this item as it places `other`: the same view with the same values, shown alike.
    func arranges(like other: AppKitLayoutChild) -> Bool {
        view === other.view && values == other.values && isShown == other.isShown
    }

    /// Whether two complete arrangements place the same views the same way.
    static func sameArrangement(_ left: [AppKitLayoutChild], _ right: [AppKitLayoutChild]) -> Bool {
        left.count == right.count && zip(left, right).allSatisfy { $0.arranges(like: $1) }
    }

    /// Whether two optional single-child arrangements are the same.
    static func sameArrangement(_ left: AppKitLayoutChild?, _ right: AppKitLayoutChild?) -> Bool {
        switch (left, right) {
        case (nil, nil): true
        case let (left?, right?): left.arranges(like: right)
        default: false
        }
    }
}

#endif
