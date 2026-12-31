// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// How a child lays out words, which stand laid out where its place is bound while it travels.
/// Design: docs/design/host/motion.md#words-on-the-way
@_spi(Host) public enum LaidOutWords: Equatable, Sendable {
    /// No words.
    case none
    /// Words that are all the child draws - a label, which gives up width in a row short of room.
    case bare
    /// Words in a box of their own - a button, which keeps its width in a row.
    case boxed
}

/// What a layout reads of one child: its margin, alignments, stated sizes and place in a grid or a ZStack.
/// Design: docs/design/host/layout.md#the-layout-arithmetic
@_spi(Host) public struct LayoutValues: Equatable, Sendable {
    /// The space kept around the child, outside it.
    public var margin = Insets(0)

    /// Across its slot: 0 start, 1 center, 2 end, 3 fill.
    public var horizontal: Int32 = 3

    /// Down its slot: 0 start, 1 center, 2 end, 3 fill.
    public var vertical: Int32 = 3

    /// The width the child states for itself.
    public var width: Double?

    /// The height the child states for itself.
    public var height: Double?

    /// The least width the child takes.
    public var minimumWidth: Double?

    /// The least height the child takes.
    public var minimumHeight: Double?

    /// The most width the child takes.
    public var maximumWidth: Double?

    /// The most height the child takes.
    public var maximumHeight: Double?

    /// The width a growing child asks along a row and keeps while there is room (`SpacerContract.preferredWidth`).
    public var preferredWidth: Double?

    /// The height a growing child asks along a column and keeps while there is room.
    public var preferredHeight: Double?

    /// The grid row the child starts in.
    public var row = 0
    var gridRules: [PropertyKey: Thresholds<Int>] = [:]

    /// The grid column the child starts in.
    public var column = 0

    /// How many grid rows the child spans.
    public var rowSpan = 1

    /// How many grid columns the child spans.
    public var columnSpan = 1

    /// The part of a ZStack's room the child stands in; the whole room where it names none.
    public var area: Area?

    /// Whether the child grows along its stack into the room the others leave - a spacer.
    public var grows = false

    /// How the child lays out words (`NodeType.laidOutWords`): its place travels no narrower than they need.
    public var words = LaidOutWords.none

    /// Whether the child's box cuts its words while its place travels: a button's, and a text's that draws a ground;
    /// a text drawing no box stands its words whole.
    /// Design: docs/design/host/motion.md#words-on-the-way
    public var cutsWords = true

    /// Where its words stand in its box while the box travels (`WordsOnTheWay`): by their alignment.
    public var wordsAnchor = WordsOnTheWay.Anchor(across: 0, down: 0)

    /// How the child comes onto its place, as it or its layout says; nil where neither does, and the layout's
    /// motion decides.
    public var body: LayoutBody?

    /// Values with every part at its default.
    public init() {}

    /// The width a child is measured at for the width its layout offers - the width it is placed at, so its words
    /// wrap to it: its stated width, within its bounds and the offer; else the smaller of the offer and its most
    /// width, within its bounds as its place is - a least width past either winning.
    /// Design: docs/design/host/layout.md#a-child-measured
    public func offer(_ width: Double?) -> Double? {
        if let stated = self.width { return boundedWidth(stated, available: width) }
        return [width, maximumWidth].compactMap { $0 }.min().map { boundedWidth($0) }
    }

    /// The finite height offered to a nested layout, including a height stated by the child itself.
    public func offerHeight(_ offered: Double?) -> Double? {
        let room = offered.flatMap { $0.isFinite ? $0 : nil }
        if let height { return boundedHeight(height, available: room) }
        return [room, maximumHeight].compactMap { $0 }.min().map { boundedHeight($0) }
    }

    /// A child's size from what it measured: a stated width or height before the measured one, each within its
    /// bounds.
    public func sized(_ measured: Size) -> Size {
        Size(width: boundedWidth(width ?? measured.width), height: boundedHeight(height ?? measured.height))
    }

    /// `proposed`, held within the child's least and most width and the room `available`.
    public func boundedWidth(_ proposed: Double, available: Double? = nil) -> Double {
        ExtentArithmetic.bounded(proposed, minimum: minimumWidth, maximum: maximumWidth, available: available)
    }

    /// `proposed`, held within the child's least and most height and the room `available`.
    public func boundedHeight(_ proposed: Double, available: Double? = nil) -> Double {
        ExtentArithmetic.bounded(proposed, minimum: minimumHeight, maximum: maximumHeight, available: available)
    }
}

