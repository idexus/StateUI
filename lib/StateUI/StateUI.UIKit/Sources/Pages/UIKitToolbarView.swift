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
    private var buttonStyle = BarButtonStyle.automatic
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
        guard bar.itemsSaid != said else { return }
        said = bar.itemsSaid
        measuringItems = bar.items(measuring: true)
        naturalWidth = nil
        setItems(styled(bar.items()), animated: false)
        styled(measuringItems)
        invalidateIntrinsicContentSize()
    }

    func wear(buttonStyle: BarButtonStyle) {
        guard buttonStyle != self.buttonStyle else { return }
        self.buttonStyle = buttonStyle
        styled(items ?? [])
        styled(measuringItems)
        naturalWidth = nil
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    @discardableResult
    private func styled(_ items: [UIBarButtonItem]) -> [UIBarButtonItem] {
        let plain = buttonStyle == .plain
        for item in items where item.customView == nil && item.hidesSharedBackground != plain {
            item.hidesSharedBackground = plain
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
        let width = UIView.layoutFittingExpandedSize.width
        let probe = UIToolbar(frame: CGRect(x: 0, y: 0, width: width, height: height))
        probe.isHidden = true
        probe.isUserInteractionEnabled = false
        probe.accessibilityElementsHidden = true
        probe.semanticContentAttribute = .forceLeftToRight
        probe.traitOverrides.layoutDirection = .leftToRight
        window.addSubview(probe)
        defer { probe.removeFromSuperview() }
        probe.setItems(measuringItems + [.flexibleSpace()], animated: false)
        probe.setNeedsLayout()
        probe.layoutIfNeeded()
        let frames = measuringItems.compactMap { $0.frame(in: probe) }.filter { !$0.isEmpty }
        let measured: CGFloat
        if let run = frames.reduce(nil, { (span: CGRect?, item) in span?.union(item) ?? item }) {
            // The run stands at the start. Read its native outer inset there; fixed room at either end
            // belongs to that end alone. Nothing depends on where UIKit places a second arrangement.
            let fixedRoom = { (item: UIBarButtonItem) in
                item.customView == nil && item.image == nil && (item.title ?? "").isEmpty
            }
            let start = measuringItems.prefix(while: fixedRoom).reduce(0) { $0 + $1.width }
            let end = measuringItems.reversed().prefix(while: fixedRoom).reduce(0) { $0 + $1.width }
            measured = (run.maxX + max(0, run.minX - start) + end).rounded(.up)
        } else {
            // Before the window has laid the controls out, another read can obtain their frames.
            return measuringItems.reduce(0) { $0 + $1.width }
        }
        naturalWidth = measured
        measuredTraits = traitCollection
        return measured
    }
}
#endif
