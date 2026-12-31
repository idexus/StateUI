// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One layout's children traveling to their places, the same on every host: as an arrangement begins, it decides
/// once for every child whether the places a patch or a new width gave them animate, and each child then stands at
/// its place or on its way there.
/// Design: docs/design/host/motion.md#layout-motion
@_spi(Host) @MainActor public final class TravelingPlaces {
    /// Where the children's places animate; nil places them at once.
    public weak var travelingLayouts: TravelingLayouts?

    /// The layout's own motion, as its patches said it; nil while it says nothing of its own.
    public var layoutMotion: HostLayoutMotion?

    /// Identifies this layout's overlay controls, drawn above its ordered children and any retained exits.
    public var isOverlay: ((UInt64) -> Bool)?

    /// Whether a patch reached the layout since its last arrangement.
    private(set) var patched = false

    /// How far each size in the layout moved by itself since its last arrangement, by its element's mount; and the pass
    /// of their window they moved in.
    private var moved: [UInt64: Size] = [:]
    private var movedIn: (window: UInt64, pass: Int) = (0, 0)

    /// How far the sizes in the layout moved by themselves, together.
    var carried: Size {
        guard movedIn.pass == travelingLayouts?.passes[movedIn.window] ?? 0 else { return .zero }
        // In the elements' order: the same sizes are one sum, whatever order the dictionary keeps them in.
        return moved.keys.sorted().compactMap { moved[$0] }
            .reduce(.zero) { Size(width: $0.width + $1.width, height: $0.height + $1.height) }
    }

    /// The children as the last arrangement placed them, in order; as this one has so far, and whether it stands others
    /// or in another order: a patch put them there.
    private var order: [UInt64] = []
    private var placing: [UInt64] = []
    private var reordered = false

    /// The width of the last arrangement; nil before the first.
    private var arrangedWidth: Double?

    /// Whether this arrangement places what a patch said, and whether the layout's own width is another.
    private var said = false
    private var resized = false
    private var underHand = false

    /// How far sizes that moved by themselves carry what stands around them in this arrangement.
    private var carrying = Size.zero

    private var arrangement = ArrangementMotion()

    /// A layout not arranged yet.
    public init() {}

    /// Notes that a patch reached the layout: its next arrangement places what the patch changed.
    public func patchArrived() {
        patched = true
    }

    /// Notes that the size of the element `mount`, in the layout or in one it holds, stands `distance` from where it was
    /// placed, moved there by itself in `window` - along `sides`, the others as they were noted: a child the next
    /// arrangement places no further than such sizes moved goes with them at once, though a patch came too.
    func carry(_ distance: Size, along sides: MotionLanes = [.width, .height], by mount: UInt64, in window: UInt64) {
        let pass = travelingLayouts?.passes[window] ?? 0
        if movedIn != (window, pass) { moved = [:] }
        var now = moved[mount] ?? .zero
        if sides.contains(.width) { now.width = distance.width }
        if sides.contains(.height) { now.height = distance.height }
        moved[mount] = now == .zero ? nil : now
        movedIn = (window, pass)
    }

    /// The room the arrangement under way lays out in.
    private var room = Size(width: 0, height: 0)

    /// Starts an arrangement in a room `width` by `height`, deciding once for every child how it is placed: what a
    /// patch said travels, what a new width gave arrives. A direct adjustment follows the hand immediately.
    public func begin(width: Double, height: Double, underHand: Bool = false) {
        self.underHand = underHand
        room = Size(width: width, height: height)
        said = patched && arrangedWidth != nil
        resized = arrangedWidth.map { abs($0 - width) > 0.5 } ?? false
        patched = false
        arrangedWidth = width
        carrying = carried
        moved = [:]
        swap(&order, &placing)
        placing.removeAll(keepingCapacity: true)
        reordered = false

        arrangement = underHand ? ArrangementMotion() : travelingLayouts?.arrangement(
            said: said, resized: resized, layoutMotion: layoutMotion) ?? ArrangementMotion()
    }

    /// Stands `view`, the mounted element `mount`'s, at `place`, or on its way there; its `values` say which sides
    /// it sizes itself, whether it lays out words and where they stand, `natural` measures it at the width offered -
    /// read for words as its place sets out - and `enter` brings it in as it is given its first place.
    public func place(
        _ view: any PlacedView, mount: UInt64, at place: Rect, values: LayoutValues,
        natural: (Double) -> Size, enter: ((LayoutEntry) -> Void)?
    ) {
        guard let travelingLayouts else {
            view.placedFrame = place
            return
        }

        var stated: MotionLanes = []
        if values.width != nil { stated.insert(.width) }
        if values.height != nil { stated.insert(.height) }
        // A child that is a body - its own, or its layout's for every child - comes onto its place as its body says.
        var arrangement = underHand ? arrangement : values.body.map {
            travelingLayouts.arrangement(of: $0, said: said, resized: resized, among: arrangement)
        } ?? arrangement
        // What a size moving by itself pushes goes with it, but for a child the patch put elsewhere among the others, and a
        // body following its layout wherever it goes.
        // One made anew marks nothing itself: inserted, it moves the next off its own place.
        if travelingLayouts.placed(mount) != nil, !order.indices.contains(placing.count) || order[placing.count] != mount {
            reordered = true
        }
        placing.append(mount)
        if carrying != .zero, !reordered, values.body?.host?.follows != true {
            arrangement.lanes.subtract(travelingLayouts.lanes(of: mount, to: place, within: carrying))
        }
        travelingLayouts.place(
            view, mount: mount, at: place, stated: stated, words: values.words, anchor: values.wordsAnchor,
            cutsWords: values.cutsWords, natural: natural,
            enter: enter, in: arrangement, room: room, underHand: underHand)
    }

    /// Notes that the layout hides the child `mount`: it stops where it stands and takes its next place at once.
    public func hide(mount: UInt64) {
        travelingLayouts?.hide(mount)
    }

    /// The views of `presented` - the layout's items and those kept as they leave, `kept`, by their mounts, in the
    /// order they stand - back to front as the layout draws them, run by `placements` (`DrawingOrderArithmetic`), by
    /// their place in `presented`.
    public func drawingOrder(of presented: [UInt64], kept: Set<UInt64> = [], placedBy placements: [HostPlacement]) -> [Int] {
        let order = DrawingOrderArithmetic.of(presented: presented.map(kept.contains), placedBy: placements) {
            travelingLayouts?.drawsInFront(presented[$0]) == true
        }
        guard let isOverlay else { return order }
        return order.filter { !isOverlay(presented[$0]) } + order.filter { isOverlay(presented[$0]) }
    }
}
