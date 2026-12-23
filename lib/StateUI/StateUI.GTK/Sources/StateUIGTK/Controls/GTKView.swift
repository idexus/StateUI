// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A GTK widget Swift holds, and the number its signals name it by.
/// Design: docs/design/platforms/gtk/c-api.md#a-view-and-its-number
@MainActor
class GTKView {
    /// The widget, held until this is released.
    let widget: GTKWidget

    /// The number the widget's signals hand back.
    let number: Int64

    /// The layout that places this view, which a place written between passes asks to allocate again.
    weak var placingLayout: GTKLayoutView?

    /// Where the view was last placed in its parent; nil before its first place.
    var placed: Rect?

    /// How the view's own properties move, turn and scale it.
    var transform = HostDrawingTransform.identity

    /// How a placing layout's run draws the view over its own transform, and how opaque; nil while none does.
    var placedDrawing: HostDrawingTransform?
    private(set) var placedOpacity = 1.0

    /// How opaque the view's own property draws it, and whether it shows, as the host last wrote them.
    private(set) var opacity = 1.0
    private(set) var isShown = true

    /// What assistive technology meets of the view, as the host last wrote it; nil before the element said any.
    var accessibility: AccessibilityDescription?

    /// The words the view shows of itself, which name it where it is a heading; nil where it shows none.
    var shownWords: String? { nil }

    /// Whether GTK names the view by the label it is given alone, its shown words not reaching it: libadwaita's split
    /// button, whose main part the split names.
    var namesByItsLabel: Bool { false }

    /// The widget assistive technology meets as the view: its own, or the control a composed view shows.
    var presentedControl: GTKWidget { widget }

    var localDropController: OpaquePointer?
    /// Whether the surface's proposal refuses the value where it is dragged now: GTK shows its no-drop cursor.
    var refusesLocalValue = false

    /// The controllers the view listens through, and what hears them; nil while it listens for nothing.
    private(set) var listening: GTKListening?

    /// The widget a hand over the view is measured in, as the host layer names it (`MountedElement.handSpace`).
    var handSpace: (() -> GTKWidget?)? {
        didSet { listening?.handSpace = handSpace }
    }

    /// The view's drags, once it offers or takes one.
    private(set) var dragAndDrop: GTKDragAndDrop?
    private var onHeard: ((HeardInput) -> Bool)?

    /// What hears the keyboard come into the view and leave it, and the controller telling it; nil while none does.
    private var onFocusChanged: ((Bool) -> Void)?
    private var focusController: OpaquePointer?

    /// The room between the view's edge and its content, as the tree says it, and the style sheet's class giving
    /// it - its start at the side the view's direction starts from.
    private var padding: Insets?
    private var paddingClass: String?

    /// The color the view's accent is drawn in, as the host last wrote it, and its class; nil for the platform's.
    private(set) var tint: GdkRGBA?
    private var tintClass: String?

    /// The class of the host's style sheet that fills the view's box; nil for none.
    private var fillClass: String?

    /// Where the view draws the platform's accent, as a selector after its own (`GTKStyleSheet.tint`); nil for its
    /// words and marks.
    var accent: String? { nil }

    /// The menu the view offers where the user asks for one; nil for none.
    var contextMenu: GTKContextMenu? {
        didSet { if contextMenu !== oldValue { oldValue?.remove() } }
    }

    private static let live = LiveViews<GTKView>()

    /// Takes the next number and holds the widget `make` makes, handed that number.
    init(_ make: (_ number: Int64) -> GTKWidget?) {
        number = Self.live.reserve()
        guard let widget = make(number) else { fatalError("GTK made no widget") }
        self.widget = widget
        g_object_ref_sink(widget)
        Self.live.hold(self, as: number)
    }

