// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A StateUI layout over a panel: GTK asks it to measure and allocate, and the host layer's arithmetic answers; it draws
/// its own box behind its children.
/// Design: docs/design/platforms/gtk/layout.md#a-layout-is-a-panel
@MainActor
class GTKLayoutView: GTKPanelView {
    /// The sizes measured since GTK last asked, by the width offered.
    let measurements = MeasurementCache()

    /// The children, in order.
    private(set) var items: [GTKLayoutChild] = []

    /// The direction the children are laid out in, the element's; a turn lays them out again.
    var direction = LayoutDirection.leftToRight {
        didSet { if direction != oldValue { invalidateMeasurements() } }
    }

    /// The layout's own box: what fills it, its outline, its shape and whether it cuts what it shows.
    struct Box: Equatable {
        var fill = GTKBrush.none
        var stroke = GTKBrush.none
        var width = 0.0
        var outline = BoxShape.rectangle
        var clips = false
    }

    /// The box as the element says it.
    private(set) var box = Box()

    /// The views the panel holds, in the order it draws them, back to front.
    private var held: [GTKView] = []

    /// The views of children kept as they leave: held after the items', each allocated where it stood; whether
    /// they changed since the panel last held its children.
    /// Design: docs/design/platforms/gtk/layout.md#a-view-kept-as-it-leaves
    private(set) var leaving: [GTKView] = []
    private var keptChanged = false

    /// The mounts of the views kept as they leave, in their order, and of every view the panel presents, in the
    /// order they stand.
    private(set) var keptMounts: [UInt64] = []
    private(set) var presented: [UInt64] = []

    /// Says the views of children kept as they leave, by their mounts, before the items are set: the panel holds
    /// them on, and lets go of one kept no more.
    /// Design: docs/design/platforms/gtk/layout.md#a-view-kept-as-it-leaves
    func keep(_ leaving: [(mount: UInt64, view: GTKView)], presented: [UInt64]) {
        (keptMounts, self.presented) = (leaving.map(\.mount), presented)
        let views = leaving.map(\.view)
        guard views.count != self.leaving.count || !zip(views, self.leaving).allSatisfy({ $0 === $1 })
        else { return }

        self.leaving = views
        keptChanged = true
    }

    /// Puts `items` in the panel, in order, where they differ from the children it holds; whether they did.
    @discardableResult
    func setItems(_ items: [GTKLayoutChild]) -> Bool {
        let changed = items.count != self.items.count
            || !zip(items, self.items).allSatisfy({ $0.arranges(like: $1) })
        guard changed || keptChanged else { return false }

        keptChanged = false
        if changed {
            self.items = items
            for item in items { item.view.placingLayout = self }
        }
        holdChildren()
        if changed { invalidateMeasurements() } else { gtk_widget_queue_allocate(widget) }
        return changed
    }

    /// The views the panel holds, in the order it draws them: every child's, unless a layout orders them.
    func heldViews() -> [GTKView] {
        items.map(\.view)
    }

    /// Holds the views `heldViews()` answers and, after them, those kept as they leave.
    func holdChildren() {
        let own = heldViews()
        setChildren(own + leaving.filter { kept in !own.contains { $0 === kept } })
    }

    /// What fills the box: a color or a brush; nil for nothing.
    override func setBackground(_ value: MemberValue?) {
        box.fill = GTKBrush(value)
        gtk_widget_queue_draw(widget)
    }

    /// The box's outline, its shape, and whether it cuts what the layout shows to that shape.
    func setOutline(stroke: MemberValue?, width: Double?, shape: MemberValue?, clips: Bool) {
        box.stroke = GTKBrush(stroke)
        box.width = BoxArithmetic.outlineWidth(stroke: stroke, width: width)
        box.outline = BoxArithmetic.outline(shape)
        box.clips = clips
        gtk_widget_set_overflow(widget, clips ? GTK_OVERFLOW_HIDDEN : GTK_OVERFLOW_VISIBLE)
        gtk_widget_queue_draw(widget)
    }

