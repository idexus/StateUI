// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension MountedElement {
    /// Where the scroller `content` is, or holds alone, stands with `content` at `start`: each view on the way to it
    /// places its child as its own arithmetic does - a ZStack and a scope by its area and alignment, a stack along its
    /// axis, a deeper chain where its own bands leave its content - measured (`measure`) as its holder measures; any
    /// other stands it in what its padding leaves, its margins clear, filling the rest - and of that, what shows: what
    /// stands in `room`, the chain's, and in each view on the way that clips what it holds. Nothing covers it past
    /// them; a scroller that shows nothing is empty. `start` itself where `content` holds no scroller alone.
    /// Design: docs/design/host/layout.md#an-inset-chain
    @MainActor
    static func viewport(
        from content: MountedElement, at start: Rect, within room: Rect,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> Rect {
        let walk = content.scrollerWalk
        guard walk.last?.isScroller == true else { return start }
        var (shown, frame, index) = (room, start, 0)
        while index + 1 < walk.count {
            let (holder, child) = (walk[index], walk[index + 1])
            if holder.bool(.clipsContent) == true { shown = shown.intersection(frame) }
            // A deeper chain stands its content where its own bands leave it, and the walk goes on from there.
            if holder.type == .safeAreaInset {
                let path = InsetPath(from: holder)
                let space = LayoutSpace(whole: frame, safe: frame, ground: frame)
                if let content = path.content, let at = walk.firstIndex(where: { $0 === content }), at > index,
                   let placed = holder.insetPlacement(path, in: space, measure: measure).content {
                    (frame, index) = (placed, at)
                    continue
                }
            }
            index += 1
            if let placed = place(child, by: holder, in: frame, measure: measure) {
                frame = placed
                continue
            }
            guard !holder.wrapsContent else { continue }
            let (padding, direction) = (holder.insets(.padding), holder.layoutDirection)
            let inside = padding.sides(in: direction), margin = child.layoutValues.margin.sides(in: direction)
            let (left, top) = (inside.left + margin.left, inside.top + margin.top)
            frame = Rect(
                x: frame.x + left, y: frame.y + top,
                width: max(0, frame.width - left - inside.right - margin.right),
                height: max(0, frame.height - top - inside.bottom - margin.bottom))
        }
        return frame.intersection(shown)
    }

    /// Where `holder` stands `child` in `frame` by its own arithmetic - a ZStack by the child's area and alignment, a
    /// scope as the ZStack it is, a stack along its axis and on its lines, a grid in its cell, a layout program where
    /// it last stood it - measured (`measure`) as the holder measures; nil for any other holder.
    /// Design: docs/design/host/layout.md#an-inset-chain
    @MainActor
    static func place(
        _ child: MountedElement, by holder: MountedElement, in frame: Rect,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> Rect? {
        withoutActuallyEscaping(measure) { measure in
            let item = MeasuredChild(values: child.layoutValues, isShown: true) { measure(child, $0, $1) }
            let (padding, direction) = (holder.insets(.padding), holder.layoutDirection)
            switch holder.type {
            case .zStack:
                return ZStackArithmetic.places(of: [item], in: frame, padding: padding, direction: direction).first
                    .flatMap { $0 } ?? frame
            case .stack:
                let values = ElementValues<StackContract>(changed: [], reading: { holder.value($0) })
                return StackArithmetic.places(
                    of: [item], orientation: values[StackContract.orientation] ?? .vertical,
                    spacing: values[StackElementContract.spacing] ?? 0, lines: StackArithmetic.Lines(values),
                    padding: padding, in: frame, direction: direction
                ).first.flatMap { $0 } ?? frame
            case .grid:
                let values = ElementValues<GridContract>(changed: [], reading: { holder.value($0) })
                return GridArithmetic.places(
                    of: [item], rows: values[GridContract.rows] ?? Thresholds([]), columns: values[GridContract.columns] ?? Thresholds([]),
                    rowSpacing: values[GridContract.rowSpacing] ?? 0,
                    columnSpacing: values[GridContract.columnSpacing] ?? 0,
                    padding: padding, in: frame, direction: direction
                ).first.flatMap { $0 } ?? frame
            case .layout:
                guard let run = holder.placements, let index = holder.programPlacedChildren.firstIndex(of: child.mount),
                      run.places.indices.contains(index)
                else { return nil }
                let room = Rect(x: 0, y: 0, width: frame.width, height: frame.height)
                let place = run.direction.places(run.writtenPlace(of: index), in: room)
                return Rect(x: frame.x + place.x, y: frame.y + place.y, width: place.width, height: place.height)
            default:
                return nil
            }
        }
    }

    /// Has each chain reading its scroller's window through this view lay out again, and a room of none count what covers
    /// it again, this view standing, or holding what it holds, otherwise - a layout program moving it, a clip turned, a
    /// bound margin - though nothing of the chain's or the room's own size turned.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func windowTurned() {
        if let room = enclosingRoom, room.roomChainHead == nil, let measure = room.roomMeasure,
           room.scrollerWalk.contains(where: { $0 === self }), room.pageScroller != nil {
            room.keepsScrollerClear(measure: measure)
        }
        var each = parent
        while let element = each {
            if element.type == .safeAreaInset, element.insetChainHead === element,
               InsetPath(from: element).content?.scrollerWalk.contains(where: { $0 === self }) == true {
                element.native.layOutAgain()
            }
            each = element.parent
        }
    }
}
