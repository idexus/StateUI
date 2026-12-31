// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A stack's arithmetic: its shown children one after another along one axis.
/// Design: docs/design/host/layout.md#stacks
@_spi(Host) public enum StackArithmetic {
    /// How a row stands its children: on one line, or broken onto as many lines as its room needs.
    /// Design: docs/design/host/layout.md#a-row-that-wraps
    public enum Lines: Equatable, Sendable {
        /// One line, however long.
        case one

        /// Each line as many children as its room takes, at least one, the lines `spacing` apart, each standing
        /// across the row where `alignment` says.
        case wrapped(spacing: Double? = nil, alignment: TextAlignment = .start)

        /// How the stack wraps and aligns lines, inheriting its spacing where no line spacing is supplied.
        @MainActor
        public init(_ values: ElementValues<StackContract>) {
            self = values[StackElementContract.wraps] == true
                ? .wrapped(spacing: values[StackElementContract.lineSpacing],
                           alignment: values[StackElementContract.lineAlignment] ?? .start)
                : .one
        }

        /// The gap between adjacent lines at the stack's current item spacing.
        public func spacing(inheriting spacing: Double) -> Double {
            guard case .wrapped(let override, _) = self else { return 0 }
            return override ?? spacing
        }
    }

    /// The room a stack's shown children take, each measured once for the width offered - a row's words at the width
    /// it would give them in that room, so it is as tall as they stand there.
    @MainActor
    public static func size<Child: LayoutChild>(
        of items: [Child], orientation: Orientation, spacing: Double, lines: Lines = .one, padding: Insets,
        width offered: Double?, height: Double? = nil
    ) -> Size {
        let visible = items.filter(\.isShown)
        if orientation == .vertical, case .wrapped = lines, let height, height.isFinite {
            let columns = WrappedColumns(
                visible, width: offered.map { max(0, $0 - padding.start - padding.end) },
                height: max(0, height - padding.top - padding.bottom), spacing: spacing)
            let size = columns.size(lineSpacing: lines.spacing(inheriting: spacing))
            return Size(width: padding.start + size.width + padding.end, height: padding.top + size.height + padding.bottom)
        }
        if orientation == .horizontal, case .wrapped = lines, let offered, offered.isFinite {
            let room = max(0, offered - padding.start - padding.end)
            let sizes = broken(visible, spacing: spacing, room: room).map { line in
                size(of: line.map { visible[$0] }, orientation: .horizontal, spacing: spacing, padding: Insets(0),
                    width: room)
            }
            return Size(
                width: padding.start + padding.end + (sizes.map(\.width).max() ?? 0),
                height: padding.top + padding.bottom + sizes.reduce(0) { $0 + $1.height }
                    + lines.spacing(inheriting: spacing) * Double(max(sizes.count - 1, 0)))
        }
        let gaps = spacing * Double(max(visible.count - 1, 0))
        var along = 0.0
        var across = 0.0

        switch orientation {
        case .vertical:
            let childWidth = offered.map { max(0, $0 - padding.start - padding.end) }
            for item in visible {
                let margin = item.values.margin
                let size = item.size(offered: childWidth.map { max(0, $0 - margin.start - margin.end) })
                along += (item.values.askedLength(along: .vertical) ?? size.height) + margin.top + margin.bottom
                across = max(across, size.width + margin.start + margin.end)
            }
            return Size(
                width: padding.start + padding.end + across,
                height: padding.top + padding.bottom + gaps + along)

        case .horizontal:
            let cross = height.map { max(0, $0 - padding.top - padding.bottom) }
            var naturals: [Size?] = visible.map { item in
                let margin = item.values.margin
                return item.size(offered: nil, height: cross.map { max(0, $0 - margin.top - margin.bottom) })
            }
            for (item, natural) in zip(visible, naturals) {
                let asked = item.values.askedLength(along: .horizontal) ?? natural?.width ?? 0
                along += asked + item.values.margin.start + item.values.margin.end
            }
            if let offered {
                let room = max(0, offered - padding.start - padding.end)
                naturals = wrapped(visible, naturals, rowWidths(of: visible, naturals: naturals, spacing: spacing, room: room), height: cross)
            }
            // The children on a first baseline take what stands above the line and what below it.
            var (above, below) = (0.0, 0.0)
            for (item, size) in zip(visible, naturals) {
                let margin = item.values.margin
                guard item.values.vertical == Self.firstBaseline, let size else {
                    across = max(across, (size?.height ?? 0) + margin.top + margin.bottom)
                    continue
                }
                let baseline = item.firstBaseline(offered: size.width) ?? size.height
                above = max(above, margin.top + baseline)
                below = max(below, size.height - baseline + margin.bottom)
            }
            across = max(across, above + below)
            return Size(
                width: padding.start + padding.end + gaps + along,
                height: padding.top + padding.bottom + across)
        }
    }

