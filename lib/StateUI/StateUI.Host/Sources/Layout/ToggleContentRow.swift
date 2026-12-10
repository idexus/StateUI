// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A toggle holding content: the content beside its switch or its box, standing where its words do - a switch at the
/// row's end and the content in the rest from its start, a box at the start and the content after it, the start and
/// the end as the row reads. The same on every host that lays the row out itself.
/// Design: docs/design/host/layout.md#a-toggles-content
@_spi(Host) public enum ToggleContentRow {
    /// The width the content is offered of `width`: what the mark and the gap leave; nil where none is offered.
    public static func contentWidth(offered width: Double?, mark: Size, gap: Double) -> Double? {
        width.map { max(0, $0 - mark.width - gap) }
    }

    /// The row's size: the content's, the gap and the mark's side by side, as tall as the taller.
    public static func size(content: Size, mark: Size, gap: Double) -> Size {
        Size(width: content.width + gap + mark.width, height: max(content.height, mark.height))
    }

    /// Where the mark of a toggle of `form` and its content stand in `bounds`: the mark in the middle of the row's
    /// height, the content the rest of the row, read in `direction`.
    public static func place(
        in bounds: Rect, form: ToggleForm, mark: Size, gap: Double, direction: LayoutDirection
    ) -> (mark: Rect, content: Rect) {
        let markLeads = form == .checkbox
        let markOnTheLeft = markLeads != (direction == .rightToLeft)
        let room = max(0, bounds.width - mark.width - gap)
        let markRect = Rect(
            x: markOnTheLeft ? bounds.x : bounds.x + bounds.width - mark.width,
            y: bounds.y + (bounds.height - mark.height) / 2, width: mark.width, height: mark.height)
        let content = Rect(
            x: markOnTheLeft ? bounds.x + bounds.width - room : bounds.x, y: bounds.y, width: room,
            height: bounds.height)
        return (markRect, content)
    }
}
