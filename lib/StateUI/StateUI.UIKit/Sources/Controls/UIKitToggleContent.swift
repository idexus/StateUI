// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The content a switch or a check box stands where its words stand, beside its mark, in the host layer's row.
/// Design: docs/design/host/layout.md#a-toggles-content
@MainActor
final class UIKitToggleContent {
    /// The layout the content stands in.
    let layout = UIKitSingleChildView()
    private let form: ToggleForm
    private let gap: CGFloat

    init(form: ToggleForm, gap: CGFloat) {
        self.form = form
        self.gap = gap
    }

    /// Stands `item` in it, laid out in `direction`.
    func setItem(_ item: UIKitLayoutChild?, direction: LayoutDirection) {
        layout.direction = direction
        layout.setItems(item.map { [$0] } ?? [])
    }

    /// The row's size beside a mark of `mark`, `width` wide where one is offered.
    func size(mark: CGSize, width: CGFloat?) -> CGSize {
        let markSize = Size(width: mark.width, height: mark.height)
        let offered = ToggleContentRow.contentWidth(offered: width.map(Double.init), mark: markSize, gap: gap)
        let row = ToggleContentRow.size(content: layout.measuredSize(width: offered), mark: markSize, gap: gap)
        return CGSize(width: row.width, height: row.height)
    }

    /// Stands the content in `bounds` beside a mark of `mark`, read right to left where `rightToLeft`; answers where
    /// the mark stands.
    func place(in bounds: CGRect, mark: CGSize, rightToLeft: Bool) -> CGRect {
        let placed = ToggleContentRow.place(
            in: Rect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: bounds.height), form: form,
            mark: Size(width: mark.width, height: mark.height), gap: gap,
            direction: rightToLeft ? .rightToLeft : .leftToRight)
        let content = placed.content
        layout.frame = CGRect(x: content.x, y: content.y, width: content.width, height: content.height)
        return CGRect(x: placed.mark.x, y: placed.mark.y, width: placed.mark.width, height: placed.mark.height)
    }
}
#endif
