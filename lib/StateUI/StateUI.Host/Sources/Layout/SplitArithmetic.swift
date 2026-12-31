// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Measures and places an ordered split in the coordinate system of its viewport.
@_spi(Host) public enum SplitArithmetic {
    /// The room occupied by all visible panes, measuring words at the width of their assigned slot.
    @MainActor
    public static func size<Child: LayoutChild>(
        of items: [Child], ids: [ElementID], lengths: [GridLength], orientation: Orientation, divider: Double,
        sizing: SplitSizing, padding: Insets, width: Double?, height: Double? = nil
    ) -> Size {
        var measuring = sizing
        let width = width.flatMap { $0.isFinite ? max(0, $0 - padding.start - padding.end) : nil }
        let height = height.flatMap { $0.isFinite ? max(0, $0 - padding.top - padding.bottom) : nil }
        let horizontal = orientation == .horizontal
        let allocation = allocate(items, ids, lengths, orientation, divider, &measuring, width, height)
        var cross = 0.0, visible = 0
        for item in items where item.isShown {
            let length = allocation.lengths[visible]
            let measured = SingleChildArithmetic.size(of: item, width: horizontal ? length : width, height: horizontal ? height : length)
            cross = max(cross, horizontal ? measured.height : measured.width)
            visible += 1
        }
        return Size(width: (horizontal ? allocation.extent : cross) + padding.start + padding.end,
                    height: (horizontal ? cross : allocation.extent) + padding.top + padding.bottom)
    }

    /// Pane slots, the children aligned inside them and divider frames in physical coordinates.
    @MainActor
    public static func places<Child: LayoutChild>(
        of items: [Child], ids: [ElementID], lengths: [GridLength], orientation: Orientation, divider: Double,
        sizing: inout SplitSizing, padding: Insets, in bounds: Rect, direction: LayoutDirection
    ) -> SplitPlacement {
        let room = bounds.inset(padding)
        let allocation = allocate(items, ids, lengths, orientation, divider, &sizing, room.width, room.height)
        let horizontal = orientation == .horizontal
        let crossMinimum = items.lazy.filter(\.isShown).map { item in
            let v = item.values, margin = v.margin
            return horizontal ? (v.minimumHeight ?? 0) + margin.top + margin.bottom
                : (v.minimumWidth ?? 0) + margin.start + margin.end
        }.max() ?? 0
        let canvas = Rect(x: bounds.x, y: bounds.y,
            width: max(bounds.width, (horizontal ? allocation.extent : crossMinimum) + padding.start + padding.end),
            height: max(bounds.height, (horizontal ? crossMinimum : allocation.extent) + padding.top + padding.bottom))
        let content = canvas.inset(padding)
        func frame(_ offset: Double, _ length: Double) -> Rect {
            horizontal ? Rect(x: content.x + offset, y: content.y, width: length, height: content.height)
                : Rect(x: content.x, y: content.y + offset, width: content.width, height: length)
        }
        var children = [Rect?](repeating: nil, count: items.count)
        var slots = children
        var visible = 0
        for (i, item) in items.enumerated() where item.isShown {
            let slot = frame(allocation.origins[visible], allocation.lengths[visible])
            let v = item.values, margin = v.margin
            let local = Rect(x: slot.x, y: slot.y,
                width: max(slot.width, (v.minimumWidth ?? 0) + margin.start + margin.end),
                height: max(slot.height, (v.minimumHeight ?? 0) + margin.top + margin.bottom))
            let child = SingleChildArithmetic.place(of: item, in: local, direction: .leftToRight)
            slots[i] = direction.places(slot, in: canvas)
            children[i] = direction.places(child, in: canvas)
            visible += 1
        }
        let gap = max(0, GeometryArithmetic.distance(divider))
        let dividers = allocation.dividerOrigins.map { direction.places(frame($0, gap), in: canvas) }
        return SplitPlacement(allocation: allocation, children: children, slots: slots, dividers: dividers,
                              extent: Size(width: canvas.width, height: canvas.height))
    }

    @MainActor
    private static func allocate<Child: LayoutChild>(
        _ items: [Child], _ ids: [ElementID], _ lengths: [GridLength], _ orientation: Orientation,
        _ divider: Double, _ sizing: inout SplitSizing, _ width: Double?, _ height: Double?
    ) -> SplitAllocation {
        precondition(items.count == ids.count && items.count == lengths.count)
        let horizontal = orientation == .horizontal
        let available = horizontal ? width : height
        let slots = items.indices.map { i in
            let item = items[i], v = item.values, margin = v.margin
            let margins = horizontal ? margin.start + margin.end : margin.top + margin.bottom
            let measured = item.isShown && (available == nil || lengths[i] == .automatic)
                ? SingleChildArithmetic.size(of: item, width: horizontal ? nil : width, height: horizontal ? height : nil)
                : .zero
            return SplitSlot(id: ids[i], length: lengths[i],
                minimum: (horizontal ? v.minimumWidth ?? 0 : v.minimumHeight ?? 0) + margins,
                maximum: (horizontal ? v.maximumWidth : v.maximumHeight).map { $0 + margins },
                ideal: horizontal ? measured.width : measured.height, isVisible: item.isShown)
        }
        return sizing.allocation(slots, orientation: orientation, available: available, divider: divider)
    }
}