    /// Draws the box - the fill inside the outline, the outline's stroke inside its edge - then the children, cut to
    /// the outline where the box clips.
    /// Design: docs/design/platforms/gtk/drawing.md#a-layouts-box
    override func draw(_ snapshot: OpaquePointer, width: Double, height: Double) {
        let bounds = graphene_rect_t(
            origin: graphene_point_t(x: 0, y: 0), size: graphene_size_t(width: Float(width), height: Float(height)))
        var outline = box.outline.rounded(bounds)
        let rounded = box.outline != .rectangle

        if box.fill != .none {
            if rounded { gtk_snapshot_push_rounded_clip(snapshot, &outline) }
            box.fill.paint(snapshot, bounds)
            if rounded { gtk_snapshot_pop(snapshot) }
        }
        if box.width > 0, let color = box.stroke.firstColor {
            var widths: [Float] = Array(repeating: Float(box.width), count: 4)
            var colors: [GdkRGBA] = Array(repeating: color, count: 4)
            gtk_snapshot_append_border(snapshot, &outline, &widths, &colors)
        }

        if box.clips { gtk_snapshot_push_rounded_clip(snapshot, &outline) }
        drawBeneathChildren(snapshot)
        drawChildren(snapshot)
        if box.clips { gtk_snapshot_pop(snapshot) }
    }

    /// Draws what the layout stands between its box and its children: nothing of most.
    func drawBeneathChildren(_ snapshot: OpaquePointer) {}

    /// Holds `views` in the panel in this order, the one it draws them in.
    func setChildren(_ views: [GTKView]) {
        guard views.count != held.count || !zip(views, held).allSatisfy({ $0 === $1 }) else { return }

        for gone in held where !views.contains(where: { $0 === gone }) && gtk_widget_get_parent(gone.widget) == widget {
            gtk_widget_unparent(gone.widget)
        }
        var previous: GTKWidget?
        for view in views {
            if let parent = gtk_widget_get_parent(view.widget), parent != widget { gtk_widget_unparent(view.widget) }
            gtk_widget_insert_after(view.widget, widget, previous)
            view.wasInserted()
            previous = view.widget
        }
        held = views
    }

    /// Forgets the kept sizes and asks GTK to measure again.
    func invalidateMeasurements() {
        forgetMeasurements()
        invalidateMeasure()
    }

    /// Forgets the sizes this layout keeps.
    func forgetMeasurements() {
        measurements.invalidate()
    }

    /// StateUI can offer both dimensions together when this panel sits inside another layout.
    override func measure(width: Double?, height: Double?) -> Size {
        guard let height else { return super.measure(width: width, height: nil) }
        return measurements.size(offering: width, height: height) { contentSize(width: width, height: height) }
    }

    /// Asks the arithmetic for GTK's requested axis with `forSize` as the offer on the other axis.
    /// Design: docs/design/platforms/gtk/layout.md#measured-per-axis
    override func measure(across: Bool, forSize: Int32) -> Double {
        forgetMeasurements()
        let offered: Double? = forSize >= 0 ? Double(forSize) : nil
        if across {
            return measurements.size(offering: nil, height: offered) { contentSize(width: nil, height: offered) }.width
        }
        return measurements.size(offering: offered) { contentSize(width: offered) }.height
    }

    /// Answers GTK's allocation: places every child in the room the layout is bound for, else in `width` by
    /// `height`, inside the allocation.
    override func allocate(width: Double, height: Double) {
        GTKView.allocating += 1
        defer { GTKView.allocating -= 1 }
        let room = arrangementRoom ?? Size(width: width, height: height)
        arrange(in: Rect(x: 0, y: 0, width: room.width, height: room.height))
        // GTK draws only what a pass allocated: a view kept as it leaves is no item's, and stands where it stood.
        for view in leaving {
            if let place = view.placed { view.layout(place) }
        }
    }

    /// The size the layout is bound for while its place travels: its children stand there meanwhile, as they will
    /// once it lands, its own box traveling around them. Design: docs/design/host/motion.md#a-layout-bound-for-a-size
    private(set) var arrangementRoom: Size?

    override func travels(to destination: Rect?) {
        arrangementRoom = destination.map { Size(width: $0.width, height: $0.height) }
    }

    /// The room the children take for the width offered.
    func contentSize(width: Double?, height: Double? = nil) -> Size {
        .zero
    }

    /// Places the children in `bounds`.
    func arrange(in bounds: Rect) {}
}
