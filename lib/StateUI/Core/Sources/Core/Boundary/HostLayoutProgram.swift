// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Design: docs/design/core/layout-program.md#the-program

/// A layout's arithmetic as the host meets it: the host says the room it laid the layout out in, and reads where
/// every child stands whenever the cycle says the layout's slot was worked out again. It crosses in the patch as it
/// is, typed, in one process - by reference, so a patch carrying one is no larger for it.
@_spi(Host) public final class HostLayoutProgram: Sendable {
    /// Which layout's program this is: the same number while the layout stands.
    public let slot: UInt64

    /// Which build of the layout made it: another at every one, so a host is handed the program of each.
    public let revision: UInt64

    /// Says the room the host laid the layout out in, `width` by `height` points: a room that changed is worked out
    /// in the next cycle.
    public let layOut: @MainActor (_ width: Double, _ height: Double) -> Void

    /// Where the layout puts each child as its parameters stand, in the children's order, and what the host needs
    /// to bring it there; no view while the room is not measured. What a host reads where it asks at no
    /// parameters of its own.
    public let answered: @MainActor () -> HostLayoutAnswer

    /// How far the view drawn in front goes for one unit of the parameters' number `lane` standing at `value`,
    /// along the hand's way - `across` or down - in points: its motion having set out from `from`, or - nil - as
    /// it would rest there. Nil where the room is not measured yet, or the layout measures none.
    /// Design: docs/design/views/interaction.md#the-unit
    public let frontItemUnit: (@MainActor (_ lane: Int, _ value: Double, _ across: Bool, _ from: [Double]?) -> Double?)?

    /// Where the layout puts every child at `parameters` - its numbers, in its axes' order - its motion having set
    /// out from `from`, in a room `width` by `height` points: worked out now, with nothing written, so a host
    /// asks it in its own frame, at no numbers for a layout placed by none. Nil for a program made of its places alone.
    /// Design: docs/design/core/layout-program.md#the-places-at-any-parameters
    public let place: (@MainActor (
        _ parameters: [Double], _ from: [Double], _ width: Double, _ height: Double
    ) -> HostLayoutAnswer)?

    /// The axes of the layout's parameters whose segments say where its motion set out: what the host keeps that
    /// place by. None for a layout no numbers move.
    public let axes: [HostLayoutAxis]

    /// Says how the host measures a child of the layout, and - said again - that a child may measure otherwise than
    /// it did: a layout whose arithmetic measured a child is worked out again in the next cycle.
    public let measuredBy: @MainActor (@escaping HostChildMeasure) -> Void

    /// The layout's own size in a room offered - a width, a height, either or neither; nil where the layout says
    /// none and takes the room it is given.
    public let measure: (@MainActor (_ width: Double?, _ height: Double?) -> Size)?

    /// Where the layout puts its children as its parameters stand, as the layout's own values: what the core's own
    /// tests read.
    let run: (@MainActor () -> Placements)?

    /// A program of the layout `slot` names, made by its description numbered `revision`, which puts each child
    /// where `placed` says - the children by their order, none of them a body.
    public convenience init(
        slot: UInt64, revision: UInt64, layOut: @escaping @MainActor (Double, Double) -> Void,
        placed: @escaping @MainActor () -> [HostPlacement]
    ) {
        self.init(
            slot: slot, revision: revision, layOut: layOut,
            answered: {
                HostLayoutAnswer(children: placed().enumerated().map { HostLayoutChild(key: $0.offset, target: $0.element) })
            },
            frontItemUnit: nil, place: nil, axes: [], measuredBy: { _ in }, measure: nil, run: nil)
    }

    /// A program whose answer is made of `run`, measuring through what `measuredBy` is told.
    init(
        slot: UInt64, revision: UInt64, layOut: @escaping @MainActor (Double, Double) -> Void,
        answered: @escaping @MainActor () -> HostLayoutAnswer,
        frontItemUnit: (@MainActor (Int, Double, Bool, [Double]?) -> Double?)?,
        place: (@MainActor ([Double], [Double], Double, Double) -> HostLayoutAnswer)?, axes: [HostLayoutAxis],
        measuredBy: @escaping @MainActor (@escaping HostChildMeasure) -> Void,
        measure: (@MainActor (Double?, Double?) -> Size)?, run: (@MainActor () -> Placements)?
    ) {
        self.slot = slot
        self.revision = revision
        self.layOut = layOut
        self.answered = answered
        self.frontItemUnit = frontItemUnit
        self.place = place
        self.axes = axes
        self.measuredBy = measuredBy
        self.measure = measure
        self.run = run
    }
}

/// How a host measures one child of a layout: its place among the children, the width and the height offered - nil
/// for none - and the child's answer.
@_spi(Host) public typealias HostChildMeasure = @MainActor (_ child: Int, _ width: Double?, _ height: Double?)
    -> HostChildSize

/// A child's answer to a room offered: its size, and where its first line of words rests.
@_spi(Host) public struct HostChildSize: Equatable, Sendable {
    /// The child's size, its stated sizes and bounds applied and its margin left out.
    public var size: Size

    /// How far below its top its first line of words rests; nil for a child with no words.
    public var firstBaseline: Double?

    /// A child `size` large, its words resting at `firstBaseline`.
    public init(size: Size, firstBaseline: Double?) {
        self.size = size
        self.firstBaseline = firstBaseline
    }
}

/// How a patch changes an element's layout program.
@_spi(Host) public enum HostLayoutUpdate: Sendable {
    /// The program the element runs from now on.
    case replace(HostLayoutProgram)

    /// The element runs none.
    case clear
}