    /// Where each child stands in `bounds`, in order; nil for a hidden one. Right to left, the places
    /// are turned about the middle of `bounds`.
    @MainActor
    public static func places<Child: LayoutChild>(
        of items: [Child], orientation: Orientation, spacing: Double, lines: Lines = .one, padding: Insets,
        in bounds: Rect,
        direction: LayoutDirection
    ) -> [Rect?] {
        leftToRight(of: items, orientation: orientation, spacing: spacing, lines: lines, padding: padding, in: bounds)
            .map { $0.map { direction.places($0, in: bounds) } }
    }

    /// The places as a layout written left to right has them - a wrapped row's line by line, each line in its own
    /// room across the content, as tall as its children stand on it.
    /// Design: docs/design/host/layout.md#a-row-that-wraps
    @MainActor
    private static func leftToRight<Child: LayoutChild>(
        of items: [Child], orientation: Orientation, spacing: Double, lines: Lines, padding: Insets, in bounds: Rect
    ) -> [Rect?] {
        guard case .wrapped(_, let alignment) = lines else {
            return oneLine(of: items, orientation: orientation, spacing: spacing, padding: padding, in: bounds)
        }
        let content = bounds.inset(padding)
        let lineSpacing = lines.spacing(inheriting: spacing)
        if orientation == .vertical {
            let columns = WrappedColumns(items, width: content.width, height: content.height, spacing: spacing)
            return columns.places(in: content, spacing: spacing, lineSpacing: lineSpacing, alignment: alignment)
        }
        var places = [Rect?](repeating: nil, count: items.count)
        var y = content.y
        for line in broken(items, spacing: spacing, room: content.width) {
            let children = line.map { items[$0] }
            let height = size(of: children, orientation: .horizontal, spacing: spacing, padding: Insets(0),
                width: content.width)
                .height
            let room = Rect(x: content.x, y: y, width: content.width, height: height)
            let placed = oneLine(of: children, orientation: .horizontal, spacing: spacing, padding: Insets(0), in: room)
            // A line shorter than the row stands where its alignment says; one a growing child fills leaves nothing.
            let end = zip(children, placed).compactMap { child, place in
                place.map { $0.x + $0.width + child.values.margin.end }
            }.max() ?? content.x
            let left = max(0, content.x + content.width - end)
            let shift = alignment == .center ? left / 2 : alignment == .end ? left : 0
            for (index, place) in zip(line, placed) {
                places[index] = place.map { Rect(x: $0.x + shift, y: $0.y, width: $0.width, height: $0.height) }
            }
            y += height + lineSpacing
        }
        return places
    }

    /// The places on one line as a layout written left to right has them: each child measured once, a growing one
    /// given its share of the room the others leave.
    /// Design: docs/design/host/layout.md#a-spacer
    @MainActor
    private static func oneLine<Child: LayoutChild>(
        of items: [Child], orientation: Orientation, spacing: Double, padding: Insets, in bounds: Rect
    ) -> [Rect?] {
        let content = bounds.inset(padding)
        let cross = orientation == .vertical ? content.width : content.height
        var naturals: [Size?] = items.map { item in
            guard item.isShown else { return nil }
            let margin = item.values.margin
            if orientation == .horizontal {
                return item.size(offered: nil, height: max(0, cross - margin.top - margin.bottom))
            }
            return item.size(offered: max(0, cross - margin.start - margin.end))
        }
        // A row short of room takes it from its words, which stand at the width they are measured at.
        let row = orientation == .horizontal
            ? rowWidths(of: items, naturals: naturals, spacing: spacing, room: content.width) : nil
        if let row { naturals = wrapped(items, naturals, row, height: content.height) }
        let grown = growingLengths(of: items, naturals: naturals, orientation: orientation, spacing: spacing,
            in: content, yielded: row?.yielded == true)
        var offset = orientation == .vertical ? content.y : content.x
        // In a row, each child on a first baseline at the width it is placed, and the line they rest on.
        let baselines: [Double?] = orientation == .vertical ? [] : zip(items,
            naturals).enumerated().map { index, pair in
            guard pair.0.values.vertical == Self.firstBaseline, let natural = pair.1 else { return nil }
            let width = row?.widths[index] ?? natural.width
            return pair.0.firstBaseline(offered: width) ?? natural.height
        }
        let line = zip(items, baselines).compactMap { item, baseline in baseline.map { item.values.margin.top + $0 } }
            .max() ?? 0

        return zip(items, naturals).enumerated().map { index, pair in
            let (item, natural) = pair
            guard let natural else { return nil }
            let values = item.values
            let margin = values.margin

            switch orientation {
            case .vertical:
                offset += margin.top
                let available = max(0, content.width - margin.start - margin.end)
                let width = ExtentArithmetic.of(
                    option: values.horizontal, stated: values.width, natural: natural.width,
                    available: available, minimum: values.minimumWidth, maximum: values.maximumWidth)
                let x = ExtentArithmetic.start(
                    option: values.horizontal, extent: width, start: content.x + margin.start, available: available)
                let height = grown[index] ?? values.boundedHeight(natural.height)
                let place = Rect(x: x, y: offset, width: width, height: height)
                offset += height + margin.bottom + spacing
                return place

            case .horizontal:
                offset += margin.start
                let available = max(0, content.height - margin.top - margin.bottom)
                let height = ExtentArithmetic.of(
                    option: values.vertical, stated: values.height, natural: natural.height,
                    available: available, minimum: values.minimumHeight, maximum: values.maximumHeight)
                let y = baselines[index].map { content.y + line - $0 } ?? ExtentArithmetic.start(
                    option: values.vertical, extent: height, start: content.y + margin.top, available: available)
                let width = grown[index] ?? row?.widths[index] ?? values.boundedWidth(natural.width)
                let place = Rect(x: offset, y: y, width: width, height: height)
                offset += width + margin.end + spacing
                return place
            }
        }
    }

