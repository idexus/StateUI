// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The row of dots under a run of cards, saying how many there are and which
/// one is showing.
///
///     PositionDots(count: cards.count, position: shown)
///         .dotColor(.lightGray)
///         .currentDotColor(.cornflowerBlue)
///
/// It is joined to a `CarouselView` by shared state: the gallery's
/// `.position($shown)` writes it as the user swipes, and the row's `position`
/// reads it. It serves anything with a place in a sequence.
///
/// StateUI composes it of rectangles in a row, the same on every platform.
/// Design: docs/design/views/measured-layouts.md#position-dots
public struct PositionDots: View {
    /// Each item's own mark, where the items were given; nil for dots.
    private let marks: Marks?

    private var count: Given<Int> = .value(0)
    private var position: Given<Int> = .value(0)
    private var dotColor: Given<Color> = .value(Self.restingColor)
    private var currentDotColor: Given<Color> = .value(Self.currentColor)
    private var dotSize: Given<Double> = .value(7)
    /// The room between the marks; nil while the dots' size is that room too.
    private var spacing: Given<Double>?
    private var maximumVisible: Given<Int> = .value(.max)
    private var dotShape: Given<DotShape> = .value(.circle)
    private var hidesForSingleItem: Given<Bool> = .value(true)

    /// What every view's modifiers wrote on it.
    private var written = WrittenOnView()

    /// A row of `count` dots, the one at `position` - counting from 0 - the current one.
    public init(count: Int, position: Int) {
        self.init(count: .value(count), position: .value(position))
    }

    /// A row of `count` dots, the current one from a state, `$x` - usually the one a gallery's `position($shown)`
    /// writes: the row is built again as it changes.
    public init(count: Int, position: Binding<Int>) {
        self.init(count: .value(count), position: .state(position))
    }

    /// A row of dots as many as a state says, `$x`, the one at `position` the current one.
    public init(count: Binding<Int>, position: Int) {
        self.init(count: .state(count), position: .value(position))
    }

    /// A row of dots as many as a state says, the current one from a state, each read as it changes.
    public init(count: Binding<Int>, position: Binding<Int>) {
        self.init(count: .state(count), position: .state(position))
    }

    /// The row of one mark per item, each built by `content`, the one at `position` the current one: it stands whole,
    /// the others faded.
    ///
    ///     PositionDots(cards, position: shown) { _ in
    ///         Image("diamond.png")
    ///     }
    public init<Items: RandomAccessCollection, Content: View>(
        _ items: Items, position: Int, @ViewBuilder content: (Items.Element) -> Content
    ) {
        marks = Marks(items.map { content($0).node })
        self.position = .value(position)
    }

    /// The same, the current mark from a state, `$x`.
    public init<Items: RandomAccessCollection, Content: View>(
        _ items: Items, position: Binding<Int>, @ViewBuilder content: (Items.Element) -> Content
    ) {
        marks = Marks(items.map { content($0).node })
        self.position = .state(position)
    }

    /// A row of dots, as many and the current one as given.
    private init(count: Given<Int>, position: Given<Int>) {
        marks = nil
        self.count = count
        self.position = position
    }

    /// The marks in a row, centered in the room the row is given.
    public var body: some View {
        let shown = Self.shown(
            count: marks?.nodes.count ?? count.current, position: position.current,
            maximumVisible: maximumVisible.current, hidesSingle: hidesForSingleItem.current)
        let current = position.current
        return HStack {
            ForEach(shown, identify: { LibraryIdentity($0) }) { place in
                mark(at: place, current: place == current)
            }
        }
        .spacing(spacing?.current ?? dotSize.current)
        .alignment(horizontal: .center)
    }

    /// The mark at `place`: the item's own, or a dot in the color its being
    /// current or not gives it.
    private func mark(at place: Int, current: Bool) -> Mark {
        if let marks {
            return Mark(node: marks.nodes[place]).opacity(current ? 1 : Self.faded)
        }
        let size = dotSize.current
        let color = current ? currentDotColor.current : dotColor.current
        let dot = Rectangle()
            .fill(color)
            .cornerRadius(dotShape.current == .circle ? size / 2 : 0)
            .width(size)
            .height(size)
        return Mark(node: dot.node)
    }

    /// The places of the marks shown: none for a lone one hidden; every place
    /// up to `maximumVisible`, and past it a run of that many holding the
    /// position as near its middle as the ends allow - a position outside the items holds the run at that end.
    static func shown(count: Int, position: Int, maximumVisible: Int, hidesSingle: Bool) -> Range<Int> {
        guard count > 0, !(count == 1 && hidesSingle) else { return 0..<0 }
        let most = min(count, max(1, maximumVisible))
        let at = min(max(position, 0), count - 1)
        let first = min(max(0, at - most / 2), count - most)
        return first..<(first + most)
    }

