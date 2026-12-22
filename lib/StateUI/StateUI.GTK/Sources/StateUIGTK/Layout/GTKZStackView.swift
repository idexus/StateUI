// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A ZStack: its children one over another, each in its area, or where a custom layout's placements put it.
/// Design: docs/design/platforms/gtk/drawing.md#a-placed-child
@MainActor
final class GTKZStackView: GTKTravelingLayout {
    /// The placement a state drives, one per child; nil while each child stands in its own area.
    var placements: HostPlacements? {
        didSet {
            guard placements != oldValue else { return }
            holdChildren()
            guard !takingRun else { return }

            // A run moving on asks only for an allocation in the room it last stood its children in: nothing around
            // is measured.
            if let run = placements, !run.places.isEmpty, oldValue?.places.isEmpty == false,
               let room = runRoom {
                apply(run, in: room)
            } else {
                invalidateMeasurements()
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

    /// The room inside the ZStack's own edge.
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

    /// A ZStack's children are ranked by its run, where it runs one.
    override var rankedBy: [HostPlacement] { placements?.places ?? [] }

    /// The element this ZStack stands, where an inset chain may run through it - an inset's, a scope's; nil for any
    /// other.
    weak var chainElement: MountedElement?

    /// What an inset's layer draws while content passes under it; nil for none.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    var insetGround: GTKInsetGround? {
        didSet { if insetGround?.ground != oldValue?.ground { gtk_widget_queue_draw(widget) } }
    }

    override func drawBeneathChildren(_ snapshot: OpaquePointer) {
        insetGround?.draw(snapshot, on: widget)
    }

    /// The space GNOME puts between two views: an inset's spacing where it says none.
    static let standardSpacing = 8.0

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        if let element = chainElement, let size = element.insetChainSize(
            width: width, height: height, standardSpacing: Self.standardSpacing, measure: Self.measure) {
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
            in: Rect(x: 0, y: 0, width: bounds.width, height: bounds.height), standardSpacing: Self.standardSpacing,
            measure: Self.measure) {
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

    /// Stands each child where the run says, drawn as it says: at once inside an allocation, and between them in
    /// the allocation each place asks for.
    private func apply(_ placements: HostPlacements, in room: Rect) {
        let places = placements.places
        let count = min(items.count, places.count)
        for index in 0..<count {
            let placement = places[index]
            let view = items[index].view
            view.setPlacedDrawing(placements.drawing(of: index), opacity: placement.drawnOpacity)
            view.layout(placements.place(of: index, in: room))
            (view as? GTKGridView)?.setShadeOpacity(placement.drawnShade)
        }
        for item in items[count...] { item.view.setPlacedDrawing(nil, opacity: 1) }
    }
}

extension GTKZStackView {
    /// `element`'s size as its view measures in a proposal of `width` and `height`, by its own layout values.
    static func measure(_ element: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        guard let view = (element.native as? GTKElement)?.view else { return .zero }
        return GTKLayoutChild(view: view, values: element.layoutValues).size(offered: width, height: height)
    }
}
