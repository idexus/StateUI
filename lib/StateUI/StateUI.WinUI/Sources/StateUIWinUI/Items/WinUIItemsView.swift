// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// An ItemsView: a StateUI layout holding WinUI's own ItemsView over the list's identities, a cell holding each
/// entry's subtree as the list asks for it (`ItemHolders`). WinUI scrolls, reuses its containers, selects, invokes and
/// tells Narrator; StateUI builds what a cell holds. The list is a room: it asks for none, and stands where it is put.
/// Design: docs/design/platforms/winui/items.md
@MainActor
final class WinUIItemsView: WinUILayoutView, InsetScroller {
    let holders: ItemHolders

    /// WinUI's own list, which the relay's callbacks name.
    let list = WinUIItemsListView()

    override var answering: WinUIView { list }

    private var shape = ItemsLayout.list()
    private var selection: Selection?

    /// Every cell the list asked for: the relay keeps each container for the list's life, so each cell is the list's.
    private var made: [WinUIItemCell] = []

    /// Whether the list left the tree: what WinUI still says is heard by nobody.
    private var released = false

    /// Whether the motion of a scroll the tree asks for is left out.
    private let reducesMotion: () -> Bool

    private struct Selection: Equatable {
        var selected: [String]
        var mode: SelectionMode
        var invokable: Bool
    }

    init(holders: ItemHolders, reducesMotion: @escaping () -> Bool) {
        self.holders = holders
        self.reducesMotion = reducesMotion
        super.init()
        list.owner = self
        list.placingLayout = self
        setChildren([list])
    }

    // MARK: - What the tree says

    /// The entries, the layout, how many may be selected and which are.
    func apply(layout: ItemsLayout, mode: SelectionMode) {
        if holders.bringItem == nil {
            holders.bringItem = { [weak self] identity in
                guard let self else { return }
                guard let index = holders.identities.firstIndex(of: identity) else { return }
                stateui_winui_items_scroll_to(list.handle, Int32(index), ScrollAlignment.start.rawValue, false)
            }
            holders.shiftContent = { [weak self] delta in
                guard let self else { return }
                var point = standing.offset
                if shape.isAcross { point.x += delta } else { point.y += delta }
                stateui_winui_items_move_to(list.handle, point.x, point.y)
            }
        }
        if let changes = holders.takeEntries() { writeEntries(changes) }
        if layout != shape {
            shape = layout
            let (kind, spacing, minimum): (StateUIItemsLayoutKind, Double, Double) = switch layout {
            case .list(let spacing): (.list, spacing, 0)
            case .row(let spacing): (.row, spacing, 0)
            case .grid(let minimum, let spacing): (.grid, spacing, minimum)
            }
            stateui_winui_items_set_layout(
                list.handle, kind, spacing, minimum, ItemHolders.estimatedExtent(across: false))
            invalidateMeasurements()
        }
        write(Selection(
            selected: holders.selected, mode: mode, invokable: holders.element?.handler(.itemActivated) != nil))
    }

    /// Shows `selection` where it differs from what WinUI was last given, or always when `again`.
    private func write(_ selection: Selection, again: Bool = false) {
        guard again || selection != self.selection else { return }
        self.selection = selection
        WinUIStrings.withCStrings(selection.selected) { selected in
            stateui_winui_items_set_selection(
                list.handle, selection.mode.rawValue, selected, Int32(selection.selected.count), selection.invokable)
        }
    }

    /// The identities with their kinds, and the changes as runs.
    private func writeEntries(_ changes: ItemsChanges) {
        let entries = holders.entries
        var edges = Set([entries.header, entries.footer].compactMap(\.self))
        for section in entries.sections { edges.formUnion([section.header, section.footer].compactMap(\.self)) }
        let identities = holders.identities
        let kinds = identities.map { (edges.contains($0) ? StateUIItemKind.edge : .item).rawValue }
        let runs = { (runs: [Range<Int>]) in runs.flatMap { [Int32($0.lowerBound), Int32($0.count)] } }
        let (removed, inserted) = (runs(changes.removedRuns), runs(changes.insertedRuns))
        WinUIStrings.withCStrings(identities) { names in
            stateui_winui_items_set_entries(
                list.handle, names, kinds, Int32(identities.count), removed, Int32(removed.count), inserted,
                Int32(inserted.count))
        }
    }