    /// A dot's color and the current one's, on a light and a dark page.
    static let restingColor = Color(light: Color(hex: 0xC4C4C4), dark: Color(hex: 0x5C5C5C))
    static let currentColor = Color(light: Color(hex: 0x3C3C3C), dark: Color(hex: 0xE6E6E6))

    /// How strongly a mark that is not the current one is drawn.
    static let faded = 0.4
}

extension PositionDots {
    /// What every view's modifiers give back: the row of dots itself, so its own modifiers come after any of theirs.
    public typealias Modified = Self

    /// The placeholder its body is built under, with what every view's modifiers wrote on it. Assigning to it does
    /// nothing.
    public var node: Node {
        get { written.node(of: self) }
        set {}
    }

    /// A copy with one more modifier written on it.
    public func modified(_ change: (inout Node) -> Void) -> Self {
        var copy = self
        copy.written.write(change, on: Self.self)
        return copy
    }
}

extension PositionDots {
    /// The color of a dot that is not the current one.
    public func dotColor(_ value: Color) -> Self {
        with { $0.dotColor = .value(value) }
    }

    /// The color of the current dot.
    public func currentDotColor(_ value: Color) -> Self {
        with { $0.currentDotColor = .value(value) }
    }

    /// How big each dot is, in device units - and how far apart the marks stand, until `spacing(_:)` says.
    public func dotSize(_ value: Double) -> Self {
        with { $0.dotSize = .value(value) }
    }

    /// The most dots to draw, however many items there are.
    public func maximumVisible(_ value: Int) -> Self {
        with { $0.maximumVisible = .value(value) }
    }

    /// A dot or a square, for every dot.
    public func dotShape(_ value: DotShape) -> Self {
        with { $0.dotShape = .value(value) }
    }

    /// How far apart the marks stand, in device units, whatever size the dots are. The dots' size where unsaid.
    ///
    ///     PositionDots(count: 5, position: shown).dotSize(6).spacing(12)
    public func spacing(_ value: Double) -> Self {
        with { $0.spacing = .value(value) }
    }

    /// `spacing` from a state, `$x`: the row is built again as it changes.
    public func spacing(_ state: Binding<Double>) -> Self {
        with { $0.spacing = .state(state) }
    }

    /// Whether the row of a single item is hidden rather than drawn - counted among the items, however few marks
    /// `maximumVisible(_:)` lets show. True by default.
    public func hidesForSingleItem(_ value: Bool) -> Self {
        with { $0.hidesForSingleItem = .value(value) }
    }

    /// `hidesForSingleItem` from a state, `$x`: the row is built again as it changes.
    public func hidesForSingleItem(_ state: Binding<Bool>) -> Self {
        with { $0.hidesForSingleItem = .state(state) }
    }

    /// `dotColor` from a state, `$x`: the row is built again as it
    /// changes, and the dots travel to the new color.
    public func dotColor(_ state: Binding<Color>) -> Self {
        with { $0.dotColor = .state(state) }
    }

    /// `dotSize` from a state, `$x`: the row is built again as it changes.
    public func dotSize(_ state: Binding<Double>) -> Self {
        with { $0.dotSize = .state(state) }
    }

    /// `dotShape` from a state, `$x`: the row is built again as it
    /// changes.
    public func dotShape(_ state: Binding<DotShape>) -> Self {
        with { $0.dotShape = .state(state) }
    }

    /// `maximumVisible` from a state, `$x`: the row is built again as it
    /// changes.
    public func maximumVisible(_ state: Binding<Int>) -> Self {
        with { $0.maximumVisible = .state(state) }
    }

    /// `currentDotColor` from a state, `$x`: the row is built again as
    /// it changes, and the current dot travels to the new color.
    public func currentDotColor(_ state: Binding<Color>) -> Self {
        with { $0.currentDotColor = .state(state) }
    }

    private func with(_ change: (inout Self) -> Void) -> Self {
        var copy = self
        change(&copy)
        return copy
    }
}

/// The items' own marks, behind a class so the walk for state stops here.
private final class Marks {
    let nodes: [Node]

    init(_ nodes: [Node]) {
        self.nodes = nodes
    }
}

/// One mark of the row, as its node.
private struct Mark: ElementView {
    var node: Node
}
