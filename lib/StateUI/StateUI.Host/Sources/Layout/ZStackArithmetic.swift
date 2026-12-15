// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A ZStack's arithmetic: each shown child in its area - the room within the padding, or the rectangle it
/// names - standing there by its own alignments, as one child stands in its room.
/// Design: docs/design/host/layout.md#layers
@_spi(Host) public enum ZStackArithmetic {
    /// The room the children and the padding take for the width offered: as much as the child that needs the most, at
    /// its natural size - but for a placement layout's (`placementLayout`) the padding and the size its program says
    /// (`program`), nought where it says none: its children's sizes are no size of its own.
    /// Design: docs/design/host/layout.md#a-placement-layout
    @MainActor
    public static func size<Child: LayoutChild>(
        of items: [Child], padding: Insets, width offered: Double?, height offeredHeight: Double? = nil, placementLayout: Bool = false,
        program: (@MainActor (_ width: Double?) -> Size?)? = nil
    ) -> Size {
        let inner = offered.map { max(0, $0 - padding.start - padding.end) }
        guard !placementLayout else {
            let own = program?(inner) ?? .zero
            return Size(
                width: padding.start + padding.end + own.width, height: padding.top + padding.bottom + own.height)
        }

        let innerHeight = offeredHeight.map { max(0, $0 - padding.top - padding.bottom) }
        var width = 0.0
        var height = 0.0

        for item in items where item.isShown {
            let needs = room(for: item, width: inner, height: innerHeight)
            width = max(width, needs.width)
            height = max(height, needs.height)
        }

        return Size(width: padding.start + padding.end + width, height: padding.top + padding.bottom + height)
    }

    /// Where each child stands in `room`, within `padding`, in order; nil for a hidden one. Right to left,
    /// turned about the room's middle.
    @MainActor
    public static func places<Child: LayoutChild>(
        of items: [Child], in room: Rect, padding: Insets, direction: LayoutDirection
    ) -> [Rect?] {
        let content = room.inset(padding)
        return items.map { item in
            guard item.isShown else { return nil }
            let area = rectangle(of: item.values.area, in: content)
            let place = SingleChildArithmetic.place(of: item, in: area, direction: .leftToRight)
            return direction.places(place, in: room)
        }
    }

    /// The rectangle an area names in `content`; the whole of it where the child names none.
    private static func rectangle(of area: Area?, in content: Rect) -> Rect {
        switch area {
        case .absolute(let area)?:
            return Rect(
                x: content.x + area.x, y: content.y + area.y, width: max(0, area.width), height: max(0, area.height))
        case .proportional(let area)?:
            return Rect(
                x: content.x + area.x * content.width, y: content.y + area.y * content.height,
                width: max(0, area.width * content.width), height: max(0, area.height * content.height))
        case nil:
            return content
        }
    }

    /// The room one child needs at its natural size: where its area ends, or as much as leaves its share
    /// of the room enough for it.
    @MainActor
    private static func room<Child: LayoutChild>(for item: Child, width offered: Double?, height offeredHeight: Double?) -> Size {
        let margin = item.values.margin
        switch item.values.area {
        case .absolute(let area)?:
            return Size(width: max(0, area.x + area.width), height: max(0, area.y + area.height))
        case .proportional(let area)?:
            let (width, height) = (area.width, area.height)
            let natural = item.size(offered: offered.map { max(0, $0 * width - margin.start - margin.end) },
                height: offeredHeight.map { max(0, $0 * height - margin.top - margin.bottom) })
            return Size(
                width: width > 0 ? (natural.width + margin.start + margin.end) / width : 0,
                height: height > 0 ? (natural.height + margin.top + margin.bottom) / height : 0)
        case nil:
            let natural = item.size(offered: offered.map { max(0, $0 - margin.start - margin.end) },
                height: offeredHeight.map { max(0, $0 - margin.top - margin.bottom) })
            return Size(
                width: natural.width + margin.start + margin.end,
                height: natural.height + margin.top + margin.bottom)
        }
    }
}
