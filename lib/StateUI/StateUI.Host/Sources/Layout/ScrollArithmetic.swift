// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A scroller's arithmetic: its content's size, and the document the content stands in.
/// Design: docs/design/host/layout.md#scrolling
@_spi(Host) public enum ScrollArithmetic {
    /// The content's natural size for the width offered; a scroller along its width offers none. `padding` is the
    /// author's alone: a size counting what the scroller keeps clear would keep what it once stood under.
    @MainActor
    public static func contentSize<Child: LayoutChild>(
        of item: Child?, padding: Insets, orientations: Orientations, width offered: Double?, height: Double? = nil
    ) -> Size {
        guard let item else { return .zero }

        let values = item.values
        let (across, down) = insets(values.margin, padding)
        let constrained = fitsWidth(orientations) ? offered.map { max(0, $0 - across) } : nil
        let natural = item.size(offered: constrained,
            height: orientations.contains(.vertical) ? nil : height.map { max(0, $0 - down) })
        let width = values.horizontal == 3 && values.width == nil ? (constrained ?? natural.width) : natural.width

        return Size(width: max(0, width + across), height: max(0, natural.height + down))
    }

    /// The document's size in `viewport`, never smaller than it, and where the child stands in it laid out in
    /// `direction`.
    @MainActor
    public static func arrange<Child: LayoutChild>(
        _ item: Child, padding: Insets, orientations: Orientations, in viewport: Size,
        direction: LayoutDirection
    ) -> (document: Size, place: Rect) {
        let values = item.values
        let margin = values.margin
        let (across, down) = insets(margin, padding)
        let natural = item.size(offered: fitsWidth(orientations) ? max(0, viewport.width - across) : nil,
            height: orientations.contains(.vertical) ? nil : max(0, viewport.height - down))
        let document = Size(
            width: orientations.contains(.horizontal)
                ? max(viewport.width, natural.width + across) : viewport.width,
            height: orientations.contains(.vertical)
                ? max(viewport.height, natural.height + down) : viewport.height)
        let room = Rect(
            x: padding.start + margin.start,
            y: padding.top + margin.top,
            width: max(0, document.width - across),
            height: max(0, document.height - down))
        let width = ExtentArithmetic.of(
            option: values.horizontal, stated: values.width, natural: natural.width,
            available: room.width, minimum: values.minimumWidth, maximum: values.maximumWidth)
        let height = ExtentArithmetic.of(
            option: values.vertical, stated: values.height, natural: natural.height,
            available: room.height, minimum: values.minimumHeight, maximum: values.maximumHeight)

        let place = Rect(
            x: ExtentArithmetic.start(option: values.horizontal, extent: width, start: room.x, available: room.width),
            y: ExtentArithmetic.start(option: values.vertical, extent: height, start: room.y, available: room.height),
            width: max(0, width),
            height: max(0, height))
        return (document, direction.places(place, in: Rect(x: 0, y: 0, width: document.width, height: document.height)))
    }

    /// The room a scroller keeping `clearance` clear lays its content in: its `bounds` less the clearance on every side.
    /// Content shorter than that rests clear with nothing to scroll; longer, it passes under the clearance as it moves.
    /// Design: docs/design/host/layout.md#scrolling
    public static func viewport(_ bounds: Size, keeping clearance: Clearance) -> Size {
        Size(width: max(0, bounds.width - clearance.left - clearance.right),
             height: max(0, bounds.height - clearance.top - clearance.bottom))
    }

    /// Where a scroller standing at `offset` of `reach` stands moved by `delta` along its way: within its reach, one pulled past
    /// its start left as far as it was pulled.
    /// Design: docs/design/host/items.md#the-visible-rows
    public static func moved(_ offset: Point, by delta: Double, across: Bool, reach: Point) -> Point {
        let (now, last) = across ? (offset.x, reach.x) : (offset.y, reach.y)
        let there = RangeArithmetic.clamped(now + delta, lower: min(0, now), upper: max(0, last))
        return across ? Point(x: there, y: offset.y) : Point(x: offset.x, y: there)
    }

    /// Whether the content is held to the scroller's width: it scrolls only down, or not at all.
    private static func fitsWidth(_ orientations: Orientations) -> Bool {
        !orientations.contains(.horizontal)
    }

    /// The room the padding and the child's margin take, across and down.
    private static func insets(_ margin: Insets, _ padding: Insets) -> (across: Double, down: Double) {
        (padding.start + padding.end + margin.start + margin.end,
         padding.top + padding.bottom + margin.top + margin.bottom)
    }
}
