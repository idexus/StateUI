// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// An ItemsView: a StateUI layout holding GTK's own list view - a `GtkListView` down or across, a `GtkGridView` in
/// columns - in a scrolled window, over a string list of the list's identities; a cell holds each entry's subtree as
/// the list binds it (`ItemHolders`). GTK scrolls, reuses its rows, selects and tells the screen reader; StateUI
/// builds what a cell holds and decides what a click and Return open. The list is a room: it asks for none, and stands where it is put.
/// Design: docs/design/platforms/gtk/items.md
@MainActor
final class GTKItemsView: GTKLayoutView, InsetScroller {
    let holders: ItemHolders

    private let scroller = GTKWidgetView { gtk_scrolled_window_new() }

    /// The list view or the grid view, and the selection over the identities it shows.
    private(set) var list: GTKWidget?
    private(set) var selection: OpaquePointer?

    /// The identities, as GTK's string list, and the factory the rows come from.
    private let model: OpaquePointer
    private let factory: OpaquePointer

    private var shape = ItemsLayout.list()
    private var mode = SelectionMode.none
    private var itemsSpans: ItemsSpans?

    /// The width the list was last given.
    private var width = 0.0

    /// Every cell set up, by its list item.
    private(set) var made: [OpaquePointer: GTKItemCell] = [:]

    /// How deep the list is in binding its rows, and what waits for it to be done.
    private var binding = 0
    private var waiting: [() -> Void] = []

    /// Whether the list left the tree: what GTK still says is heard by nobody.
    private var released = false

    /// The list's own listening for a click and for Return: the press seen before a row has it, the click heard
    /// after the row selected for it, and the keys before a row activates itself.
    /// Design: docs/design/platforms/gtk/items.md#a-click-and-a-key
    private(set) var listInput: (pressSeen: OpaquePointer, click: OpaquePointer, keys: OpaquePointer)?

    /// Whether the press seen last is a double-click's second, whose activation of its row opens nothing.
    private var doubleClicked = false

    /// Where the click under way was pressed, in the list.
    private var clickFrom: Point?

    /// Whether the entries in view are to be told after the layout under way.
    private var tellsShowing = false

    /// Whether the user asked for less motion.
    private let reducesMotion: () -> Bool

    /// The glide under way to the item scrolled to, where one is.
    private var glide: UnsafeMutablePointer<AdwAnimation>?