    /// Lets go of the widget, taking it out of a StateUI panel; any other parent - a viewport, a window - is the
    /// owner of its child, and takes it out itself.
    isolated deinit {
        Self.live.release(number)
        contextMenu?.remove()
        if let parent = gtk_widget_get_parent(widget), GTKPanel.holds(parent) { gtk_widget_unparent(widget) }
        g_object_unref(widget)
    }

    /// The live view a signal names; nil once it has left.
    static func find(_ number: Int64) -> GTKView? {
        live.find(number)
    }

    /// How many views Swift holds - what a test counts to see every one let go.
    static var liveCount: Int { live.count }

    /// Connects `handler` to the widget's `signal`, handing it this view's number.
    func connect(_ signal: String, _ handler: GTKSignalHandler) {
        connectSignal(UnsafeMutableRawPointer(widget), signal, number: number, handler)
    }

    /// Connects `handler` to the widget's `notify::<property>`, handing it this view's number.
    func notify(_ property: String, _ handler: GTKArgumentHandler) {
        connectNotify(UnsafeMutableRawPointer(widget), property, number: number, handler)
    }

    /// What fills the view's box, under its whole frame: a color, or a brush's first color; nil for nothing.
    /// Design: docs/design/platforms/gtk/drawing.md#a-views-background
    func setBackground(_ value: MemberValue?) {
        swapClass(&fillClass, to: GTKBrush(value).firstColor.map(GTKStyleSheet.fill))
    }

    /// Takes class `current` off `target` - the view's widget where nil - and puts `wanted` on it, where they differ.
    func swapClass(_ current: inout String?, to wanted: String?, on target: GTKWidget? = nil) {
        guard wanted != current else { return }
        let target = target ?? widget
        if let current { gtk_widget_remove_css_class(target, current) }
        if let wanted { gtk_widget_add_css_class(target, wanted) }
        current = wanted
    }

    // MARK: - What every view takes

    /// Draws the view's accent in `tint`; nil for the platform's.
    /// Design: docs/design/platforms/gtk/controls.md#a-controls-accent
    func setTint(_ tint: MemberValue?) {
        self.tint = tint.flatMap(GTKBrush.rgba)
        swapClass(&tintClass, to: self.tint.map { GTKStyleSheet.tint($0, on: accent) })
    }

    /// Lays the view out, and writes its words, in `direction` - a field's and a stepper's through the text they
    /// edit by.
    /// Design: docs/design/platforms/gtk/layout.md#right-to-left
    func setDirection(_ direction: GtkTextDirection) {
        gtk_widget_set_direction(widget, direction)
        if padding != nil { showPadding() }
        guard g_type_check_instance_is_a(widget.of(GTypeInstance.self), gtk_editable_get_type()) != 0,
              let words = gtk_editable_get_delegate(widget.opaque) else { return }
        gtk_widget_set_direction(UnsafeMutablePointer(words), direction)
    }

    func setShown(_ shown: Bool) {
        isShown = shown
        gtk_widget_set_visible(widget, shown ? 1 : 0)
    }

    /// Whether the view stands only to be measured: a widget not visible measures nothing in GTK, so it stays visible and
    /// its parent maps it not - drawn nowhere, reached by nothing - and is read by nobody.
    /// Design: docs/design/platforms/gtk/layout.md#a-view-only-measured
    func setMeasuredOnly(_ only: Bool) {
        guard only != isMeasuredOnly else { return }
        isMeasuredOnly = only
        gtk_widget_set_child_visible(widget, only ? 0 : 1)
        Self.hideFromReaders(widget, only)
    }

    /// The view was put in a panel, GTK mapping again whatever leaves its parent: one only measured stays unmapped.
    func wasInserted() {
        if isMeasuredOnly { gtk_widget_set_child_visible(widget, 0) }
    }
    private var isMeasuredOnly = false

