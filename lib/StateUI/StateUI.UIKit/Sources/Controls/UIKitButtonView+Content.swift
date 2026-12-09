// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A button holding content stands it in one layout inside its padding, in place of its words and picture, and is
/// as large as the two ask.
/// Design: docs/design/platforms/uikit/controls.md#a-buttons-content
extension UIKitButtonView {
    /// Stands `item` as the button's content, laid out in `direction`; nil stands none.
    func setContent(_ item: UIKitLayoutChild?, direction: LayoutDirection) {
        guard let contentLayout else { return }
        contentLayout.direction = direction
        contentLayout.setItems(item.map { [$0] } ?? [])
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    /// Forgets what its content measured: something in it changed.
    func forgetContentMeasurements() {
        guard let contentLayout else { return }
        contentLayout.forgetMeasurements()
        invalidateIntrinsicContentSize()
    }

    /// The size the button's content and the room round it ask, `width` wide where one is offered; nil for a button
    /// of words.
    func contentSize(width: CGFloat?) -> CGSize? {
        guard let contentLayout else { return nil }
        let room = contentRoom
        let (across, down) = (room.leading + room.trailing, room.top + room.bottom)
        let content = contentLayout.measuredSize(width: width.map { max(0, Double($0 - across)) }, height: nil)
        return CGSize(width: content.width + across, height: content.height + down)
    }

    /// Stands the content inside the button's padding, clear of its arrow.
    func placeContent() {
        guard let contentLayout else { return }
        let room = contentRoom
        let leftToRight = effectiveUserInterfaceLayoutDirection != .rightToLeft
        let insets = UIEdgeInsets(
            top: room.top, left: leftToRight ? room.leading : room.trailing, bottom: room.bottom,
            right: leftToRight ? room.trailing : room.leading)
        contentLayout.frame = bounds.inset(by: insets)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let width = size.width.isFinite && size.width < .greatestFiniteMagnitude ? size.width : nil
        return contentSize(width: width) ?? super.sizeThatFits(size)
    }

    override var intrinsicContentSize: CGSize {
        contentSize(width: nil) ?? super.intrinsicContentSize
    }
}
#endif
