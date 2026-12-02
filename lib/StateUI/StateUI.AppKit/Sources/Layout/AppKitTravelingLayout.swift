// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A layout whose children animate to the places a patch gives them.
/// It begins each arrangement with `beginArrangement()` and hands every child's place to `place(_:at:)`.
/// Design: docs/design/host/motion.md#layout-motion
@MainActor
class AppKitTravelingLayout: AppKitPanelView, AppKitDirectedLayout {
    /// The direction the children are laid out in; a turn lays them out again.
    var direction = LayoutDirection.leftToRight {
        didSet { if direction != oldValue { needsLayout = true } }
    }

    /// The layout's own box: its background and outline on its shape, and its cut.
    let box = AppKitBox()

    /// How the children travel to their places, by the host layer's rule.
    let places = TravelingPlaces()

    /// The views it presents, in the tree's order - its items' and those kept as they leave - as they last came; and
    /// the mounts of those kept.
    var presented: [NSView] = []
    var keptMounts: [ObjectIdentifier: UInt64] = [:]

    /// Draws the children again as the layout draws them; a layout of no order of its own keeps the tree's.
    func orderChildren() {}

    /// Stands the subviews as the layout draws them: the tree's order, a run's ranks where `placements` say them,
    /// each view kept as it leaves after the one it stood after, a view a shared transition carries last.
    /// Design: docs/design/host/layout.md#drawing-order
    func standInDrawingOrder(of items: [AppKitLayoutChild], placedBy placements: [HostPlacement]) {
        replaceSubviews(with: viewsInDrawingOrder(of: items, placedBy: placements) { view, _ in view })
    }

    func viewsInDrawingOrder(
        of items: [AppKitLayoutChild], placedBy placements: [HostPlacement], showing: (NSView, UInt64) -> NSView
    ) -> [NSView] {
        var mounts = keptMounts
        for item in items { mounts[ObjectIdentifier(item.view)] = item.mount }
        let presentedMounts = presented.map { mounts[ObjectIdentifier($0)] ?? 0 }
        let order = places.drawingOrder(of: presentedMounts, kept: Set(keptMounts.values), placedBy: placements)
        return order.map { showing(presented[$0], presentedMounts[$0]) }
    }

    override func layout() {
        super.layout()
        box.clip(self)
    }

    /// A plain box is its layer's color, with no backing store; only a drawn one draws.
    override var wantsUpdateLayer: Bool { !box.draws }

    override func updateLayer() {
        // A box drawn before leaves its picture in the layer, over the color; none is drawn now.
        // Design: docs/design/platforms/appkit/views.md#a-box-that-stops-drawing
        layer?.contents = nil
        layer?.backgroundColor = box.layerColor
    }

    /// The whole of the view under a transform, which AppKit leaves out of what it takes for visible.
    override var visibleRect: NSRect { drawnRect(visible: super.visibleRect) }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        box.draw(in: bounds)
    }

    /// The size the layout is bound for while its place travels: its children stand there meanwhile, as they will
    /// once it lands, its own box traveling around them. Design: docs/design/host/motion.md#a-layout-bound-for-a-size
    var arrangementRoom: NSSize? {
        didSet { if arrangementRoom != oldValue { needsLayout = true } }
    }

    /// Where the children are arranged: the room the layout is bound for, else its bounds.
    var arrangementBounds: NSRect {
        arrangementRoom.map { NSRect(origin: .zero, size: $0) } ?? bounds
    }

    /// Starts an arrangement, deciding once for every child how it is placed.
    func beginArrangement(underHand: Bool = false) {
        places.begin(width: Double(arrangementBounds.width), height: Double(arrangementBounds.height), underHand: underHand)
    }

    /// Stands `item` at `frame`, or on its way there; an item no element places arrives at once.
    func place(_ item: AppKitLayoutChild, at frame: NSRect) {
        guard let placed = item.placed else {
            item.view.frame = frame
            return
        }
        places.place(
            placed, mount: item.mount, at: frame.placed, values: item.values,
            natural: { item.size(offered: nil) }, enter: item.enter)
    }
}

extension NSRect {
    /// This rectangle as StateUI's `Rect`.
    var placed: Rect { Rect(x: minX, y: minY, width: width, height: height) }

    /// StateUI's `Rect` as a native rectangle.
    init(placed rect: Rect) {
        self.init(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
    }
}

/// A layout that lays its children out left to right, or right to left turned about its middle.
/// Design: docs/design/host/layout.md#right-to-left
@MainActor
protocol AppKitDirectedLayout: NSView {
    /// The direction the children are laid out in, the element's.
    var direction: LayoutDirection { get set }
}

#endif