    init(holders: ItemHolders, reducesMotion: @escaping () -> Bool) {
        self.holders = holders
        self.reducesMotion = reducesMotion
        model = gtk_string_list_new(nil)
        factory = gtk_signal_list_item_factory_new()
        super.init()

        let rows = UnsafeMutableRawPointer(factory)
        connectSignal(rows, "setup", number: number) { (_: UnsafeMutableRawPointer?, item: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.setUp(item) }
        }
        connectSignal(rows, "bind", number: number) { (_: UnsafeMutableRawPointer?, item: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.bind(item) }
        }
        connectSignal(rows, "unbind", number: number) { (_: UnsafeMutableRawPointer?, item: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.unbind(item) }
        }
        connectSignal(rows, "teardown", number: number) { (_: UnsafeMutableRawPointer?, item: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.tearDown(item) }
        }
        let scrolled = scroller.widget.opaque
        for adjustment in [gtk_scrolled_window_get_hadjustment(scrolled), gtk_scrolled_window_get_vadjustment(scrolled)] {
            guard let adjustment else { continue }
            connectSignal(UnsafeMutableRawPointer(adjustment), "value-changed", number: number) { (_: UnsafeMutableRawPointer?, data: gpointer?) in
                MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.scrolled() }
            }
        }
        // The user taking the list: where it stands is theirs.
        let hand = gtk_event_controller_scroll_new(GTK_EVENT_CONTROLLER_SCROLL_BOTH_AXES)!
        gtk_event_controller_set_propagation_phase(hand, GTK_PHASE_CAPTURE)
        connectSignal(UnsafeMutableRawPointer(hand), "scroll-begin", number: number) { (_: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.userScrolled() }
        }
        connectAnswering(UnsafeMutableRawPointer(hand), "scroll", number: number) { _, _, _, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.userScrolled() }
            return 0
        }
        gtk_widget_add_controller(scroller.widget, hand)
        scroller.placingLayout = self
        setChildren([scroller])
        makeList()
    }

    /// The list lets its model and its factory go as it goes.
    isolated deinit {
        g_object_unref(UnsafeMutableRawPointer(model))
        g_object_unref(UnsafeMutableRawPointer(factory))
    }

    // MARK: - What the tree says

    /// The entries, the layout, how many may be selected and which are.
    func apply(layout: ItemsLayout, mode: SelectionMode) {
        if holders.bringItem == nil {
            holders.bringItem = { [weak self] identity in
                guard let self else { return }
                guard let list, let place = holders.identities.firstIndex(of: identity) else { return }
                if case .grid = shape {
                    gtk_grid_view_scroll_to(list.opaque, guint(place), GTK_LIST_SCROLL_NONE, nil)
                } else {
                    gtk_list_view_scroll_to(list.opaque, guint(place), GTK_LIST_SCROLL_NONE, nil)
                }
            }
            holders.shiftContent = { [weak self] delta in
                guard let self else { return }
                let adjustment = shape.isAcross ? gtk_scrolled_window_get_hadjustment(scroller.widget.opaque)
                    : gtk_scrolled_window_get_vadjustment(scroller.widget.opaque)
                guard let adjustment else { return }
                gtk_adjustment_set_value(adjustment, gtk_adjustment_get_value(adjustment) + delta)
            }
        }
        let changes = holders.takeEntries()
        if Self.kind(of: layout) != Self.kind(of: shape) || layout.isAcross != shape.isAcross {
            shape = layout
            makeList()
        } else {
            shape = layout
        }
        if let changes { writeEntries(changes) }
        place()
        if mode != self.mode {
            self.mode = mode
            makeSelection(mode)
        }
        select(holders.selected)
    }

    /// Whether `layout` is a grid, which a list view does not stand.
    private static func kind(of layout: ItemsLayout) -> Int {
        if case .grid = layout { return 1 }
        return 0
    }

    /// The list view for the layout, in the scrolled window: a grid view for a grid, a list view down or across.
    private func makeList() {
        let newSelection = selectionModel(mode)
        let factory = OpaquePointer(g_object_ref(UnsafeMutableRawPointer(self.factory)))
        let made: GTKWidget
        if case .grid = shape {
            made = gtk_grid_view_new(newSelection, factory)
        } else {
            made = gtk_list_view_new(newSelection, factory)
            gtk_orientable_set_orientation(
                made.opaque, shape.isAcross ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL)
        }
        // A row stands at its natural length: at its least, a StateUI panel's nothing, every row fits in view at
        // once. Across the list it stands at the list's own width.
        if shape.isAcross {
            gtk_scrollable_set_hscroll_policy(made.opaque, GTK_SCROLL_NATURAL)
        } else {
            gtk_scrollable_set_vscroll_policy(made.opaque, GTK_SCROLL_NATURAL)
        }
        // What stands under the collection shows behind its rows.
        // Design: docs/design/platforms/gtk/items.md#behind-the-rows
        gtk_widget_add_css_class(made, GTKStyleSheet.collection)
        connectSignal(UnsafeMutableRawPointer(made), "activate", number: number) { (_: UnsafeMutableRawPointer?, place: UInt32, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.activated(Int(place)) }
        }
        listenForAClickAndAKey(on: made)
        selection = newSelection
        listenToSelection()
        gtk_scrolled_window_set_child(scroller.widget.opaque, made)
        list = made
        itemsSpans = nil
        clearanceClass = nil
        padList()
    }

    /// A selection over the identities as `mode` says: none, one the user may take back, or many.
    private func selectionModel(_ mode: SelectionMode) -> OpaquePointer {
        let identities = OpaquePointer(g_object_ref(UnsafeMutableRawPointer(model)))
        switch mode {
        case .none:
            return gtk_no_selection_new(identities)
        case .single:
            let one = gtk_single_selection_new(identities)!
            gtk_single_selection_set_autoselect(one, 0)
            gtk_single_selection_set_can_unselect(one, 1)
            return one
        case .multiple:
            return gtk_multi_selection_new(identities)
        }
    }

    /// Another selection over the same identities, as `mode` says.
    private func makeSelection(_ mode: SelectionMode) {
        guard let list else { return }
        let newSelection = selectionModel(mode)
        if case .grid = shape {
            gtk_grid_view_set_model(list.opaque, newSelection)
        } else {
            gtk_list_view_set_model(list.opaque, newSelection)
        }
        g_object_unref(UnsafeMutableRawPointer(newSelection))
        selection = newSelection
        listenToSelection()
    }

    private func listenToSelection() {
        guard let selection else { return }
        connectSignal(UnsafeMutableRawPointer(selection), "selection-changed", number: number) { (_: UnsafeMutableRawPointer?, _: UInt32, _: UInt32, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.selectionChanged() }
        }
    }

    /// The identities, changed run by run, once the list is done binding its rows.
    private func writeEntries(_ changes: ItemsChanges) {
        let identities = holders.identities
        change { [weak self, model] in
            for run in changes.removedRuns {
                gtk_string_list_splice(model, guint(run.lowerBound), guint(run.count), nil)
            }
            for run in changes.insertedRuns {
                withCStrings(identities[run]) { gtk_string_list_splice(model, guint(run.lowerBound), 0, $0) }
            }
            self?.keepRooms()
        }
    }

    /// Stands each entry as the host layer places it (`ItemsSpans`): a grid's columns from the width it is given,
    /// and each bound cell's room.
    private func place() {
        let itemsSpans = ItemsSpans(holders.entries, layout: shape, width: holders.uncoveredWidth(width), spanning: false)
        guard itemsSpans != self.itemsSpans else { return }
        self.itemsSpans = itemsSpans
        if case .grid = shape, let list {
            gtk_grid_view_set_min_columns(list.opaque, guint(itemsSpans.columns))
            gtk_grid_view_set_max_columns(list.opaque, guint(itemsSpans.columns))
        }
        keepRooms()
    }

    /// Gives each bound cell the room of the place it stands at now: an entry come or gone before it moves it to another
    /// column, and GTK binds nothing anew.
    private func keepRooms() {
        guard let itemsSpans else { return }
        for cell in made.values {
            guard let place = cell.place, itemsSpans.margins.indices.contains(place) else { continue }
            cell.keep(itemsSpans.margins[place])
        }
    }

    /// Selects what the tree says is selected, as the program: nothing is told back. A single selection is its
    /// model's own: GTK's single selection takes no set of items to stand selected.
    private func select(_ identities: [String]) {
        guard let selection, mode != .none else { return }
        let wanted = Set(identities)
        let count = g_list_model_get_n_items(model)
        if mode == .single {
            let place = (0..<count).first { wanted.contains(identity(at: $0)) } ?? guint.max
            return ProgramWrite.perform { gtk_single_selection_set_selected(selection, place) }
        }
        let selected = gtk_bitset_new_empty()
        let every = gtk_bitset_new_range(0, count)
        defer {
            gtk_bitset_unref(selected)
            gtk_bitset_unref(every)
        }
        for place in 0..<count where wanted.contains(identity(at: place)) {
            gtk_bitset_add(selected, place)
        }
        ProgramWrite.perform { _ = gtk_selection_model_set_selection(selection, selected, every) }
    }

    /// Runs `apply` now, or once the list is done binding its rows, after everything waiting before it.
    private func change(_ apply: @escaping () -> Void) {
        guard binding > 0 || !waiting.isEmpty else { return apply() }
        waiting.append(apply)
        guard waiting.count == 1 else { return }
        GTKRuntime.afterLayout { [weak self] in
            guard let self else { return }
            let waiting = self.waiting
            self.waiting = []
            for apply in waiting { apply() }
        }
    }

    /// The tree's entries changed: every cell shows the subtree its entry has now (`ItemHolders.childrenChanged`).
    func childrenChanged() {
        holders.childrenChanged()
        if holders.scrollTarget != nil { settle() }
    }

    /// An entry's size would change: the cell holding it is measured again.
    func remeasure(_ item: MountedElement) {
        guard let identity = holders.identity(of: item) else { return }
        (holders.holder(of: identity) as? GTKItemCell)?.invalidateMeasurements()
    }

    // MARK: - Its room

    /// As wide as it is offered and as tall as nothing asks: its room is what its layout gives it.
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        Size(width: width ?? 0, height: 0)
    }

    /// Stands the scrolled window over the whole room; a grid's columns follow the width. As the room changes - an
    /// inset growing over it - a list at its end stays at its end (`ScrollerRoom`), and the item the program scrolled to
    /// stands again (`ItemHolders.roomChanged`).
    /// Design: docs/design/platforms/gtk/items.md#scrolling-to-an-item
    override func arrange(in bounds: Rect) {
        if bounds.width != width {
            width = bounds.width
            place()
        }
        let before = standing
        // Rows come or gone move how far the list reaches, told once GTK has laid them out: no scroll tells it.
        tellShowing()
        scroller.layout(bounds)
        if owesScroll {
            owesScroll = false
            bring(glides: false)
        }
        guard let turn = room.laidOut(in: Size(width: bounds.width, height: bounds.height), from: before) else { return }
        if let end = turn.end {
            let scrolled = scroller.widget.opaque
            if let across = gtk_scrolled_window_get_hadjustment(scrolled) { gtk_adjustment_set_value(across, end.x) }
            if let down = gtk_scrolled_window_get_vadjustment(scrolled) { gtk_adjustment_set_value(down, end.y) }
        }
        // Its last entry stands at its end again, whatever row it stands in now; an item the program stood stays the program's.
        if turn.wasAtEnd, holders.endStands {
            if holders.keepsItsEnd() { bring(glides: false) } else { scroll(to: holders.identities.count - 1) }
        } else if let target = holders.roomChanged() {
            _ = stand(target.identity, alignment: target.alignment)
        }
    }

    /// The room its items stand in.
    private var room = ScrollerRoom()

    // MARK: - A page's scroller

    var standing: (offset: Point, reach: Point) {
        let scrolled = scroller.widget.opaque
        let read = { (adjustment: UnsafeMutablePointer<GtkAdjustment>?) -> (Double, Double) in
            guard let adjustment else { return (0, 0) }
            return (gtk_adjustment_get_value(adjustment),
                    max(0, gtk_adjustment_get_upper(adjustment) - gtk_adjustment_get_page_size(adjustment)))
        }
        let (across, down) = (read(gtk_scrolled_window_get_hadjustment(scrolled)),
                              read(gtk_scrolled_window_get_vadjustment(scrolled)))
        return (Point(x: across.0, y: down.0), Point(x: across.1, y: down.1))
    }

    /// The scrolled window moved: the entries in view are told, and the edges over the page follow.
    private func scrolled() {
        tellShowing()
        scrollEdgesChanged()
    }

    // MARK: - What the list says

    /// A new row: a cell of the list's, which the row shows.
    private func setUp(_ row: UnsafeMutableRawPointer?) {
        guard let row, !released else { return }
        let cell = GTKItemCell()
        cell.row = OpaquePointer(row)
        cell.holders = holders
        cell.across = shape.isAcross
        made[OpaquePointer(row)] = cell
        gtk_list_item_set_child(OpaquePointer(row), cell.widget)
    }

    /// The row shows the entry at its place: its cell holds it, a header or a footer neither selected nor activated.
    private func bind(_ row: UnsafeMutableRawPointer?) {
        guard let row, !released, let cell = made[OpaquePointer(row)] else { return }
        let place = Int(gtk_list_item_get_position(OpaquePointer(row)))
        let identity = identity(at: guint(place))
        let isItem = holders.isItem(identity)
        gtk_list_item_set_selectable(OpaquePointer(row), isItem ? 1 : 0)
        gtk_list_item_set_activatable(OpaquePointer(row), isItem ? 1 : 0)
        cell.across = shape.isAcross
        if let itemsSpans, itemsSpans.margins.indices.contains(place) { cell.keep(itemsSpans.margins[place]) }
        binding += 1
        defer { binding -= 1 }
        holders.hold(identity, in: cell)
        tellShowing()
    }

    private func unbind(_ row: UnsafeMutableRawPointer?) {
        guard let row, !released, let cell = made[OpaquePointer(row)] else { return }
        holders.endShowing(in: cell)
    }

    private func tearDown(_ row: UnsafeMutableRawPointer?) {
        guard let row else { return }
        made[OpaquePointer(row)] = nil
    }

    /// A row activated as GTK activates it: on a double-click's second press - which opens nothing, the first click
    /// did - or by a screen reader.
    private func activated(_ place: Int) {
        guard !released else { return }
        if doubleClicked {
            doubleClicked = false
            return
        }
        holders.userActivated(identity(at: guint(place)))
    }

    // MARK: - A click and a key

    private func listenForAClickAndAKey(on list: GTKWidget) {
        let seen = gtk_gesture_click_new()!
        gtk_event_controller_set_propagation_phase(seen, GTK_PHASE_CAPTURE)
        connectSignal(UnsafeMutableRawPointer(seen), "pressed", number: number) { _, run, _, _, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.pressSeen(run: Int(run)) }
        }
        gtk_widget_add_controller(list, seen)
        let click = gtk_gesture_click_new()!
        connectSignal(UnsafeMutableRawPointer(click), "pressed", number: number) { _, _, x, y, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.pressed(at: Point(x: x, y: y)) }
        }
        connectSignal(UnsafeMutableRawPointer(click), "released", number: number) { _, run, x, y, data in
            MainActor.assumeIsolated {
                (GTKView.find(viewNumber(data)) as? GTKItemsView)?.clicked(run: Int(run), at: Point(x: x, y: y))
            }
        }
        gtk_widget_add_controller(list, click)
        let keys = gtk_event_controller_key_new()!
        gtk_event_controller_set_propagation_phase(keys, GTK_PHASE_CAPTURE)
        connectSignal(UnsafeMutableRawPointer(keys), "key-pressed", number: number) { _, keyval, _, state, data in
            MainActor.assumeIsolated {
                (GTKView.find(viewNumber(data)) as? GTKItemsView)?.pressed(keyval, GdkModifierType(rawValue: state)) == true
                    ? 1 : 0
            }
        }
        gtk_widget_add_controller(list, keys)
        listInput = (seen, click, keys)
    }

    /// A press seen before its row has it: a double-click's second marks the row's activation on it as no opening,
    /// the mark let go once GTK has ended the event - a second press that activated nothing, a header's, leaves none
    /// for a screen reader's activation after it.
    private func pressSeen(run: Int) {
        doubleClicked = run >= 2
        guard doubleClicked else { return }
        g_idle_add_full(G_PRIORITY_HIGH, { data in
            let number = viewNumber(data)
            MainActor.assumeIsolated { (GTKView.find(number) as? GTKItemsView)?.doubleClicked = false }
            return 0
        }, UnsafeMutableRawPointer(bitPattern: Int(number)), nil)
    }

    /// A press on the list at `point`: the item under it is the only one its click may open, by its identity.
    private func pressed(at point: Point) {
        clickFrom = point
        holders.pressBegan(on: identity(under: point))
    }

    /// A click let go on the item it was pressed on, after the row selected for it: it opens what it left selected
    /// (`ItemsTap.opens`); a press that moved - a drag - opens nothing.
    private func clicked(run: Int, at point: Point) {
        defer { clickFrom = nil }
        guard !released, let from = clickFrom,
              !dragDistance.isPassed(by: Point(x: point.x - from.x, y: point.y - from.y)),
              let identity = holders.pressEnded(on: identity(under: point))
        else { return }
        if ItemsTap.opens(identity, in: holders.selectionMode, selected: selectedIdentities, count: run) {
            holders.userActivated(identity)
        }
    }

    private func pressed(_ keyval: guint, _ state: GdkModifierType) -> Bool {
        GTKShortcuts.shortcut(keyval: keyval, modifiers: state).map(takes) ?? false
    }

    /// Whether the list takes `shortcut`, as its controller hears it before a row: Return alone on a row holding the
    /// keyboard - not on a control inside it - is the list's (`ItemsKey`), which opens the selected item of a list
    /// selecting one; the row's own activation of itself never runs.
    func takes(_ shortcut: KeyboardShortcut) -> Bool {
        guard !released, let list, shortcut.key == .return, shortcut.modifiers.isEmpty,
              let focus = gtk_root_get_focus(gtk_widget_get_root(list)),
              focus == list || gtk_widget_get_parent(focus) == list
        else { return false }
        holders.userPressed(.return)
        return true
    }

    /// The identity of the item whose cell stands at `point` of the list.
    private func identity(under point: Point) -> String? {
        guard let list else { return nil }
        var widget = gtk_widget_pick(list, point.x, point.y, GTK_PICK_DEFAULT)
        while let each = widget, each != list {
            if let cell = made.values.first(where: { $0.widget == each }), let place = cell.place {
                return identity(at: guint(place))
            }
            widget = gtk_widget_get_parent(each)
        }
        return nil
    }

    /// The identities selected in GTK's selection now.
    private var selectedIdentities: [String] {
        guard let selection else { return [] }
        let selected = gtk_selection_model_get_selection(selection)
        defer { gtk_bitset_unref(selected) }
        return (0..<gtk_bitset_get_size(selected)).map { identity(at: gtk_bitset_get_nth(selected, guint($0))) }
    }

    /// GTK's drag threshold, which its own click measures too.
    private var dragDistance: DragRecognition.Distance {
        let threshold = GTKListening.dragThreshold(of: widget)
        return .eachAxis(x: threshold, y: threshold)
    }

    /// Tells the tree every item selected now.
    private func selectionChanged() {
        guard !released else { return }
        holders.userSelected(selectedIdentities)
    }

    /// The entries in view, told once GTK has laid the list out: it binds rows far beside the view, and maps some
    /// beside it while it measures rows it has not yet.
    private func tellShowing() {
        guard !tellsShowing else { return }
        tellsShowing = true
        GTKRuntime.afterLayout { [weak self] in
            guard let self else { return }
            tellsShowing = false
            guard !released, let list else { return }
            scrollEdgesChanged()
            holders.showing(made.values.filter { Self.stands($0, inViewOf: list) }.compactMap(\.identity))
        }
    }

    /// Whether `cell` stands within the view of `list`, which is its own viewport.
    private static func stands(_ cell: GTKItemCell, inViewOf list: GTKWidget) -> Bool {
        var bounds = graphene_rect_t()
        guard gtk_widget_get_mapped(cell.widget) != 0, gtk_widget_compute_bounds(cell.widget, list, &bounds) != 0
        else { return false }
        let (width, height) = (Float(gtk_widget_get_width(list)), Float(gtk_widget_get_height(list)))
        return bounds.size.width > 0 && bounds.size.height > 0
            && bounds.origin.x < width && bounds.origin.x + bounds.size.width > 0
            && bounds.origin.y < height && bounds.origin.y + bounds.size.height > 0
    }

    /// The identity at `place` of the string list.
    func identity(at place: guint) -> String {
        gtk_string_list_get_string(model, place).map { String(cString: $0) } ?? ""
    }

    // MARK: - Acts

    /// Scrolls until the item of `identity` stands where `alignment` says: one laid out already glides there, unless
    /// the user asks for less motion (`ItemsScrollTarget.glides`); else GTK brings it into view, and once it is laid
    /// out the scrolled window stands where the alignment says (`ScrollAlignment.place`) - again on every frame its
    /// cells are laid out, while the host layer holds it. A list not given its room yet brings it once it is.
    /// Design: docs/design/platforms/gtk/items.md#scrolling-to-an-item
    func scroll(to identity: String, alignment: ScrollAlignment, answering call: HostActCall?) {
        stopGliding()
        holders.scroll(to: identity, alignment: alignment, answering: call)
        guard list != nil, holders.scrollTarget != nil else { return }
        guard room.isLaidOut else { return owesScroll = true }
        bring(glides: ItemsScrollTarget.glides(reducingMotion: reducesMotion()))
    }

    /// Whether a scroll asked before the list was given its room waits for it.
    private var owesScroll = false

    /// Brings the item the host layer holds scrolled to into view, gliding there where it is laid out and `glides`.
    private func bring(glides: Bool) {
        guard list != nil, let target = holders.scrollTarget,
              let place = holders.identities.firstIndex(of: target.identity)
        else { return }
        if glides, let standing = standing(of: target.identity, alignment: target.alignment), let to = standing.to {
            glide(standing.adjustment, to: to)
            return
        }
        scroll(to: place)
        settle()
    }

    /// Has GTK bring the entry at `place` into view, laying it out where it is not.
    private func scroll(to place: Int) {
        guard let list, place >= 0 else { return }
        if case .grid = shape {
            gtk_grid_view_scroll_to(list.opaque, guint(place), GTK_LIST_SCROLL_NONE, nil)
        } else {
            gtk_list_view_scroll_to(list.opaque, guint(place), GTK_LIST_SCROLL_NONE, nil)
        }
    }

    /// Glides the scrolled window from where it stands to `target`, libadwaita's timed animation of its adjustment;
    /// the item stands again as the glide ends.
    private func glide(_ adjustment: UnsafeMutablePointer<GtkAdjustment>, to target: Double) {
        guard let list else { return }
        let animated = adw_property_animation_target_new(adjustment.of(GObject.self), "value")
        guard let animation = adw_timed_animation_new(
            list, gtk_adjustment_get_value(adjustment), target, Self.glideLength, animated)
        else { return }
        adw_timed_animation_set_easing(animation.opaque, ADW_EASE_OUT_CUBIC)
        // Whether it glides is the rule's, which reads the desktop's setting already.
        adw_animation_set_follow_enable_animations_setting(animation, 0)
        connectSignal(UnsafeMutableRawPointer(animation), "done", number: number) { (_: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.glided() }
        }
        glide = animation
        adw_animation_play(animation)
    }

    /// How long a glide to an item takes, in milliseconds.
    private static let glideLength: guint = 250

    /// The glide ended: the item stands again as its cells are measured.
    private func glided() {
        guard let glide else { return }
        self.glide = nil
        g_object_unref(UnsafeMutableRawPointer(glide))
        settle()
    }

    /// Stops a glide under way where it stands.
    private func stopGliding() {
        guard let glide else { return }
        self.glide = nil
        adw_animation_pause(glide)
        g_object_unref(UnsafeMutableRawPointer(glide))
    }

    /// What the list keeps clear of a view standing over it (`keepClear`), and the class padding the list by it.
    private var clearance = Clearance.none
    private var clearanceClass: String?
    private lazy var clearanceRule = GTKClearanceRule(of: number)

    var scrollClearances = ScrollClearances()

    func applyClearance(_ clearance: Clearance) {
        holders.viewportInsets = clearance
        guard clearance != self.clearance else { return }
        room.keepClear(clearance, from: standing)
        self.clearance = clearance
        padList()
        if case .grid = shape { place() }
    }

    /// Pads the list view by its clearance: its first row stands clear at rest, and scrolled rows go on under it.
    /// Design: docs/design/host/layout.md#the-safe-area
    private func padList() {
        guard let list else { return }
        let sides = SafeAreaArithmetic.padding(Insets(0), keeping: clearance, direction: .leftToRight).sides(in: .leftToRight)
        if clearance != .none { clearanceRule.write(sides) }
        swapClass(&clearanceClass, to: clearance == .none ? nil : clearanceRule.name, on: list)
        // Read, GTK works the style out now rather than after the pass under way, which lays the list out by it.
        var color = GdkRGBA()
        gtk_widget_get_color(list, &color)
    }

    /// Whether a glide to an item is under way.
    var glidesForTesting: Bool { glide != nil }

    /// Where the scrolled window stands down the list.
    var offsetForTesting: Double {
        gtk_scrolled_window_get_vadjustment(scroller.widget.opaque).map(gtk_adjustment_get_value) ?? 0
    }

    /// The user took the list: a glide stops, and where it stands is theirs.
    private func userScrolled() {
        stopGliding()
        holders.userScrolled()
    }

    /// Waits the frames GTK takes to lay the item out, standing it on each it is laid out on.
    private func settle() {
        guard glide == nil else { return }
        let waiting = settlingFrames > 0
        settlingFrames = Self.settlingFrames
        guard !waiting else { return }
        g_timeout_add_full(G_PRIORITY_DEFAULT, 16, { data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKItemsView)?.settleAFrame() ?? false } ? 1 : 0
        }, UnsafeMutableRawPointer(bitPattern: Int(number)), nil)
    }

    /// How many frames more the item scrolled to is waited for.
    private var settlingFrames = 0

    /// An item scrolled to comes over the next layouts: a second's frames.
    private static let settlingFrames = 60

    /// Stands the item scrolled to, where GTK has laid it out - the host layer lets it go once its cells are
    /// measured; whether to wait a frame more.
    private func settleAFrame() -> Bool {
        settlingFrames -= 1
        // A glide a newer scroll began stands its item as it ends (`glided`): no earlier frame stands it first.
        guard !released, glide == nil, let target = holders.scrollTarget else {
            settlingFrames = 0
            return false
        }
        if stand(target.identity, alignment: target.alignment) { _ = holders.laidOut() }
        guard settlingFrames > 0, holders.scrollTarget != nil else {
            settlingFrames = 0
            return false
        }
        return true
    }

    /// Stands the scrolled window for the laid-out item of `identity` where `alignment` says; whether it was laid out.
    private func stand(_ identity: String, alignment: ScrollAlignment) -> Bool {
        guard let standing = standing(of: identity, alignment: alignment) else { return false }
        if let to = standing.to { gtk_adjustment_set_value(standing.adjustment, to) }
        return true
    }

    /// The scrolled window's adjustment along the list, and where it stands for the laid-out item of `identity` as
    /// `alignment` says - nil where it stands there already; nil whole where the item is not laid out.
    private func standing(of identity: String, alignment: ScrollAlignment)
        -> (adjustment: UnsafeMutablePointer<GtkAdjustment>, to: Double?)? {
        guard let list, let cell = holders.holder(of: identity) as? GTKItemCell else { return nil }
        var bounds = graphene_rect_t()
        guard gtk_widget_compute_bounds(cell.widget, list, &bounds) != 0, bounds.size.width > 0, bounds.size.height > 0
        else { return nil }
        let across = shape.isAcross
        let scrolled = scroller.widget.opaque
        guard let adjustment = across
            ? gtk_scrolled_window_get_hadjustment(scrolled) : gtk_scrolled_window_get_vadjustment(scrolled)
        else { return nil }
        // A list GTK has not given its room yet has laid nothing out.
        guard gtk_adjustment_get_page_size(adjustment) > 0 else { return nil }
        let now = gtk_adjustment_get_value(adjustment)
        let start = now + Double(across ? bounds.origin.x : bounds.origin.y)
        let length = Double(across ? bounds.size.width : bounds.size.height)
        return (adjustment, alignment.place(of: start, length: length, in: gtk_adjustment_get_page_size(adjustment), at: now))
    }

    /// The list left the tree, drawn on or not: nothing it says is heard, and it stands still where it is.
    /// Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
    override func detach() {
        super.detach()
        stopGliding()
        released = true
        waiting = []
    }

    /// The list is drawn no more: its rows let their cells go, and they leave with it.
    func releaseRows() {
        gtk_scrolled_window_set_child(scroller.widget.opaque, nil)
        list = nil
        selection = nil
        made = [:]
    }
}