    /// What a child's vertical alignment says where it rests on a row's first baseline.
    static let firstBaseline = VerticalAlignment.firstBaseline.rawValue

    /// How far below a stack's top its first line of words rests, laid out in `bounds`: its first shown child's
    /// with one - in a row, on the line its first-baseline children rest on; nil where no child has words.
    /// Design: docs/design/host/layout.md#a-first-baseline
    @MainActor
    public static func firstBaseline<Child: LayoutChild>(
        of items: [Child], orientation: Orientation, spacing: Double, lines: Lines = .one, padding: Insets,
        in bounds: Rect
    ) -> Double? {
        let places = leftToRight(of: items, orientation: orientation, spacing: spacing, lines: lines, padding: padding,
            in: bounds)
        for (item, place) in zip(items, places) {
            guard let place, let baseline = item.firstBaseline(offered: place.width) else { continue }
            return place.y - bounds.y + baseline
        }
        return nil
    }

    /// Each child's width along a row: its natural width - and, where the row has less room than its shown children,
    /// their margins and the spacing need, the words (`yieldsInARow`) sharing what the others leave in proportion to
    /// their natural widths, the others keeping theirs; nil for a hidden child, nothing for one that grows.
    /// Design: docs/design/host/layout.md#a-row-short-of-room
    @MainActor
    private static func rowWidths<Child: LayoutChild>(
        of items: [Child], naturals: [Size?], spacing: Double, room: Double
    ) -> (widths: [Double?], yielded: Bool) {
        let widths: [Double?] = zip(items, naturals).map { item, natural in
            natural.map { item.values.boundedWidth(item.values.grows(along: .horizontal) ? 0 : $0.width) }
        }
        let shown = items.indices.filter { widths[$0] != nil }
        let margins = shown.reduce(0.0) { $0 + items[$1].values.margin.start + items[$1].values.margin.end }
        let needed = shown.reduce(margins) { $0 + (widths[$1] ?? 0) } + spacing * Double(max(shown.count - 1, 0))
        let words = shown.filter { items[$0].values.yieldsInARow }
        let wordsWidth = words.reduce(0.0) { $0 + (widths[$1] ?? 0) }
        guard GeometryArithmetic.exceeds(needed, room), wordsWidth > 0 else { return (widths, false) }

        let left = max(0, room - (needed - wordsWidth))
        var yielded = widths
        for index in words {
            yielded[index] = items[index].values.boundedWidth((widths[index] ?? 0) * left / wordsWidth)
        }
        return (yielded, true)
    }

    /// The shown children's indices line by line: each line as many as `room` takes at their natural widths with
    /// their margins and the spacing between them, at least one - a growing child at the length it asks.
    /// Design: docs/design/host/layout.md#a-row-that-wraps
    @MainActor
    private static func broken<Child: LayoutChild>(_ items: [Child], spacing: Double, room: Double) -> [[Int]] {
        var lines: [[Int]] = []
        var line: [Int] = []
        var taken = 0.0
        for (index, item) in items.enumerated() where item.isShown {
            let values = item.values
            let natural = values.askedLength(along: .horizontal) ?? values.boundedWidth(item.size(offered: nil).width)
            let width = values.margin.start + natural + values.margin.end
            if !line.isEmpty, GeometryArithmetic.exceeds(taken + spacing + width, room) {
                lines.append(line)
                (line, taken) = ([], 0)
            }
            taken += (line.isEmpty ? 0 : spacing) + width
            line.append(index)
        }
        return line.isEmpty ? lines : lines + [line]
    }

