// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A StateUI layout: its children's views placed by the host layer's arithmetic, each on its way to its place where
/// the layout moves (`TravelingPlaces`), its measurements kept until something in it changes.
@MainActor
class UIKitLayoutView: UIView, UIKitSteppable {
    /// What a reader's step performs, while the element says it is adjustable.
    var stepAction: ((AccessibilityAdjustment) -> Void)?

    override func accessibilityIncrement() { stepAction?(.increment) }

    override func accessibilityDecrement() { stepAction?(.decrement) }

    let measurements = MeasurementCache()

    /// How the children travel to their places, by the host layer's rule.
    let places = TravelingPlaces()

    private(set) var items: [UIKitLayoutChild] = []

    /// The views of children kept as they leave, by their mounts: drawn where they stood, and no item's; and every
    /// view the layout presents, by mount, in the order they stand.
    private(set) var leaving: [(mount: UInt64, view: UIView)] = []
    private var presented: [UInt64] = []

    /// What the layout says once it has placed its children: whoever reads a frame may have moved.
    var laidOut: (() -> Void)?

    /// The direction the children are laid out in.
    var direction = LayoutDirection.leftToRight {
        didSet { if direction != oldValue { setNeedsLayout() } }
    }

    /// What the layout paints of its own box, and whether it cuts what it shows to the box's outline.
    let box = UIKitBox()

    /// Whether a touch beside every child goes on to what stands under the layout.
    var passesBeside = false

    init() {
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitLayoutView is made in code")
    }

    /// Says the views of children kept as they leave, before the items are set: one kept no more is taken out, and
    /// the kept stand where they stood - no item's, so no layout pass places them.
    /// Design: docs/design/platforms/uikit/layout.md#a-view-kept-as-it-leaves
    func keep(_ leaving: [(mount: UInt64, view: UIView)], presented: [UInt64]) {
        for gone in self.leaving
        where !leaving.contains(where: { $0.view === gone.view }) && !items.contains(where: { $0.view === gone.view }) {
            gone.view.removeFromSuperview()
        }
        self.leaving = leaving
        self.presented = presented
    }

    /// The children, in the tree's order: views that left are taken out - but those kept as they leave - and new
    /// ones put in. Answers whether they differ from those it held.
    @discardableResult
    func setItems(_ items: [UIKitLayoutChild]) -> Bool {
        guard items.count != self.items.count || !zip(items, self.items).allSatisfy({ $0.arranges(like: $1) })
        else { return false }

        let hosts = [self, box.backdropView?.contentView]
        for gone in self.items
        where hosts.contains(where: { $0 === gone.view.superview }) && !items.contains(where: { $0.view === gone.view })
            && !leaving.contains(where: { $0.view === gone.view }) {
            gone.view.removeFromSuperview()
        }
        self.items = items
        standChildren()
        forgetMeasurements()
        setNeedsLayout()
        return true
    }

    /// Where the children stand: in the box's interactive glass, so a touch on them is the glass's as well - else in
    /// the layout, above its backdrop.
    /// Design: docs/design/platforms/uikit/drawing.md#interactive-glass
    var childrenHost: UIView {
        box.backdropView.flatMap { $0.holdsChildren ? $0.contentView : nil } ?? self
    }

    /// The views the layout holds beneath its children, back to front: its box's backdrop.
    var beneath: [UIView] { box.backdropView.map { [$0] } ?? [] }

    /// Stands each child in the children's host in the tree's order - what stands beneath them in the layout - then
    /// in the order the layout draws them (`orderChildren`).
    func standChildren() {
        let host = childrenHost
        let first = host === self ? beneath.count : 0
        for (index, item) in items.enumerated()
        where item.view.superview !== host || host.subviews.firstIndex(of: item.view) != first + index {
            take(item.view)
            host.insertSubview(item.view, at: first + index)
        }
        orderChildren()
    }

    /// Takes `view` to stand in this layout: one view stands in one layout, so the layout holding it lets it go, or the
    /// two would take it back in turn. Every way a layout stands a child goes through here.
    /// Design: docs/design/platforms/uikit/layout.md#one-view-one-layout
    func take(_ view: UIView) {
        if let former = Self.holding(view), former !== self { former.letGo(view) }
    }

    /// The layout holding `view` as one of its children - in itself, its box's glass or a pane of its own; nil for none.
    private static func holding(_ view: UIView) -> UIKitLayoutView? {
        var each = view.superview
        while let ancestor = each {
            if let layout = ancestor as? UIKitLayoutView { return layout.items.contains { $0.view === view } ? layout : nil }
            each = ancestor.superview
        }
        return nil
    }

    /// Lets go of `view`, another layout taking it: no item of this layout's names it any more.
    func letGo(_ view: UIView) {
        items.removeAll { $0.view === view }
        forgetMeasurements()
        setNeedsLayout()
    }

