// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a cell of an ItemsView holds: one entry's subtree, placed by the layer's arithmetic, and the size it asks
/// for across the cell's fixed side.
/// Design: docs/design/platforms/appkit/items.md#a-cell
@MainActor
final class AppKitItemHolder: ItemHolder {
    /// The identity held, where the cell holds one.
    private(set) var identity: String?

    /// The entry whose subtree the cell shows, where it shows one.
    private(set) weak var shown: MountedElement?

    /// Whether the cell is as tall as the list, and asks for its width - in a row.
    var across = false

    /// Whether the cell is taking an entry: what that asks of the list's measure, the cell's own measure answers.
    private(set) var taking = false

    private let itemView = AppKitSingleChildView()

    init(in content: NSView) {
        itemView.frame = content.bounds
        itemView.autoresizingMask = [.width, .height]
        content.addSubview(itemView)
    }

    func hold(_ identity: String, _ item: MountedElement?) -> Bool {
        self.identity = identity
        taking = true
        defer { taking = false }
        shown = item
        return itemView.setItem(item?.appKit.layoutItem)
    }

    func letGo() {
        identity = nil
        shown = nil
        itemView.setItem(nil)
    }

    /// Whether the entry asks for another size than the cell stands at `size` - the side its layout measures.
    func asksAnotherSize(than size: NSSize) -> Bool {
        guard shown != nil, itemView.item != nil else { return false }
        return abs(extent(in: size) - (across ? size.width : size.height)) > 0.5
    }

    /// How far the entry reaches along the list in a cell of `size`: a point at least, as no cell stands at none - a
    /// hidden item's neither.
    private func extent(in size: NSSize) -> CGFloat {
        max(1, across ? itemView.fittingContentSize(width: nil).width : itemView.fittingContentSize(width: size.width).height)
    }

    /// The size the entry asks for in `attributes`: its height at the cell's width, or its width at the cell's
    /// height in a row. A cell whose entry is still on its way keeps the size AppKit estimated: a size measured of
    /// nothing would fold its whole row away.
    func fitting(_ attributes: NSCollectionViewLayoutAttributes) -> NSCollectionViewLayoutAttributes {
        guard shown != nil, itemView.item != nil, let fitted = attributes.copy() as? NSCollectionViewLayoutAttributes
        else { return attributes }
        if across {
            fitted.size.width = extent(in: attributes.size)
        } else {
            fitted.size.height = extent(in: attributes.size)
        }
        return fitted
    }
}

/// A view an entry stands in: one changing size inside it tells the list - never while the view takes an entry, which
/// the layout measures anyway.
@MainActor
class AppKitItemStandingView: NSView {
    var resized: (() -> Void)?

    /// What holds the entry standing here; nil before the first.
    var held: AppKitItemHolder? { nil }

    override var isFlipped: Bool { true }

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        if held?.taking != true { resized?() }
    }
}

/// The view of an item's cell.
@MainActor
final class AppKitItemCellView: AppKitItemStandingView {
    weak var holder: AppKitItemHolder?

    override var held: AppKitItemHolder? { holder }

    /// Whether the cell's item is selected.
    var selected = false {
        didSet { if selected != oldValue { needsDisplay = true } }
    }

    /// What the cell lays over the page: the platform's accent as the highlight of a selected item
    /// (`SelectionHighlight`) where its item is selected; nothing at rest.
    var fill: NSColor? {
        selected ? NSColor.controlAccentColor.withAlphaComponent(SelectionHighlight.opacity) : nil
    }

    /// The whole of the view under a transform, which AppKit leaves out of what it takes for visible.
    override var visibleRect: NSRect { drawnRect(visible: super.visibleRect) }

    override func draw(_ dirtyRect: NSRect) {
        guard let fill else { return }
        fill.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
    }
}

/// A cell of an ItemsView, holding one item.
@MainActor
final class AppKitItemCell: NSCollectionViewItem {
    private(set) lazy var holder = AppKitItemHolder(in: view)

    override func loadView() {
        view = AppKitItemCellView()
    }

    override var isSelected: Bool {
        didSet { (view as? AppKitItemCellView)?.selected = isSelected }
    }

    override func preferredLayoutAttributesFitting(
        _ attributes: NSCollectionViewLayoutAttributes
    ) -> NSCollectionViewLayoutAttributes {
        holder.fitting(attributes)
    }
}

/// A header or a footer of an ItemsView or of one of its sections.
@MainActor
final class AppKitItemSupplement: AppKitItemStandingView, NSCollectionViewElement {
    private(set) lazy var holder = AppKitItemHolder(in: self)

    override var held: AppKitItemHolder? { holder }

    func preferredLayoutAttributesFitting(
        _ attributes: NSCollectionViewLayoutAttributes
    ) -> NSCollectionViewLayoutAttributes {
        holder.fitting(attributes)
    }
}
#endif