    /// The tree's entries changed: every cell shows the subtree its entry has now (`ItemHolders.childrenChanged`).
    func childrenChanged() {
        holders.childrenChanged()
        if !bringing { _ = holders.laidOut() }
    }

    /// WinUI's list places the items, so it takes the element's direction; this layout stands left to right.
    /// Design: docs/design/platforms/winui/layout.md#right-to-left
    override func setDirection(_ direction: LayoutDirection) {
        super.setDirection(direction)
        self.direction = direction
        list.setDirection(direction)
        padList()
    }

    override var directionHolder: WinUIView? { list }

    /// What the list keeps clear of a view standing over it (`keepClear`).
    private var clearance = Clearance.none

    var scrollClearances = ScrollClearances()

    func applyClearance(_ clearance: Clearance) {
        holders.viewportInsets = clearance
        guard clearance != self.clearance else { return }
        room.keepClear(clearance, from: standing)
        self.clearance = clearance
        padList()
        // WinUI arranges no view whose own place stands: the list's rows alone turned.
        invalidateArrange()
    }

    /// The list's padding keeping its clearance clear: WinUI mirrors its sides right to left, so they are the start's
    /// and the end's.
    private func padList() {
        let padding = SafeAreaArithmetic.padding(Insets(0), keeping: clearance, direction: direction)
        stateui_winui_items_set_padding(list.handle, padding.start, padding.top, padding.end, padding.bottom)
    }

    /// An entry's size would change: the cell holding it is measured again.
    func remeasure(_ item: MountedElement) {
        guard let identity = holders.identity(of: item) else { return }
        (holders.holder(of: identity) as? WinUIItemCell)?.invalidateMeasurements()
    }

    // MARK: - Its room

