// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A ZStack: its children one over another, each in its area, or where a custom layout's placements put it.
/// Design: docs/design/platforms/winui/drawing.md#a-placed-child
@MainActor
final class WinUIZStackView: WinUITravelingLayout {
    /// The placement a state drives, one per child; nil while each child stands in its own area.
    var placements: HostPlacements? {
        didSet {
            guard placements != oldValue else { return }
            orderChildren()
            guard !takingRun else { return }

            // A run moving on asks only for an arrangement in the room it last stood its children in: nothing around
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

    /// The room inside the ZStack's own edge, in DIPs.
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


    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        ZStackArithmetic.size(
            of: items, padding: padding, width: width, height: height,
            isCustomLayout: isCustomLayout, program: programSize)
    }

    override func arrange(in bounds: Rect) {
        defer { onLaidOut?() }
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

    /// Stands each child where the run says, drawn as it says: at once inside a pass, and between passes in the
    /// arrangement each place asks for.
    private func apply(_ placements: HostPlacements, in room: Rect) {
        let places = placements.places
        let count = min(items.count, places.count)
        for index in 0..<count {
            let placement = places[index]
            let view = items[index].view
            view.layout(placements.place(of: index, in: room))
            view.setPlacedDrawing(placements.drawing(of: index), opacity: placement.drawnOpacity)
            (view as? WinUIGridView)?.setShadeOpacity(placement.drawnShade)
        }
        for item in items[count...] { item.view.setPlacedDrawing(nil, opacity: 1) }
    }
}
