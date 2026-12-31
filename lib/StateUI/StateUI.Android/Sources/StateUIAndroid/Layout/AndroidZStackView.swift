// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A ZStack: its children one over another, each in its area, or where a custom layout's placements put it.
/// Design: docs/design/platforms/android/drawing.md#a-placed-child
@MainActor
final class AndroidZStackView: AndroidTravelingLayout {
    /// The placement a state drives, one per child; nil while each child stands in its own area.
    var placements: HostPlacements? {
        didSet {
            guard placements != oldValue else { return }
            orderChildren()
            guard !takingRun else { return }

            // A run moving on stands its children at once in the room it last stood them in: nothing around is laid out.
            if let run = placements, !run.places.isEmpty, oldValue?.places.isEmpty == false,
               let room = runRoom {
                apply(run, in: room)
            } else {
                requestLayout()
            }
        }
    }

    /// The room the run last stood its children in, where a run moving on stands them again.
    private var runRoom: Rect?

    /// The run a custom layout's program stands its children by in a room, asked in the pass that lays out a child
    /// it has shown no place for, or in a room its places were not asked in (`MountedElement.placementInRoom`).
    /// Design: docs/design/host/layout.md#placed-in-the-pass
    var placementInRoom: (@MainActor (Size) -> HostPlacements?)?
    private var takingRun = false

    /// The room inside the ZStack's own edge, in points.
    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidateMeasurements() } }
    }

    /// Whether the ZStack stands a custom layout, whose children's sizes are no size of its own.
    var isCustomLayout = false

    /// The size a custom layout's program says for it in a width offered; nil where it says none.
    var programSize: (@MainActor (Double?) -> Size?)?

    /// Told the toolkit laid the layout out: where a view in it was sized anew, a custom layout's program measures
    /// its views again.
    /// Design: docs/design/host/layout.md#a-view-its-toolkit-sized-anew
    var onLaidOut: (@MainActor () -> Void)?

    /// The element this ZStack stands, where an inset chain may run through it - an inset's, a scope's; nil for any
    /// other.
    weak var chainElement: MountedElement?

    /// What an inset's layer draws while content passes under it, held from its first place on; nil for any other view.
    private(set) var insetGround: AndroidInsetGround?

    /// Holds the ground an inset's layer draws, before it is laid out: held only once it shows, as a pass goes on, it
    /// would ask for a layout the pass loses.
    /// Design: docs/design/platforms/android/drawing.md#drawn-over-a-layout
    private func holdGround() {
        guard insetGround == nil else { return }
        insetGround = AndroidInsetGround()
        holdChildren()
        orderChildren()
    }

    /// Shows `ground` under the inset; none for nil.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func showGround(_ ground: InsetGround?) {
        insetGround?.show(ground)
    }

    override func setChildren(_ views: [AndroidView]) {
        super.setChildren(insetGround.map { [$0.surface] + views + [$0.line] } ?? views)
    }

    /// The children's order between the ground under them and the line over them.
    override func setDrawingOrder(_ order: [Int]?) {
        super.setDrawingOrder(insetGround == nil ? order : order.map { [0] + $0.map { $0 + 1 } + [$0.count + 1] })
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        if let element = chainElement, let size = element.insetChainSize(
            width: width, height: height, measure: Self.measure) {
            return size
        }
        return ZStackArithmetic.size(
            of: items, padding: padding, width: width, height: height,
            isCustomLayout: isCustomLayout, program: programSize)
    }

    override func arrange(in bounds: Rect) {
        defer { onLaidOut?() }
        // On an inset chain's path: each view on it in the whole room, each layer at its band's place, the content by
        // its own sizing and alignment in the room left it - one operation for every holder.
        // Design: docs/design/host/layout.md#an-inset-chain
        if let element = chainElement, let chain = element.insetChainToPlaceChildren(
            in: Rect(x: 0, y: 0, width: bounds.width, height: bounds.height),
            measure: Self.measure) {
            element.insetLayer.map { ($0.android.view as? AndroidZStackView)?.holdGround() }
            element.placesChildren(by: chain)
            beginArrangement(width: bounds.width, height: bounds.height)
            for item in items { item.view.setPlacedDrawing(nil, opacity: 1) }
            for item in items {
                let child = element.arrangedChild(mount: item.mount)
                let place = child.flatMap(chain.frame(of:))
                if let place { self.place(item, at: place) }
            }
            return
        }
        if let asked = placementInRoom?(Size(width: bounds.width, height: bounds.height)), asked != placements {
            takingRun = true
            placements = asked
            takingRun = false
        }
        if let run = placements, !run.places.isEmpty {
            runRoom = bounds
            return apply(run, in: bounds)
        }

        beginArrangement(width: bounds.width, height: bounds.height)
        for item in items { item.view.setPlacedDrawing(nil, opacity: 1) }
        let room = Rect(x: 0, y: 0, width: bounds.width, height: bounds.height)
        let places = ZStackArithmetic.places(of: items, in: room, padding: padding, direction: direction)
        for (item, place) in zip(items, places) {
            if let place { self.place(item, at: place) }
        }
    }

    /// A ZStack draws its children as its run ranks them, else in the tree's order, a child a shared entry
    /// carries last.
    override func orderChildren() {
        holdInDrawingOrder(placedBy: placements?.places ?? [])
    }

    /// Stands each child where the run says, drawn as it says.
    private func apply(_ placements: HostPlacements, in room: Rect) {
        let places = placements.places
        let count = min(items.count, places.count)
        for index in 0..<count {
            let placement = places[index]
            let view = items[index].view
            view.layout(placements.place(of: index, in: room))
            view.setPlacedDrawing(placements.drawing(of: index), opacity: placement.drawnOpacity)
            (view as? AndroidGridView)?.setShadeOpacity(placement.drawnShade)
        }
        for item in items[count...] { item.view.setPlacedDrawing(nil, opacity: 1) }
    }
}

extension AndroidZStackView {
    /// `element`'s size as its view measures in a proposal of `width` and `height`, by its own layout values.
    static func measure(_ element: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        guard let view = element.android.view else { return .zero }
        return AndroidLayoutChild(view: view, values: element.layoutValues).size(offered: width, height: height)
    }
}
