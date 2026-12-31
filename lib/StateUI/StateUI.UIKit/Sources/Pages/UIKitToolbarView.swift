// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A toolbar standing in content: a `UIToolbar` of its own, holding the items a page's foot is made of, laid out
/// where its layout puts it and wearing the bar's look it is given.
/// Design: docs/design/platforms/uikit/pages.md#a-toolbar-standing-in-content
@MainActor
final class UIKitToolbarView: UIToolbar {
    /// What its items last said: they are made again only where they say something else.
    private var said: [[UIKitToolbarAction.Said]]?
    private var measuringItems: [UIBarButtonItem] = []
    private var itemLook = BarItemLook.automatic
    private var naturalWidth: CGFloat?
    private var measuredTraits: UITraitCollection?

    /// The material it stands on, and the color of what stands on it; nothing said leaves UIKit's own.
    private(set) var material = HostMaterial(nil)
    private(set) var foreground: UIColor?

    /// The bar is read in its element's direction: its items stand in views of the bar's own, which take the
    /// direction from the bar's traits, never from its semantic content.
    /// Design: docs/design/platforms/uikit/pages.md#a-toolbar-standing-in-content
    override var semanticContentAttribute: UISemanticContentAttribute {
        didSet {
            traitOverrides.layoutDirection = semanticContentAttribute == .forceRightToLeft ? .rightToLeft : .leftToRight
        }
    }

    /// Shows `bar`'s items, made by the builder the foot's bar is made by.
    func show(_ bar: UIKitBottomToolbar) {
        bar.readySearch(on: self)
        guard bar.itemsSaid != said else { return }
        said = bar.itemsSaid
        let shown = styled(bar.items())
        // One set of items is measured, for the bar and for the room its search is given.
        let search = shown.lazy.compactMap { $0.customView as? UIKitBarSearchHolder }.first
        measuringItems = search?.measuring ?? styled(bar.items(measuring: true))
        naturalWidth = nil
        setItems(shown, animated: false)
        invalidateIntrinsicContentSize()
        // The room its search is given is the other items' to leave.
        setNeedsLayout()
    }

    /// UIKit keeps a button holding a view of its own once its bar is gone, unless the bar laid out without it: each lets
    /// its view go with the bar.
    /// Design: docs/design/platforms/uikit/pages.md#a-toolbar-standing-in-content
    isolated deinit {
        for item in items ?? [] where item.customView != nil { item.customView = nil }
    }

    func wear(itemLook: BarItemLook) {
        guard itemLook != self.itemLook else { return }
        self.itemLook = itemLook
        styled(items ?? [])
        styled(measuringItems)
        naturalWidth = nil
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    @discardableResult
    private func styled(_ items: [UIBarButtonItem]) -> [UIBarButtonItem] {
        let plain = itemLook == .plain
        for item in items {
            if let search = item.customView as? UIKitBarSearchHolder {
                search.standsPlain = plain
            } else if item.customView == nil, item.hidesSharedBackground != plain {
                item.hidesSharedBackground = plain
            }
        }
        return items
    }

    /// Wears a bar's look: the material it stands on, and the color of what stands on it - UIKit's own where nil.
    func wear(material: HostMaterial, foreground: UIColor?) {
        (self.material, self.foreground) = (material, foreground)
        tintColor = foreground
        dress()
    }

    /// The material is painted at the bar's own size: a gradient is a picture as large as the bar.
    override func layoutSubviews() {
        items?.lazy.compactMap { $0.customView as? UIKitBarSearchHolder }.first?.fit(in: self, window: window)
        super.layoutSubviews()
        if painted != bounds.size { dress() }
    }

    /// The size its material was last painted at.
    private var painted = CGSize.zero

    /// Stands the bar on its material, at its size.
    private func dress() {
        painted = bounds.size
        let appearance = UIToolbarAppearance()
        appearance.stand(on: material, size: bounds.size)
        (standardAppearance, compactAppearance, scrollEdgeAppearance) = (appearance, appearance, appearance)
    }

    /// What it asks of a layout (`ToolbarRoom`): the width offered by UIKit's own height for a bar, what UIKit fits
    /// it in where none is offered. Holding nothing it is hidden by the host layer's rule, and asked nothing.
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let offered = size.width.isFinite && size.width < .greatestFiniteMagnitude ? Double(size.width) : nil
        let own = super.sizeThatFits(size)
        let natural = Size(width: offered ?? Double(widthOfItems(height: own.height)), height: Double(own.height))
        let asked = ToolbarRoom.size(offered: offered, natural: natural)
        return CGSize(width: asked.width, height: asked.height)
    }

    /// A toolbar lays its items out only in a window. An unbounded read measures their public
    /// popover anchor frames in a packed run, with flexible space taking no room of its own.
    /// Design: docs/design/platforms/uikit/pages.md#a-toolbar-standing-in-content
    private func widthOfItems(height: CGFloat) -> CGFloat {
        if let naturalWidth, measuredTraits == traitCollection { return naturalWidth }
        guard !measuringItems.isEmpty, let window else { return 0 }
        guard let measured = Self.width(of: measuringItems, height: height, in: window) else {
            // Before the window has laid the controls out, another read can obtain their frames.
            return measuringItems.reduce(0) { $0 + $1.width }
        }
        naturalWidth = measured
        measuredTraits = traitCollection
        return measured
    }

    /// How wide UIKit stands `items` on a toolbar `height` tall in `window`, its outer insets included; nil before the
    /// window has laid the controls out.
    static func width(of items: [UIBarButtonItem], height: CGFloat, in window: UIWindow) -> CGFloat? {
        let probe = UIToolbar(frame: CGRect(x: 0, y: 0, width: UIView.layoutFittingExpandedSize.width, height: height))
        probe.isHidden = true
        probe.isUserInteractionEnabled = false
        probe.accessibilityElementsHidden = true
        probe.semanticContentAttribute = .forceLeftToRight
        probe.traitOverrides.layoutDirection = .leftToRight
        window.addSubview(probe)
        defer { probe.removeFromSuperview() }
        probe.setItems(items + [.flexibleSpace()], animated: false)
        probe.setNeedsLayout()
        probe.layoutIfNeeded()
        let frames = items.compactMap { $0.frame(in: probe) }.filter { !$0.isEmpty }
        guard let run = frames.reduce(nil, { (span: CGRect?, item) in span?.union(item) ?? item }) else { return nil }
        // The run stands at the start. Read its native outer inset there; fixed room at either end
        // belongs to that end alone. Nothing depends on where UIKit places a second arrangement.
        let fixedRoom = { (item: UIBarButtonItem) in
            item.customView == nil && item.image == nil && (item.title ?? "").isEmpty
        }
        let start = items.prefix(while: fixedRoom).reduce(0) { $0 + $1.width }
        let end = items.reversed().prefix(while: fixedRoom).reduce(0) { $0 + $1.width }
        return (run.maxX + max(0, run.minX - start) + end).rounded(.up)
    }
}
#endif
