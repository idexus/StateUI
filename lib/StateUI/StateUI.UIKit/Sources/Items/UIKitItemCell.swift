// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a cell of an ItemsView holds: one entry's subtree, placed by the layer's arithmetic, and the size it asks
/// for across the cell's fixed side.
/// Design: docs/design/platforms/uikit/items.md#a-cell
@MainActor
final class UIKitItemHolder: ItemHolder {
    /// The identity held, where the cell holds one.
    private(set) var identity: String?

    /// The entry whose subtree the cell shows, where it shows one.
    private(set) weak var shown: MountedElement?

    /// Whether the cell is as tall as the list, and asks for its width - in a row.
    var across = false

    private let itemView = UIKitSingleChildView()
    weak var collection: ItemHolders?

    var needsItemLayout: Bool { itemView.window != nil && (itemView.layer.needsLayout() || asksAnotherSize) }

    /// A cell UIKit makes ahead of the list's sight stands hidden, at whatever place and size it was made with, until it shows.
    var standsInItsList: Bool { cell?.isHidden == false }

    /// The cell, which UIKit measures again when told its size may have changed.
    private weak var cell: UIView?

    /// Told as the cell says its size may have changed, which UIKit may let fall (`UIKitItemsView.sayAgain`).
    var said: (() -> Void)?

    init(in content: UIView, of cell: UIView) {
        self.cell = cell
        itemView.laidOut = { [weak self] in self?.collection?.viewportMoved() }
        itemView.frame = content.bounds
        itemView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        content.addSubview(itemView)
    }

    /// Holds the entry of `identity`: its subtree where it is built, and nothing until it is.
    func hold(_ identity: String, _ item: MountedElement?) -> Bool {
        self.identity = identity
        shown = item
        guard itemView.setItems(item?.uiKit.layoutItem.map { [$0] } ?? []) else { return false }
        if item != nil { forget() }
        return true
    }

    /// Lets the entry go: its view leaves the cell.
    func letGo() {
        identity = nil
        shown = nil
        itemView.setItems([])
    }

    /// The entry's size would change: UIKit measures the cell again (its self-sizing invalidation).
    /// Design: docs/design/platforms/uikit/items.md#a-cell
    func forget() {
        // The entry is the cell's to measure: what its own view kept goes too.
        (shown?.uiKit.view as? UIKitLayoutView)?.forgetMeasurements()
        itemView.forgetMeasurements()
        itemView.setNeedsLayout()
        cell?.invalidateIntrinsicContentSize()
        said?()
    }

    /// Says once more that the cell's size changed, where the cell stands at another than its entry asks for.
    func sayAgain() {
        if asksAnotherSize { cell?.invalidateIntrinsicContentSize() }
    }

    /// Whether the cell stands at another size than its entry asks for.
    private var asksAnotherSize: Bool {
        guard let cell, shown != nil, !itemView.items.isEmpty else { return false }
        return abs(extent(in: cell.bounds.size) - (across ? cell.bounds.width : cell.bounds.height)) > 0.5
    }

    /// How far the entry reaches along the list in a cell of `size`: a point at least, as no cell stands at none.
    private func extent(in size: CGSize) -> CGFloat {
        max(1, across ? itemView.measuredSize(width: nil).width : itemView.measuredSize(width: size.width).height)
    }

    /// The size the entry asks for in `attributes`: its height at the cell's width, or its width at the cell's
    /// height in a row. A cell whose entry is still on its way keeps the size UIKit estimated: a size measured of
    /// nothing would fold its whole row away.
    func fitting(_ attributes: UICollectionViewLayoutAttributes) -> UICollectionViewLayoutAttributes {
        guard shown != nil, !itemView.items.isEmpty, let fitted = attributes.copy() as? UICollectionViewLayoutAttributes else {
            return attributes
        }
        if across {
            fitted.size.width = extent(in: attributes.size)
        } else {
            fitted.size.height = extent(in: attributes.size)
        }
        return fitted
    }
}

/// A cell of an ItemsView, holding one item - UIKit's own list cell: the user's selection and touch in the
/// platform's accent over the page, and at rest the page through it.
/// Design: docs/design/platforms/uikit/items.md#a-cell
@MainActor
final class UIKitItemCell: UICollectionViewListCell {
    private(set) lazy var holder = UIKitItemHolder(in: contentView, of: self)

    override init(frame: CGRect) {
        super.init(frame: frame)
    }

    override func updateConfiguration(using state: UICellConfigurationState) {
        var background = UIBackgroundConfiguration.listCell().updated(for: state)
        if state.isSelected || state.isHighlighted {
            background.backgroundColor = tintColor.withAlphaComponent(SelectionHighlight.opacity)
        } else if !state.isFocused {
            background.backgroundColor = .clear
        }
        backgroundConfiguration = background
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        setNeedsUpdateConfiguration()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitItemCell is made in code")
    }

    override func preferredLayoutAttributesFitting(
        _ attributes: UICollectionViewLayoutAttributes
    ) -> UICollectionViewLayoutAttributes {
        holder.fitting(attributes)
    }
}

/// A header or a footer of an ItemsView or of one of its groups.
@MainActor
final class UIKitItemSupplement: UICollectionReusableView {
    private(set) lazy var holder = UIKitItemHolder(in: self, of: self)

    override func preferredLayoutAttributesFitting(
        _ attributes: UICollectionViewLayoutAttributes
    ) -> UICollectionViewLayoutAttributes {
        holder.fitting(attributes)
    }
}
#endif
