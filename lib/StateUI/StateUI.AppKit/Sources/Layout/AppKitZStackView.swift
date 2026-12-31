// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A ZStack: its children one over another, each in its area, or where a custom layout's placements put it.
@MainActor
class AppKitZStackView: AppKitTravelingLayout, AppKitWidthConstrainedMeasuring,
    AppKitMeasurementCaching {
    let measurements = MeasurementCache()
    var placements: HostPlacements? {
        didSet {
            guard !takingRun else { return }
            // A run moving on stands its children at once in the room it last stood them in, so its frame reads them there.
            guard let run = placements, !run.places.isEmpty, oldValue?.places.isEmpty == false, runRoom == bounds.size
            else { return needsLayout = true }
            if run != oldValue { apply(run) }
        }
    }

    /// The room the run last stood its children in.
    private var runRoom: NSSize?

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

    private var items: [AppKitLayoutChild] = []

    /// The element this ZStack stands, where an inset chain may run through it - an inset's, a scope's; nil for any
    /// other.
    weak var chainElement: MountedElement?

    /// What an inset's layer draws while content passes under it; nil until any does.
    private(set) var insetGround: AppKitInsetGround?

    /// Shows `ground` under the inset; none for nil.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func showGround(_ ground: InsetGround?) {
        guard ground != nil || insetGround != nil else { return }
        let shown = insetGround ?? AppKitInsetGround()
        if insetGround == nil {
            addSubview(shown.blur, positioned: .below, relativeTo: subviews.first { !($0 is any AppKitBackdrop) })
            insetGround = shown
            orderChildren()
        }
        shown.show(ground, in: window)
    }

    override var isFlipped: Bool { true }
    private(set) var takesLocalValues = false

    func takeLocalValues(_ take: Bool) {
        guard take != takesLocalValues else { return }
        takesLocalValues = take
        if take { registerForDraggedTypes([.localValue]) } else { unregisterDraggedTypes() }
    }

    /// Whether the surface's proposal refuses the value where it is dragged now: let go there, the picture slides back.
    var refusesLocalValue = false

    /// What the surface answers a drag of `source`'s part where it stands now: nothing where its proposal refuses the
    /// value, else a move of a part a view of its own carries.
    func dropAnswer(for source: AppKitDragSource?) -> NSDragOperation {
        refusesLocalValue ? [] : AppKitDragSource.operation(of: source, in: self)
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        dropAnswer(for: sender.draggingSource as? AppKitDragSource)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        dropAnswer(for: sender.draggingSource as? AppKitDragSource)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        !AppKitDragSource.operation(sender, in: self).isEmpty
    }

    func setItems(_ items: [AppKitLayoutChild]) {
        setItems(items, presenting: items.map(\.view))
    }

    /// Takes `items` to measure and place, and `views` - theirs, and those of children kept as they leave - as its
    /// subviews in that order: a view no item names stands where it stood.
    /// Design: docs/design/platforms/appkit/views.md#a-view-kept-as-it-leaves
    func setItems(_ items: [AppKitLayoutChild], presenting views: [NSView]) {
        presented = views
        let same = AppKitLayoutChild.sameArrangement(self.items, items)
        if !same { self.items = items }
        orderChildren()
        if !same { invalidateMeasurements() }
    }

    /// A ZStack draws its children as its run ranks them, else in the tree's order, a child a shared entry carries
    /// last. Turned in place, a child taken out and put back leaves the window, and a gesture under way on it is
    /// cancelled: the order is stood again only where it moved. Design: docs/design/platforms/appkit/views.md#a-child-turned-in-place
    override func orderChildren() {
        let children = viewsInDrawingOrder(of: items, placedBy: placements?.places ?? []) { view, _ in view }
        replaceSubviews(with: children + (insetGround.map { [$0.line] } ?? []))
    }

    override var intrinsicContentSize: NSSize {
        fittingContentSize(width: nil)
    }

    /// The room its neediest child needs for the width offered - wrapped words as tall as that width makes
    /// them: measured once for each width and kept until something under it changes.
    func fittingContentSize(width availableWidth: CGFloat?) -> NSSize {
        fittingContentSize(width: availableWidth, height: nil)
    }

    func fittingContentSize(width availableWidth: CGFloat?, height: CGFloat?) -> NSSize {
        measurements.size(offering: availableWidth, height: height) { measuredContentSize(width: availableWidth, height: height) }
    }

    private func measuredContentSize(width: CGFloat?, height: CGFloat?) -> NSSize {
        if let element = chainElement, let size = element.insetChainSize(
            width: width.map(Double.init), height: height.map(Double.init),
            measure: Self.measure) {
            return NSSize(size)
        }
        return NSSize(ZStackArithmetic.size(
            of: items, padding: padding, width: width.map(Double.init), height: height.map(Double.init),
            isCustomLayout: isCustomLayout, program: programSize))
    }

    override func layout() {
        super.layout()
        defer { onLaidOut?() }

        // On an inset chain's path: each view on it in the whole room, each layer at its band's place, the content by
        // its own sizing and alignment in the room left it - one operation for every holder.
        // Design: docs/design/host/layout.md#an-inset-chain
        // In the room it is bound for, as a traveling layout arranges: the chain's places and clearance alike.
        if let element = chainElement, let chain = element.insetChainToPlaceChildren(
            in: arrangementBounds.placed, measure: Self.measure) {
            beginArrangement()
            element.placesChildren(by: chain)
            for item in items {
                let child = element.arrangedChild(mount: item.mount)
                let place = child.flatMap(chain.frame(of:))
                if let place { self.place(item, at: NSRect(placed: place)) } else { drawUnplaced(item) }
            }
            return
        }

        if let asked = placementInRoom?(Size(bounds.size)), asked != placements {
            takingRun = true
            placements = asked
            takingRun = false
        }
        if let run = placements, !run.places.isEmpty {
            apply(run)
            runRoom = bounds.size
            return
        }

        beginArrangement()
        for item in items { drawUnplaced(item) }
        let places = ZStackArithmetic.places(
            of: items, in: arrangementBounds.placed, padding: padding, direction: direction)
        for (item, place) in zip(items, places) {
            if let place { self.place(item, at: NSRect(placed: place)) }
        }
    }

    private func apply(_ placements: HostPlacements) {
        let places = placements.places
        let count = min(items.count, places.count)
        orderChildren()

        for index in 0..<count {
            let placement = places[index]
            let item = items[index]
            item.view.frame = NSRect(placed: placements.place(of: index, in: bounds.placed))
            (item.view as? AppKitGridView)?.setShadeOpacity(placement.drawnShade)
            item.drawing?.placement = placements.drawing(of: index)
            item.drawing?.placedOpacity = placement.drawnOpacity
        }
        for item in items[count...] { drawUnplaced(item) }
    }

    /// A child the run places nothing for is drawn by its own values alone.
    private func drawUnplaced(_ item: AppKitLayoutChild) {
        item.drawing?.placement = nil
        item.drawing?.placedOpacity = 1
    }
}

extension AppKitZStackView {
    /// `element`'s size as its view measures in a proposal of `width` and `height`, by its own layout values.
    static func measure(_ element: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        guard let view = element.appKit.view else { return .zero }
        return AppKitLayoutChild(view: view, values: element.layoutValues).size(offered: width, height: height)
    }
}
#endif
