// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The content a switch or a check box stands where its words stand, beside its mark, in the host layer's row.
/// Design: docs/design/host/layout.md#a-toggles-content
@MainActor
final class AppKitToggleContent {
    /// The layout the content stands in.
    let layout = AppKitSingleChildView()
    private let form: ToggleForm
    private let gap: CGFloat

    init(form: ToggleForm, gap: CGFloat) {
        self.form = form
        self.gap = gap
    }

    /// The row's size beside a mark of `mark`, `width` wide where one is offered.
    func size(mark: NSSize, width: CGFloat?) -> NSSize {
        let markSize = Size(width: mark.width, height: mark.height)
        let offered = ToggleContentRow.contentWidth(offered: width.map(Double.init), mark: markSize, gap: gap)
        let content = layout.fittingContentSize(width: offered.map { CGFloat($0) })
        return NSSize(ToggleContentRow.size(
            content: Size(width: content.width, height: content.height), mark: markSize, gap: gap))
    }

    /// Stands the content in `bounds` beside a mark of `mark`, read right to left where `rightToLeft`; answers where
    /// the mark stands.
    func place(in bounds: NSRect, mark: NSSize, rightToLeft: Bool) -> NSRect {
        let placed = ToggleContentRow.place(
            in: bounds.placed, form: form, mark: Size(width: mark.width, height: mark.height), gap: gap,
            direction: rightToLeft ? .rightToLeft : .leftToRight)
        layout.frame = NSRect(placed: placed.content)
        return NSRect(placed: placed.mark)
    }

    /// Whether `view` stands in the content.
    func holds(_ view: NSView) -> Bool {
        view === layout || view.isDescendant(of: layout)
    }
}
#endif