/// A child as the layout arithmetic sees it; a toolkit's child measures its own view.
@_spi(Host) @MainActor public protocol LayoutChild {
    /// What the layout reads of the child.
    var values: LayoutValues { get }

    /// Whether the child is shown; a hidden child takes no room.
    var isShown: Bool { get }

    /// The child's own size for the width offered to it, its margin already taken out - the layout owns the
    /// margin, both ways; its stated sizes and bounds applied.
    func size(offered width: Double?) -> Size

    /// The child's size within its parent's offer on both axes; a wrapping column also uses the height.
    func size(offered width: Double?, height: Double?) -> Size

    /// How far below its top the child's first line of words rests, laid out `width` wide; nil for a child with no
    /// words, which rests its foot on a baseline.
    /// Design: docs/design/host/layout.md#a-first-baseline
    func firstBaseline(offered width: Double?) -> Double?
}

extension LayoutChild {
    /// A child that measures by width alone keeps that measurement at every offered height.
    public func size(offered width: Double?, height: Double?) -> Size { size(offered: width) }
}

/// The arithmetic of one child's extent and place along one axis of its slot.
/// Design: docs/design/host/layout.md#one-axis-of-a-slot
@_spi(Host) public enum ExtentArithmetic {
    /// `proposed` within `minimum`, `maximum` and the room `available`; the minimum wins a contradiction.
    public static func bounded(_ proposed: Double, minimum: Double?, maximum: Double?, available: Double? = nil) -> Double {
        let lower = max(0, minimum ?? 0)
        let upper = max(lower, maximum ?? .greatestFiniteMagnitude)
        let finite = proposed.isFinite ? proposed : lower
        var result = max(min(max(0, finite), upper), lower)
        if let available, available.isFinite { result = min(result, max(0, available)) }
        return result
    }

    /// A child's extent in its slot: a stated size wins; else a filling child takes the slot, any other its natural size.
    public static func of(
        option: Int32,
        stated: Double?,
        natural: Double,
        available: Double,
        minimum: Double? = nil,
        maximum: Double? = nil
    ) -> Double {
        bounded(stated ?? (option == 3 ? available : natural), minimum: minimum, maximum: maximum, available: available)
    }

    /// Where a child of `extent` starts in its slot; a filling child that stops short stands in the middle.
    public static func start(option: Int32, extent: Double, start: Double, available: Double) -> Double {
        switch option {
        case 1, 3: return start + max(0, available - extent) / 2
        case 2: return start + max(0, available - extent)
        default: return start
        }
    }
}

/// The sizes one view measured, by the width its parent offered, kept until something changes them.
/// Design: docs/design/host/layout.md#measured-once
@_spi(Host) @MainActor public final class MeasurementCache {
    private var sizes: [(width: Double?, height: Double?, size: Size)] = []

    /// Whether the size measured without a width holds for every width at least as wide: words that fit their
    /// natural lines stand the same in more room.
    /// Design: docs/design/host/layout.md#words-in-a-wider-room
    private let holdsWhenWider: Bool

    /// A cache holding nothing yet; one for words keeps their natural size for every wider room.
    public init(holdsWhenWider: Bool = false) {
        self.holdsWhenWider = holdsWhenWider
    }

    /// The size measured at the offered width and height, measuring only when none is kept.
    public func size(offering width: Double?, height: Double? = nil, measure: () -> Size) -> Size {
        if let kept = sizes.first(where: { $0.width == width && $0.height == height }) { return kept.size }
        if holdsWhenWider, let width, let natural = sizes.first(where: { $0.width == nil && $0.height == height })?.size,
           Self.holds(natural, in: width) {
            return natural
        }

        let measured = measure()
        if sizes.count == Self.capacity { sizes.removeFirst() }
        sizes.append((width, height, measured))
        return measured
    }

    /// Whether words that took `natural` offered no width stand the same offered `width`: in a room at least that
    /// wide no line breaks earlier.
    /// Design: docs/design/host/layout.md#words-in-a-wider-room
    public static func holds(_ natural: Size, in width: Double) -> Bool {
        width >= natural.width
    }

    /// Forgets every kept size.
    public func invalidate() {
        sizes.removeAll(keepingCapacity: true)
    }

    /// A parent offers a view one or two widths in a pass: its natural width and the width it lays it out in.
    private static let capacity = 4
}