    /// As wide as it is offered and as tall as nothing asks: its room is what its layout gives it.
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        Size(width: width ?? 0, height: 0)
    }

    /// Measures WinUI's list in the room it stands in, and not before it stands anywhere: its scroller's viewport is
    /// the room it is measured in, and a room of none would measure a cell no wider than nothing.
    /// Design: docs/design/platforms/winui/items.md#its-room
    override func measure(width: Double, height: Double) -> Size {
        if let placed = list.placed { _ = list.measure(width: placed.width, height: placed.height) }
        return super.measure(width: width, height: height)
    }

    /// Stands WinUI's list in the room; at its end, it stays at its end as its room changes - an inset growing
    /// over it (`ScrollerRoom`).
    /// Design: docs/design/platforms/winui/items.md#its-room
    override func arrange(in bounds: Rect) {
        let before = standing
        _ = list.measure(width: bounds.width, height: bounds.height)
        list.layout(bounds)
        guard let turn = room.laidOut(in: Size(width: bounds.width, height: bounds.height), from: before) else { return }
        if let end = turn.end { stateui_winui_items_move_to(list.handle, end.x, end.y) }
        // Its last entry stands at its end again, whatever row it stands in now; an item the program stood stays the program's.
        let ends = turn.wasAtEnd && holders.endStands && !holders.keepsItsEnd()
        let last = ends ? holders.identities.last.map { ItemsScrollTarget(identity: $0, alignment: .end) } : nil
        // It stands, or the item the program scrolled to does, once WinUI's list has laid itself out in the room.
        // Design: docs/design/host/items.md#scrolling-to-an-item
        guard last ?? holders.roomChanged() != nil else { return }
        WinUIRuntime.afterLayout { [weak self] in self?.stand(last) }
    }

    /// Stands `end` - the last item of a list that stood at its end - or the item the program scrolled to, in the
    /// room that just turned. WinUI loses a bring asked before the one under way lands, and rests where the room it
    /// had put the item: while one is under way the item waits, and stands again as that bring ends.
    /// Design: docs/design/platforms/winui/items.md#scrolling-to-an-item
    private func stand(_ end: ItemsScrollTarget?) {
        guard !released else { return }
        guard !bringing else {
            (standOwed, endOwed) = (true, endOwed ?? end)
            return
        }
        guard let target = end ?? holders.roomChanged(), let index = holders.identities.firstIndex(of: target.identity)
        else { return }
        bringing = true
        stateui_winui_items_scroll_to(list.handle, Int32(index), target.alignment.rawValue, false)
    }

    /// Whether the room turned while a bring was under way, and the end's item it would have stood.
    private var standOwed = false
    private var endOwed: ItemsScrollTarget?

    /// The room its items stand in.
    private var room = ScrollerRoom()

    // MARK: - A page's scroller

    /// Where the list's view stands, and the farthest it reaches, in DIPs.
    var standing: (offset: Point, reach: Point) {
        var values = [0.0, 0.0, 0.0, 0.0]
        stateui_winui_items_offset(list.handle, &values)
        return (Point(x: values[0], y: values[1]), Point(x: values[2], y: values[3]))
    }

    // MARK: - What the list says

    /// A new cell, of an item or of a header or a footer; the list keeps it.
    func makeCell(item: Bool) -> WinUIItemCell {
        let cell = WinUIItemCell()
        cell.across = shape.isAcross
        cell.owner = self
        // An item's cell is hit across its whole room, so a click on its margin is the item's too.
        if item { cell.takeEmptySpace(true) }
        made.append(cell)
        return cell
    }

    func held(_ identity: String, in number: Int64) {
        guard !released, let cell = WinUIView.find(number) as? WinUIItemCell else { return }
        cell.across = shape.isAcross
        holders.hold(identity, in: cell)
    }

    func letGo(_ number: Int64) {
        guard !released, let cell = WinUIView.find(number) as? WinUIItemCell else { return }
        holders.endShowing(in: cell)
    }

    /// What the user selected. WinUI's container cannot refuse a header's or a footer's selecting, so a selection
    /// holding one is not the user's: WinUI shows the tree's selection again.
    func selected(_ identities: [String]) {
        guard !released else { return }
        guard identities.allSatisfy(holders.isItem) else {
            guard let selection else { return }
            write(
                Selection(selected: holders.selected, mode: selection.mode, invokable: selection.invokable),
                again: true)
            return
        }
        // What WinUI shows now, which a click opening an item reads.
        selection?.selected = identities
        holders.userSelected(identities)
    }

    /// An item invoked as WinUI invokes one with the cells taking every tap and the list every Return: by a screen
    /// reader's or another automation's invoke.
    func invoked(_ identity: String) {
        guard !released else { return }
        holders.userActivated(identity)
    }

    /// A click on the item of `identity` - the `run`th of its run - after WinUI selected for it as it was let go: it
    /// opens what it left selected (`ItemsTap.opens`). The cell takes the tap, so its container invokes nothing.
    /// Design: docs/design/platforms/winui/items.md#a-click-and-a-key
    func clicked(_ identity: String, run: Int) {
        guard !released, holders.isItem(identity) else { return }
        if ItemsTap.opens(identity, in: holders.selectionMode, selected: selection?.selected ?? [], count: run) {
            holders.userActivated(identity)
        }
    }

    /// A tap the cell numbered `cell` took - the `run`th, 2 a double tap's second.
    func tapped(cell: Int64, run: Int) {
        guard let identity = (WinUIView.find(cell) as? WinUIItemCell)?.identity else { return }
        clicked(identity, run: run)
    }

    /// Return alone on an item holding the keyboard (`ItemsKey`): the selected item of a list selecting one opens.
    func returnPressed() {
        guard !released else { return }
        holders.userPressed(.return)
    }

    /// The entries in view, told as the view or its extent changes: the edges over the page follow them.
    func showing(_ places: ClosedRange<Int>) {
        guard !released else { return }
        scrollEdgesChanged()
        let identities = holders.identities
        holders.showing(places.clamped(to: 0...max(identities.count - 1, 0)).compactMap {
            identities.indices.contains($0) ? identities[$0] : nil
        })
    }

    // MARK: - Acts

    /// Brings the item of `identity` where `alignment` says, answering `call` once it stands.
    /// Design: docs/design/platforms/winui/items.md#scrolling-to-an-item
    func scroll(to identity: String, alignment: ScrollAlignment, answering call: HostActCall?) {
        holders.scroll(to: identity, alignment: alignment, answering: call)
        guard holders.scrollTarget != nil, let place = holders.identities.firstIndex(of: identity) else { return }
        bringing = true
        stateui_winui_items_scroll_to(
            list.handle, Int32(place), alignment.rawValue, ItemsScrollTarget.glides(reducingMotion: reducesMotion()))
    }

    /// The scroll WinUI took to bring the item the program scrolled to ended: the host layer lets it go once its
    /// cell shows its entry (`ItemHolders.laidOut`), now or as entries come.
    func brought() {
        bringing = false
        if standOwed {
            let end = endOwed
            (standOwed, endOwed) = (false, nil)
            stand(end)
            // Brought again in the room it has now: the end of that bring lets the item go.
            if bringing { return }
        }
        _ = holders.laidOut()
    }

    /// The user took the list: a bring under way is theirs to end, and nothing stands again for it.
    func userScrolled() {
        (bringing, standOwed, endOwed) = (false, false, nil)
        holders.userScrolled()
    }

    /// Whether WinUI's bring of the item the program scrolled to is under way: the item stands nowhere yet.
    private var bringing = false

    /// The list left the tree, drawn on or not: nothing it says is heard, and it stands still where it is.
    /// Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
    override func detach() {
        super.detach()
        released = true
        stateui_winui_items_stand_still(list.handle)
    }

    /// The list is drawn no more: WinUI lets its cells go, and they leave with it.
    func releaseRows() {
        stateui_winui_items_release(list.handle)
        made.removeAll()
    }

    // MARK: - For the tests

    /// The items WinUI holds selected, in the order they show.
    var selectedForTesting: [String] {
        let count = stateui_winui_items_selected_count(list.handle)
        let selected = Set((0..<count).map { index in
            WinUIStrings.read { stateui_winui_items_selected_at(list.handle, index, $0, $1) }
        })
        return holders.identities.filter(selected.contains)
    }

    /// How many items WinUI lets the user select.
    var modeForTesting: SelectionMode {
        SelectionMode(rawValue: stateui_winui_items_mode(list.handle)) ?? .none
    }

    /// The item at `place` among all the items selected, or let go where it was selected and many may be - as a click
    /// does.
    func chooseForTesting(_ place: Int) {
        let items = holders.entries.sections.flatMap(\.items)
        guard items.indices.contains(place), let index = holders.identities.firstIndex(of: items[place]) else { return }
        stateui_winui_items_choose_as_user(list.handle, Int32(index))
    }

    /// A quick run of `count` clicks on the item of `identity`, as WinUI takes them: each let go selects it as its
    /// container does, then the cell hears the tap - the second a double tap's; false where no cell holds it.
    func clickForTesting(_ identity: String, count: Int) -> Bool {
        guard let index = holders.identities.firstIndex(of: identity),
              let cell = holders.holder(of: identity) as? WinUIItemCell else { return false }
        for run in 1...max(count, 1) {
            if holders.selectionMode != .none { stateui_winui_items_choose_as_user(list.handle, Int32(index)) }
            tapped(cell: cell.number, run: min(run, 2))
        }
        return true
    }

    /// Opens the item of `identity` as Narrator does; false where no cell holds it.
    func activateForTesting(_ identity: String) -> Bool {
        guard let cell = holders.holder(of: identity) as? WinUIItemCell else { return false }
        return stateui_winui_items_invoke_as_user(cell.handle)
    }

    /// Scrolls to `target`, as far as the list reaches: WinUI's compositor moves the view a moment later.
    func scrollForTesting(to target: Point) {
        stateui_winui_items_move_to(list.handle, target.x, target.y)
    }
}

/// WinUI's own ItemsView, which the relay's callbacks name by its number and which hands them to its list.
@MainActor
final class WinUIItemsListView: WinUIView {
    weak var owner: WinUIItemsView?

    override var takesDirection: Bool { true }

    init() {
        super.init { number in stateui_winui_items_make(number) }
    }

    /// The ItemsView holding the list a callback names; nil once it has left.
    static func owner(of number: Int64) -> WinUIItemsView? {
        (WinUIView.find(number) as? WinUIItemsListView)?.owner
    }
}