    /// Keeps `widget`, and what it holds, out of what assistive technology reads, or lets it be read again.
    static func hideFromReaders(_ widget: GTKWidget, _ hides: Bool) {
        var state = GTK_ACCESSIBLE_STATE_HIDDEN
        var hidden = GValue()
        g_value_init(&hidden, g_type_from_name("gboolean"))
        g_value_set_boolean(&hidden, hides ? 1 : 0)
        gtk_accessible_update_state_value(OpaquePointer(widget), 1, &state, &hidden)
        g_value_unset(&hidden)
    }

    /// How opaque the view's own property draws it, under a placing run's opacity; written only where it differs.
    func setOpacity(_ opacity: Double) {
        guard opacity != self.opacity else { return }
        self.opacity = opacity
        gtk_widget_set_opacity(widget, opacity * placedOpacity)
    }

    /// How a placing layout's run draws the view, and how opaque, over its own; nil draws it as its own say.
    func setPlacedDrawing(_ drawing: HostDrawingTransform?, opacity: Double) {
        guard drawing != placedDrawing || opacity != placedOpacity else { return }
        placedDrawing = drawing
        placedOpacity = opacity
        gtk_widget_set_opacity(widget, self.opacity * opacity)
        if let placingLayout { gtk_widget_queue_allocate(placingLayout.widget) }
    }

    /// Whether clicks and touches go through the view to what is behind it.
    func setIgnoresInput(_ ignores: Bool) {
        gtk_widget_set_can_target(widget, ignores ? 0 : 1)
    }

    /// The room between the view's edge and its content, as a class of the host's style sheet; nil for none.
    func setPadding(_ insets: Insets?) {
        padding = insets
        showPadding()
    }

    /// The padding's class, its sides by the direction the view lays out in.
    /// Design: docs/design/host/layout.md#right-to-left
    private func showPadding() {
        let rightToLeft = gtk_widget_get_direction(widget) == GTK_TEXT_DIR_RTL
        let direction: LayoutDirection = rightToLeft ? .rightToLeft : .leftToRight
        let wanted = padding.flatMap { $0 == Insets(0) ? nil : GTKStyleSheet.padding($0.sides(in: direction)) }
        guard wanted != paddingClass else { return }
        if let paddingClass { gtk_widget_remove_css_class(widget, paddingClass) }
        if let wanted { gtk_widget_add_css_class(widget, wanted) }
        paddingClass = wanted
    }

    func setEnabled(_ enabled: Bool) {
        gtk_widget_set_sensitive(widget, enabled ? 1 : 0)
    }

    /// The words GTK shows over the widget while the pointer rests on it; nil shows none.
    func setTooltip(_ text: String?) {
        gtk_widget_set_tooltip_text(widget, text)
    }

    /// Asks GTK to measure this widget again, and every widget above it.
    func invalidateMeasure() {
        gtk_widget_queue_resize(widget)
    }

    /// Where the view's place travels (`PlacedView`); nothing of most views' follows it.
    func travels(to destination: Rect?) {}

    /// The frame the view's words stand in while its box travels, in its own coordinates (`PlacedView`); most views
    /// lay out no words of their own and stand none. Design: docs/design/host/motion.md#words-on-the-way
    var wordsFrame: Rect? {
        get { nil }
        set {}
    }

    /// Whether the view stands its words in the frame the host layer gives it while its box travels.
    var takesWordsFrame: Bool { false }

    /// The widget's size for the room offered, in logical pixels; nil offers any. Its natural width, no wider
    /// than offered nor narrower than its least, and its natural height for that width.
    /// Design: docs/design/platforms/gtk/layout.md#measuring-a-widget
    func measure(width: Double?, height: Double?) -> Size {
        var least: Int32 = 0
        var natural: Int32 = 0
        gtk_widget_measure(widget, GTK_ORIENTATION_HORIZONTAL, -1, &least, &natural, nil, nil)
        var measuredWidth = Double(natural)
        if let width { measuredWidth = max(Double(least), min(measuredWidth, width.rounded(.down))) }

        gtk_widget_measure(widget, GTK_ORIENTATION_VERTICAL, Int32(measuredWidth), &least, &natural, nil, nil)
        return Size(width: measuredWidth, height: Double(natural))
    }

