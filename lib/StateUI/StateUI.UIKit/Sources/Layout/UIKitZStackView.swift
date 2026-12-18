// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A ZStack: its children one over another, each in its area (`ZStackArithmetic`), or where a custom layout's
/// placement run puts it.
/// Design: docs/design/platforms/uikit/drawing.md#a-placed-child
@MainActor
class UIKitZStackView: UIKitLayoutView {
    private(set) lazy var localDropTarget = UIKitLocalDropTarget(surface: self)
    private var localDropInteraction: UIDropInteraction?
    /// Whether the surface's proposal refuses the value where it is dragged now: UIKit marks the preview forbidden.
    var refusesLocalValue = false

    func takeLocalValues(_ take: Bool) {
        if take, localDropInteraction == nil {
            let interaction = UIDropInteraction(delegate: localDropTarget)
            addInteraction(interaction)
            localDropInteraction = interaction
        } else if !take, let interaction = localDropInteraction {
            removeInteraction(interaction)
            localDropInteraction = nil
        }
    }

    /// The placement a state drives, one per child; nil while each child stands in its own area.
    var placements: HostPlacements? {
        didSet {
            guard placements != oldValue else { return }
            orderChildren()
            guard !takingRun else { return }
            // A run moving on stands its children at once in the room it last stood them in: nothing around is measured.
            if let run = placements, !run.places.isEmpty, oldValue?.places.isEmpty == false,
               let room = runRoom {
                apply(run, in: room)
            } else {
                forgetMeasurements()
                setNeedsLayout()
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
        didSet {
            guard padding != oldValue else { return }
            forgetMeasurements()
            setNeedsLayout()
        }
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
        for item in items {
            item.drawing?.placement = nil
            item.drawing?.placedOpacity = 1
        }
        let places = ZStackArithmetic.places(of: items, in: bounds, padding: padding, direction: direction)
        for (item, place) in zip(items, places) {
            if let place { self.place(item, at: place) }
        }
    }

    /// The children back to front as the run ranks them, or in their order without one: a touch reaches the front
    /// one first.
    override func orderChildren() {
        standInDrawingOrder(placedBy: placements?.places ?? [])
    }

    /// Stands each child where the run says, drawn as it says.
    private func apply(_ placements: HostPlacements, in room: Rect) {
        let places = placements.places
        let count = min(items.count, places.count)
        for index in 0..<count {
            let placement = places[index]
            let item = items[index]
            item.drawing?.placement = placements.drawing(of: index)
            item.drawing?.placedOpacity = placement.drawnOpacity
            item.placed?.placedFrame = placements.place(of: index, in: room)
            (item.view as? UIKitGridView)?.setShadeOpacity(placement.drawnShade)
        }
        for item in items[count...] {
            item.drawing?.placement = nil
            item.drawing?.placedOpacity = 1
        }
    }
}
#endif
