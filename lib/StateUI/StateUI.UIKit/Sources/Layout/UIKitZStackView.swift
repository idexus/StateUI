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

    /// The element this ZStack stands, where an inset chain may run through it - an inset's, a scope's; nil for any
    /// other.
    weak var chainElement: MountedElement?

    /// What an inset's layer draws while content passes under it; nil until any does.
    private(set) var insetGround: UIKitInsetGround?
    private var toldGround: InsetGround?

    /// Shows `ground` under the inset, but where UIKit draws the edge of the scroller passing there itself.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func showGround(_ ground: InsetGround?) {
        toldGround = ground
        drawGround()
    }

    /// Draws the ground last told, or leaves it to UIKit: again as a scroller comes to pass under the inset or goes.
    func drawGround() {
        let drawn = UIKitScrollEdges.shown(under: self) == nil ? toldGround : nil
        guard drawn != nil || insetGround != nil else { return }
        let shown = insetGround ?? UIKitInsetGround()
        if insetGround == nil {
            insertSubview(shown.blur, at: beneath.count)
            addSubview(shown.line)
            insetGround = shown
        }
        shown.show(drawn)
    }

    override var beneath: [UIView] { super.beneath + (insetGround.map { [$0.blur] } ?? []) }

    /// The space UIKit puts between two views: an inset's spacing where it says none.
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
            in: bounds, standardSpacing: Self.standardSpacing, measure: Self.measure) {
            element.placesChildren(by: chain)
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
        if let line = insetGround?.line, subviews.last !== line { bringSubviewToFront(line) }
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
extension UIKitZStackView {
    /// `element`'s size as its view measures in a proposal of `width` and `height`, by its own layout values.
    static func measure(_ element: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        guard let view = element.uiKit.view else { return .zero }
        return UIKitLayoutChild(view: view, values: element.layoutValues).size(offered: width, height: height)
    }
}
#endif