    /// Stands the children again where their host changed - the box's interactive glass came or went - their order
    /// otherwise left as it is.
    func followChildrenHost() {
        let host = childrenHost
        guard items.contains(where: { $0.view.superview !== host }) else { return }
        standChildren()
    }

    /// Orders the children back to front as the layout draws them: most in the tree's order, a child a shared
    /// transition carries last.
    func orderChildren() {
        standInDrawingOrder(placedBy: [])
    }

    /// Brings the children and the views kept as they leave to the front in the order the layout draws them, where
    /// they stand otherwise - a run's ranks where `placements` say them, each kept view after the one it stood after.
    /// Design: docs/design/host/layout.md#drawing-order
    func standInDrawingOrder(placedBy placements: [HostPlacement]) {
        var views: [UInt64: UIView] = [:]
        for item in items { views[item.mount] = item.view }
        for kept in leaving { views[kept.mount] = kept.view }
        let host = childrenHost
        let ordered = mountsInDrawingOrder(placedBy: placements).compactMap { views[$0] }.filter { $0.superview === host }
        stand(ordered, in: host)
    }

    func mountsInDrawingOrder(placedBy placements: [HostPlacement]) -> [UInt64] {
        let mounts = leaving.isEmpty ? items.map(\.mount) : presented
        return places.drawingOrder(of: mounts, kept: Set(leaving.map(\.mount)), placedBy: placements).map { mounts[$0] }
    }

    func stand(_ ordered: [UIView], in host: UIView) {
        let wanted = Set(ordered.map(ObjectIdentifier.init))
        guard host.subviews.filter({ wanted.contains(ObjectIdentifier($0)) }) != ordered else { return }
        for view in ordered { host.bringSubviewToFront(view) }
    }

    func forgetMeasurements() {
        measurements.invalidate()
    }

    /// The size the children ask for, offered `width`.
    func measuredSize(width: Double?, height: Double? = nil) -> Size {
        measurements.size(offering: width, height: height) { contentSize(width: width, height: height) }
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let measured = measuredSize(
            width: size.width.isFinite && size.width < .greatestFiniteMagnitude ? size.width : nil,
            height: size.height.isFinite && size.height < .greatestFiniteMagnitude ? size.height : nil)
        return CGSize(width: measured.width, height: measured.height)
    }

    /// What this layout's arithmetic asks for, offered `width`.
    func contentSize(width: Double?, height: Double? = nil) -> Size {
        .zero
    }

    /// How far below its top its first line of words rests, laid out `width` wide; nil for a layout that answers none.
    /// Design: docs/design/host/layout.md#a-first-baseline
    func firstBaseline(width: Double?) -> Double? {
        nil
    }

    /// Stands every child in `bounds`, by this layout's arithmetic.
    func arrange(in bounds: Rect) {}

    /// Whether child placement is driven directly by the user's hand.
    var placingUnderHand: Bool { false }

    /// The size the layout is bound for while its place travels: its children stand there meanwhile, as they will
    /// once it lands, its own box traveling around them. Design: docs/design/host/motion.md#a-layout-bound-for-a-size
    var arrangementRoom: CGSize? {
        didSet { if arrangementRoom != oldValue { setNeedsLayout() } }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        box.paint(on: self)
        followChildrenHost()
        let room = arrangementRoom ?? bounds.size
        places.begin(width: room.width, height: room.height, underHand: placingUnderHand)
        arrange(in: Rect(x: 0, y: 0, width: room.width, height: room.height))
        laidOut?()
    }

    /// The box's background, its outline's stroke, its shape, and whether it cuts what the layout shows to that
    /// shape.
    func setBox(background: MemberValue?, stroke: MemberValue?, width: Double?, shape: MemberValue?, clips: Bool) {
        box.set(background: background, stroke: stroke, width: width, shape: shape, clips: clips)
        box.paint(on: self)
        followChildrenHost()
    }

    /// A touch outside the shape the layout cuts to reaches nothing of it: UIKit tests a touch against the bounds.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        super.point(inside: point, with: event) && box.takes(point, in: bounds)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        let beside = hit === self || hit === box.backdropView || hit === box.backdropView?.contentView
        return passesBeside && beside ? nil : hit
    }

    /// Stands `item` at `place`, or on its way there.
    func place(_ item: UIKitLayoutChild, at place: Rect) {
        guard let placed = item.placed else {
            item.view.frame = CGRect(x: place.x, y: place.y, width: place.width, height: place.height)
            return
        }
        places.place(
            placed, mount: item.mount, at: place, values: item.values, natural: { item.size(offered: $0) },
            enter: item.enter)
    }
}
#endif