    /// How far below its top its first line of words rests, measured `width` wide, as GTK measures a widget's
    /// natural baseline - at no width where GTK cannot hold the one measured; nil for a widget with none.
    func firstBaseline(width: Double?) -> Double? {
        let measured = GeometryArithmetic.pixels(measure(width: width, height: nil).width) ?? -1
        var (least, natural, leastBaseline, naturalBaseline): (Int32, Int32, Int32, Int32) = (0, 0, -1, -1)
        gtk_widget_measure(
            widget, GTK_ORIENTATION_VERTICAL, measured, &least, &natural, &leastBaseline, &naturalBaseline)
        return naturalBaseline >= 0 ? Double(naturalBaseline) : nil
    }

    /// Where the view's top left corner stands in its window as GTK computes it, the transforms on it and above it
    /// in; nil while it stands in no window.
    var cornerAsDrawn: Point? {
        gtk_widget_get_root(widget).map { Self.origin(of: widget, in: GTKWidget($0)) }
    }

    /// Where the view stands, in logical pixels: its frame in its parent, its laid-out `corner` in the window - GTK's
    /// own where none is given - and that corner from where its page's `safeArea` begins, the window's own corner on no
    /// page; nil while it stands in no window or no layout has placed it yet.
    /// Design: docs/design/platforms/gtk/layout.md#where-a-view-stands
    func frameReport(corner: Point?, safeArea: Point?) -> [Double]? {
        guard let root = gtk_widget_get_root(widget).map(GTKWidget.init), isLaidOut else { return nil }
        return MountedElement.frameNumbers(
            place: placedFrame, corner: corner ?? Self.origin(of: widget, in: root), content: safeArea ?? Point(x: 0, y: 0))
    }

    /// Whether a layout has placed the view: StateUI's, or GTK's allocation giving it a size.
    private var isLaidOut: Bool {
        MountedElement.isLaidOut(
            placed: placed != nil, width: Double(gtk_widget_get_width(widget)),
            height: Double(gtk_widget_get_height(widget)))
    }

    private static func origin(of widget: GTKWidget, in root: GTKWidget) -> Point {
        let border = boxOrigin(of: widget)
        var from = graphene_point_t(x: Float(border.x), y: Float(border.y))
        var to = graphene_point_t()
        guard gtk_widget_compute_point(widget, root, &from, &to) != 0 else { return Point(x: 0, y: 0) }
        return Point(x: Double(to.x), y: Double(to.y))
    }

    /// The border box's top left in GTK's content coordinates.
    static func boxOrigin(of widget: GTKWidget) -> Point {
        let box = borderBox(of: widget)
        return Point(x: box.x, y: box.y)
    }

    /// The border box in GTK's content coordinates: its corner the border's and padding's insets back from nought.
    static func borderBox(of widget: GTKWidget) -> Rect {
        var box = graphene_rect_t()
        guard gtk_widget_compute_bounds(widget, widget, &box) != 0 else { return Rect(x: 0, y: 0, width: 0, height: 0) }
        return Rect(
            x: Double(box.origin.x), y: Double(box.origin.y), width: Double(box.size.width),
            height: Double(box.size.height))
    }

    /// Where GTK laid the widget out in its parent, in logical pixels, its CSS box and transform included.
    var laidOutFrame: Rect {
        var bounds = graphene_rect_t()
        guard let parent = gtk_widget_get_parent(widget), gtk_widget_compute_bounds(widget, parent, &bounds) != 0
        else { return Rect(x: 0, y: 0, width: 0, height: 0) }
        return Rect(
            x: Double(bounds.origin.x), y: Double(bounds.origin.y),
            width: Double(bounds.size.width), height: Double(bounds.size.height))
    }