    /// `naturals` with each child a row narrowed measured again at its width, so its words wrap to it.
    @MainActor
    private static func wrapped<Child: LayoutChild>(
        _ items: [Child], _ naturals: [Size?], _ row: (widths: [Double?], yielded: Bool), height: Double?
    ) -> [Size?] {
        guard row.yielded else { return naturals }
        return zip(items, zip(naturals, row.widths)).map { item, pair in
            guard let natural = pair.0, let width = pair.1, item.values.yieldsInARow,
                  width < item.values.boundedWidth(natural.width) else { return pair.0 }
            let margin = item.values.margin
            return item.size(offered: width, height: height.map { max(0, $0 - margin.top - margin.bottom) })
        }
    }

    /// Each growing child's length along the stack, nil for any other: the room the shown children leave, with their
    /// margins and the spacing, among the growing ones - each at its least where the row took room from its words.
    @MainActor
    private static func growingLengths<Child: LayoutChild>(
        of items: [Child], naturals: [Size?], orientation: Orientation, spacing: Double, in content: Rect,
        yielded: Bool
    ) -> [Double?] {
        var growth = StackGrowth()
        var taken = 0.0
        var count = 0
        for (item, measured) in zip(items, naturals) {
            guard let natural = measured else { continue }
            count += 1
            let values = item.values
            let margin = values.margin
            let grows = values.grows(along: orientation)
            if grows { growth.add(values, along: orientation) }
            switch orientation {
            case .vertical:
                taken += margin.top + margin.bottom + (grows ? 0 : values.boundedHeight(natural.height))
            case .horizontal:
                taken += margin.start + margin.end + (grows ? 0 : values.boundedWidth(natural.width))
            }
        }
        let length = orientation == .vertical ? content.height : content.width
        var lengths = growth.lengths(in: yielded ? 0 : length - taken - spacing * Double(max(0, count - 1)))
            .makeIterator()
        return zip(items, naturals).map { item, natural in
            natural != nil && item.values.grows(along: orientation) ? lengths.next() : nil
        }
    }
}

extension LayoutValues {
    /// Whether the child takes a share of the room along `orientation`: it grows and states no length of its own there.
    public func grows(along orientation: Orientation) -> Bool {
        grows && (orientation == .vertical ? height : width) == nil
    }

    /// The length a growing child asks along a stack of `orientation`, measured or packed: its preferred length
    /// within its bounds, none where it states none; nil for any other child, which asks its own measured length.
    public func askedLength(along orientation: Orientation) -> Double? {
        guard grows(along: orientation) else { return nil }
        return orientation == .vertical ? boundedHeight(preferredHeight ?? 0) : boundedWidth(preferredWidth ?? 0)
    }

    /// Whether the child gives up width in a row short of room: words alone (a label), stating no width of their own.
    public var yieldsInARow: Bool {
        words == .bare && width == nil
    }
}

extension LayoutDirection {
    /// Where a place worked out left to right stands in `room` laid out this way: right to left, turned
    /// about the room's middle, so a row fills from the right and padding and margins swap sides.
    /// Design: docs/design/host/layout.md#right-to-left
    @_spi(Host) public func places(_ place: Rect, in room: Rect) -> Rect {
        guard self == .rightToLeft else { return place }
        return Rect(x: room.x + room.width - (place.x - room.x) - place.width, y: place.y,
                    width: place.width, height: place.height)
    }
}

extension Rect {
    /// This rectangle with `insets` taken off each side, never below no room.
    func inset(_ insets: Insets) -> Rect {
        Rect(
            x: x + insets.start,
            y: y + insets.top,
            width: max(0, width - insets.start - insets.end),
            height: max(0, height - insets.top - insets.bottom))
    }

    /// Whether this rectangle holds no area: nothing of it shows.
    var isEmpty: Bool { width <= 0 || height <= 0 }

    /// What of this rectangle stands in `other`: none past a shared edge.
    func intersection(_ other: Rect) -> Rect {
        let (left, top) = (max(x, other.x), max(y, other.y))
        return Rect(x: left, y: top, width: max(0, min(x + width, other.x + other.width) - left),
                    height: max(0, min(y + height, other.y + other.height) - top))
    }
}
