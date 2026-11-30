// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The arithmetic of a container with one child - a page, a pane: the child within its room.
/// Design: docs/design/host/layout.md#one-child
@_spi(Host) public enum SingleChildArithmetic {
    /// The room the child takes for the width offered, with its margin; none without a shown child.
    @MainActor
    public static func size<Child: LayoutChild>(of item: Child?, width offered: Double?, height: Double? = nil) -> Size {
        guard let item, item.isShown else { return Size(width: 0, height: 0) }

        let margin = item.values.margin
        let size = item.size(offered: offered.map { max(0, $0 - margin.start - margin.end) },
            height: height.map { max(0, $0 - margin.top - margin.bottom) })
        return Size(
            width: margin.start + margin.end + size.width, height: margin.top + margin.bottom + size.height)
    }

    /// Where the child stands in `room`; right to left, turned about the room's middle.
    @MainActor
    public static func place<Child: LayoutChild>(of item: Child, in room: Rect, direction: LayoutDirection) -> Rect {
        direction.places(leftToRight(of: item, in: room), in: room)
    }

    /// The place as a layout written left to right has it.
    @MainActor
    private static func leftToRight<Child: LayoutChild>(of item: Child, in content: Rect) -> Rect {
        let values = item.values
        let margin = values.margin
        let availableWidth = max(0, content.width - margin.start - margin.end)
        let availableHeight = max(0, content.height - margin.top - margin.bottom)
        let natural = placesByNaturalSize(values) ? item.size(offered: availableWidth, height: availableHeight) : .zero
        let width = ExtentArithmetic.of(
            option: values.horizontal, stated: values.width, natural: natural.width,
            available: availableWidth, minimum: values.minimumWidth, maximum: values.maximumWidth)
        let height = ExtentArithmetic.of(
            option: values.vertical, stated: values.height, natural: natural.height,
            available: availableHeight, minimum: values.minimumHeight, maximum: values.maximumHeight)

        return Rect(
            x: ExtentArithmetic.start(option: values.horizontal, extent: width, start: content.x + margin.start,
                available: availableWidth),
            y: ExtentArithmetic.start(option: values.vertical, extent: height, start: content.y + margin.top,
                available: availableHeight),
            width: width,
            height: height)
    }

    /// Whether the child's natural size places it: on an axis it does not fill and states no size for.
    private static func placesByNaturalSize(_ values: LayoutValues) -> Bool {
        (values.horizontal != 3 && values.width == nil) || (values.vertical != 3 && values.height == nil)
    }
}