    /// What the view listens for of the user's input.
    var hearing: Hearing { listening?.hearing ?? [] }

    /// Listens for what `hearing` names, `heard` hearing it, a long press waiting `hold` milliseconds - GTK's own time for
    /// nil; a panel listening for taps is pressable by assistive technology.
    /// Design: docs/design/platforms/gtk/input.md#listening
    func hear(
        _ hearing: Hearing, longPressAfter hold: Double?, countingRuns: ((Point, Duration) -> Int)?,
        _ heard: @escaping (HeardInput) -> Bool
    ) {
        onHeard = hearing.isEmpty ? nil : heard
        defer {
            listening?.wait(hold)
            listening?.tapRun = countingRuns
        }
        guard hearing != self.hearing else { return }

        if GTKPanel.holds(widget) { GTKPanel.setPressable(widget, hearing.contains(.taps)) }
        let listening = listening ?? GTKListening(widget: widget, number: number)
        listening.handSpace = handSpace
        listening.listen(for: hearing)
        self.listening = hearing.isEmpty ? nil : listening
    }

    /// Offers and takes what `offered` says of a drag, `heard` hearing it.
    /// Design: docs/design/platforms/gtk/input.md#a-drag-between-views
    func offer(
        _ offered: DragAndDropOffer, carriesPart: Bool = false, owner: @escaping () -> GTKWidget? = { nil },
        _ heard: @escaping (HeardInput) -> Void
    ) {
        guard offered != (dragAndDrop?.offered ?? .none) || carriesPart || dragAndDrop != nil else { return }
        let dragAndDrop = dragAndDrop ?? GTKDragAndDrop(widget: widget, number: number)
        dragAndDrop.heard = heard
        dragAndDrop.owner = owner
        dragAndDrop.offer(offered, carriesPart: carriesPart)
        self.dragAndDrop = offered == .none && !carriesPart ? nil : dragAndDrop
    }

    /// What the view heard, handed to what hears it; whether it took it.
    @discardableResult
    func heard(_ heard: HeardInput) -> Bool {
        onHeard?(heard) ?? false
    }

    /// Tells `action` when the keyboard comes into the view or a part of it, and when it leaves; nil tells no one.
    /// Design: docs/design/platforms/gtk/input.md#the-keyboards-focus
    func setFocusChanged(_ action: ((Bool) -> Void)?) {
        onFocusChanged = action
        if action == nil, let focusController {
            GTKControllers.takeOff(focusController, from: widget)
            self.focusController = nil
        } else if action != nil, focusController == nil {
            let focus = gtk_event_controller_focus_new()!
            connectSignal(UnsafeMutableRawPointer(focus), "enter", number: number) { (_: UnsafeMutableRawPointer?, data) in
                MainActor.assumeIsolated { GTKView.find(viewNumber(data))?.onFocusChanged?(true) }
            }
            connectSignal(UnsafeMutableRawPointer(focus), "leave", number: number) { (_: UnsafeMutableRawPointer?, data) in
                MainActor.assumeIsolated { GTKView.find(viewNumber(data))?.onFocusChanged?(false) }
            }
            gtk_widget_add_controller(widget, focus)
            focusController = focus
        }
    }

    /// The user clicked the view.
    func clicked() {}

    /// The element left the tree: the view lets go of everything that would call back into it. An override
    /// calls this first.
    func detach() {
        hear([], longPressAfter: nil, countingRuns: nil) { _ in false }
        setFocusChanged(nil)
        contextMenu = nil
        offer(.none) { _ in }
        // A popover standing by the view - one whose view is made anew - is let go: GTK keeps no parent it lost.
        var child = gtk_widget_get_first_child(widget)
        while let each = child {
            child = gtk_widget_get_next_sibling(each)
            if g_type_check_instance_is_a(each.of(GTypeInstance.self), gtk_popover_get_type()) != 0 {
                gtk_widget_unparent(each)
            }
        }
    }
}
