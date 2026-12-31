// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A cell of a platform's collection, as the host layer holds it to the entry it shows.
@_spi(Host) @MainActor public protocol ItemHolder: AnyObject {
    /// The identity the cell holds, where it holds one.
    var identity: String? { get }

    /// The entry whose subtree the cell shows, where it shows one.
    var shown: MountedElement? { get }

    /// Whether the toolkit still has to lay out this cell's entry.
    var needsItemLayout: Bool { get }

    /// Whether the toolkit stands the cell in its list now: one kept aside stands nowhere, whatever place its view last had.
    var standsInItsList: Bool { get }

    /// Holds the entry of `identity`, showing `item`'s subtree, or nothing until it is built - taken as a layout
    /// takes its child, by its view and what the layout reads of it. Answers whether that is another than it held.
    /// Design: docs/design/host/items.md#an-entry-turning-in-its-cell
    @discardableResult
    func hold(_ identity: String, _ item: MountedElement?) -> Bool

    /// Holds nothing, and shows nothing.
    func letGo()
}

@_spi(Host) extension ItemHolder {
    /// A cell that lays out at once has no pending pass.
    public var needsItemLayout: Bool { false }

    /// A cell whose toolkit takes it away as it leaves the view stands wherever it is held.
    public var standsInItsList: Bool { true }
}

/// What a platform's collection holds of one ItemsView, and what it tells the tree - alike on every host: the
/// entries in order, the ones held in cells and built for them, the user's selection and opening in the list's order,
/// and the end reached.
/// Design: docs/design/host/items.md
@_spi(Host) @MainActor public final class ItemHolders {
    /// The room a cell keeps along the list before any entry is measured: a row's height down, an item's width
    /// across - so the collection asks for about as many entries as it shows.
    /// Design: docs/design/host/items.md#a-cell-before-its-entry
    public static func estimatedExtent(across: Bool) -> Double {
        across ? 100 : 44
    }

    /// The size of `holder`'s content, offered `width`: its entry's, `measured`, where it shows one - and an
    /// item's is the room the list's items take along it then; else the room the items last took, the estimate
    /// before any - so a cell given another entry answers as the one before it did.
    /// Design: docs/design/host/items.md#a-cell-before-its-entry
    public func contentSize(
        of holder: any ItemHolder, across: Bool, width: Double?, showing: Bool, measured: () -> Size
    ) -> Size {
        guard showing else {
            let extent = itemsTook.flatMap { $0.across == across ? $0.extent : nil }
                ?? Self.estimatedExtent(across: across)
            return across ? Size(width: extent, height: 0) : Size(width: width ?? 0, height: extent)
        }
        let size = measured()
        let along = across ? size.width : size.height
        if let identity = holder.identity, isItem(identity), along.isFinite, along > 0 {
            itemsTook = (across, along)
        }
        return size
    }

    /// The room an item last took along the list, measured in a cell, and whether across.
    private var itemsTook: (across: Bool, extent: Double)?

    /// The ItemsView, while it stands in the tree: the toolkit may call its collection back after it left.
    public private(set) weak var element: MountedElement?

    private weak var runtime: HostRuntime?

    /// The entries the collection shows, as last taken.
    public private(set) var entries = ItemsEntries(sections: [])

    /// The item a pointer's press under way began on (`pressBegan(on:)`).
    private var pressedItem: String?

    /// Every entry's identity in the order it shows.
    public private(set) var identities: [String] = []

    private var positions: [String: Int] = [:]
    private var itemPositions: [String: Int] = [:]
    /// The items' identities in order, no header or footer among them.
    private var itemsInOrder: [String] = []
    private var held: Set<String> = []
    private var endWatch = EndReachedWatch()

    /// The one cell holding each entry: a subtree stands in one cell at a time.
    private var holders: [String: any ItemHolder] = [:]

    /// The entries the tree was last told to build: those within reach of the cells.
    private var built: Set<String> = []

    /// The item the program scrolled to, which the host stands again after every pass while a cell waits for its
    /// entry: a cell measured as its entry comes moves the items after it.
    /// Design: docs/design/host/items.md#scrolling-to-an-item
    public private(set) var scrollTarget: ItemsScrollTarget?

    /// The item the program last stood, kept past its standing while nothing else moved the list - no scroll of the
    /// user's, no other of the program's, no entry come or gone - so a room that changes stands it again.
    private var stood: ItemsScrollTarget?

    /// The program's scroll its caller awaits: answered as its item stands, its caller's cancellation as anything
    /// else takes the list first.
    /// Design: docs/design/host/items.md#scrolling-to-an-item
    private var awaited: HostActCall?

    /// The uncovered part of the list in its local coordinates.
    public var viewportInsets = Clearance.none

    /// How wide a grid's columns share of a list `width` wide: what nothing covers of it.
    /// Design: docs/design/host/items.md#between-the-sides
    public func uncoveredWidth(_ width: Double) -> Double {
        ScrollArithmetic.viewport(Size(width: width, height: 0), keeping: viewportInsets).width
    }

    /// Positions an item by identity before its exact leading offset is measured.
    public var bringItem: ((String) -> Void)?
    /// Corrects the current content offset by this many logical units.
    public var shiftContent: ((Double) -> Void)?
    /// Hears what the list is to hold where it stands now, as an item is kept in its place through a change of the records: the
    /// item each time the list is moved to it, and the first entry in sight, a header too, as the item is found there; nil as it
    /// is to hold nothing any more. A toolkit that measures entries out of sight later moves them all.
    /// Design: docs/design/host/items.md#the-visible-rows
    public var keptEntryStands: ((String?) -> Void)?
    /// Whether the toolkit moves what is read though only records after it changed: it is brought back then too. A host says so
    /// while no hand scrolls the list, which would be taken back.
    /// Design: docs/design/platforms/appkit/items.md#the-layout
    public var laterRecordsMoveItems = false
    private var restoring: (id: String, offset: Double, attempts: Int)?

    // Only the cells requested from the toolkit can intersect the viewport.
    // Design: docs/design/host/items.md#the-visible-rows
    private var visible: [String]?
    private var anchor: (id: String, offset: Double)?

    /// Whether the frame of this item overlaps the uncovered viewport with positive area.
    public func isVisible(_ id: String) -> Bool {
        guard let frame = element?.native.frameNumbers(), frame.count >= 6 else { return false }
        return visibleOrigin(of: id, in: frame) != nil
    }

    private func visibleOrigin(of id: String, in frame: [Double]) -> Point? {
        element?.standsInSight == true ? origin(of: id, in: frame) : nil
    }

    /// Where the item of `id` begins in the list standing at `frame`; nil for one out of the list's view.
    private func origin(of id: String, in frame: [Double]) -> Point? {
        guard let box = box(of: id, in: frame), let view = uncovered(of: frame),
              box.x < view.x + view.width, box.x + box.width > view.x,
              box.y < view.y + view.height, box.y + box.height > view.y else { return nil }
        return Point(x: box.x, y: box.y)
    }

    /// The box of the item of `id` in the list standing at `frame`; nil for one that takes no room there.
    private func box(of id: String, in frame: [Double]) -> Rect? {
        guard let holder = holders[id], holder.standsInItsList, let view = holder.shown?.placed, view.standsShown,
              let box = view.native.frameNumbers(), box.count >= 6, box[2] > 0, box[3] > 0 else { return nil }
        return Rect(x: box[4] - frame[4], y: box[5] - frame[5], width: box[2], height: box[3])
    }

    /// The list's view between what covers its edges, the list standing at `frame`; nil where they cover all of it.
    private func uncovered(of frame: [Double]) -> Rect? {
        let edges = viewportInsets
        let view = Rect(
            x: edges.left, y: edges.top, width: frame[2] - edges.left - edges.right, height: frame[3] - edges.top - edges.bottom)
        return view.width > 0 && view.height > 0 ? view : nil
    }

    /// Whether the item of `id` stands past the end of the list's view, where the user has not come yet.
    private func isAhead(_ id: String, in frame: [Double]) -> Bool {
        guard let box = box(of: id, in: frame), let view = uncovered(of: frame) else { return false }
        guard layout.isAcross else { return box.y >= view.y + view.height }
        return element?.layoutDirection == .rightToLeft ? box.x + box.width <= view.x : box.x >= view.x + view.width
    }

    /// The items in the list's view, the list standing at `frame`, in order, each with where it begins past what the list keeps clear.
    private func itemsInSight(in frame: [Double]) -> [(index: Int, id: String, offset: Double)] {
        let across = layout.isAcross
        var hits: [(index: Int, id: String, offset: Double)] = []
        for id in held {
            guard let index = itemPositions[id], let point = visibleOrigin(of: id, in: frame) else { continue }
            hits.append((index, id, across ? point.x - viewportInsets.left : point.y - viewportInsets.top))
        }
        return hits.sorted { $0.index < $1.index }
    }

    /// The records are about to change: the item kept is the one read now, where it stands now. A list scrolled since it last told
    /// a frame would be taken back by as much else.
    /// Design: docs/design/host/items.md#the-visible-rows
    func recordsWillChange() {
        guard restoring == nil, scrollTarget == nil, let element, element.frameRequest?.preserveItem == true, element.standsInSight,
              let frame = element.native.frameNumbers(), frame.count >= 6 else { return }
        if let first = itemsInSight(in: frame).first {
            anchor = (first.id, first.offset)
        } else if firstInSight(in: frame) != nil {
            // A header or a footer alone in sight: no item is read.
            anchor = nil
        }
    }

    /// Whether the list keeps what is read in its place as its records change.
    public var keepsPlace: Bool { element?.frameRequest?.preserveItem == true }

    func reportVisible() {
        guard let element, let request = element.frameRequest, request.items != nil || request.preserveItem,
              let frame = element.native.frameNumbers(), frame.count >= 6 else { return }
        let hits = itemsInSight(in: frame)
        if let waiting = restoring, request.preserveItem {
            let hit = hits.first { $0.id == waiting.id }
            // The cell's layout reports the next frame. An estimate spends no correction and proves no landing.
            // Design: docs/design/host/items.md#the-visible-rows
            if (hit != nil || waiting.attempts > 0), holders.contains(where: {
                $0.key == $0.value.identity && $0.value.standsInItsList && ($0.value.shown == nil || $0.value.needsItemLayout)
            }) { return }
            restoring = nil
            let delta = (hit?.offset ?? waiting.offset) - waiting.offset
            if waiting.attempts < 3, hit == nil || abs(delta) > 0.001 {
                restoring = (waiting.id, waiting.offset, waiting.attempts + 1)
                if hit == nil { bringItem?(waiting.id) } else { shiftContent?(delta) }
                keptEntryStands?(waiting.id)
                runtime?.frames.laidOut()
                return
            }
            if hit != nil, let first = firstInSight(in: frame) { keptEntryStands?(first) }
        }
        anchor = request.preserveItem ? hits.first.map { ($0.id, $0.offset) } : nil
        guard let report = request.items else { return }
        let now = hits.map(\.id)
        guard now != visible else { return }
        visible = now
        report(now)
    }

    /// Whether `changes`, the last taken, left the entry of `identity` and everything before it where they were.
    public func stands(_ identity: String, after changes: ItemsChanges) -> Bool {
        positions[identity].map(changes.leaves) ?? false
    }

    /// Nobody hears what shows: the items in sight are news to a handler that comes later.
    func nobodyHearsWhatShows() { visible = nil }

    /// The list keeps its place no more: nothing is brought back, or held.
    func placeIsKeptNoMore() {
        (anchor, restoring) = (nil, nil)
        keptEntryStands?(nil)
    }

    /// The first entry in the list's view, the list standing at `frame`: an item, a header or a footer.
    private func firstInSight(in frame: [Double]) -> String? {
        held.filter { origin(of: $0, in: frame) != nil }.min { positions[$0, default: .max] < positions[$1, default: .max] }
    }

    private func restore(_ previous: [String], after changes: ItemsChanges) {
        // An item still on its way back is the one kept, where it was to stand: another change came before it stood.
        let pending = restoring.map { (id: $0.id, offset: $0.offset) }
        let kept = pending ?? anchor
        let place = kept.flatMap { previous.firstIndex(of: $0.id) }
        // Records come or gone after what is read move nothing of it: nothing is brought back, under a scrolling hand too.
        if pending == nil, let place, changes.leaves(place), !laterRecordsMoveItems { return }
        restoring = nil
        keptEntryStands?(nil)
        guard let anchor = kept, let index = place, element?.frameRequest?.preserveItem == true, scrollTarget == nil
        else { return }
        let next = previous[index...].first(where: isItem) ?? previous[..<index].reversed().first(where: isItem)
        guard let next else {
            if let first = identities.first(where: isItem) {
                if bringItem != nil { restoring = (first, 0, 0) }
                else { scrollTarget = ItemsScrollTarget(identity: first, alignment: .start) }
            }
            return
        }
        if bringItem != nil {
            restoring = (next, anchor.offset, 0)
        } else {
            scrollTarget = ItemsScrollTarget(identity: next, alignment: .start)
        }
    }

    /// The cells of `element`, telling `runtime`.
    public init(_ element: MountedElement, in runtime: HostRuntime) {
        self.element = element
        element.cells = self
        self.runtime = runtime
        runtime.frames.watchRoom(of: self)
    }

    private var room = ListRoomWatch()

    /// Says, under `.emptyViewport`, where the list stands laid out by its toolkit with entries and no room to show
    /// one; asked once the host is at rest after the toolkit laid out.
    /// Design: docs/design/host/items.md#a-list-with-no-room
    public func checkRoom() {
        guard let element, element.lifecycle == .active,
              let frame = element.native.frameNumbers(), frame.count >= 4 else { return }
        let parent = element.parent
        let giver: ListRoomWatch.Giver
        switch parent?.type {
        case .stack?:
            let orientation = parent?.value(StackContract.orientation.token).flatMap(Orientation.init(memberValue:))
            let down = (orientation ?? .vertical) == .vertical
            giver = down == !layout.isAcross ? .stack : .parent("Stack")
        case .scrollView?: giver = .scroller
        default: giver = .parent(parent?.type.name ?? "window")
        }
        let folded = element.number(VisualElementContract.height.token) == 0
            || element.number(VisualElementContract.width.token) == 0
        let standing = ListRoomWatch.Standing(
            entries: itemPositions.count, inSight: element.standsInSight, width: frame[2], height: frame[3],
            foldedByAuthor: folded, foldedByUser: Self.inAPaneShut(element, width: frame[2] <= 0),
            parent: parent?.type.name ?? "window", giver: giver)
        if let words = room.complaint(standing) { runtime?.core.complain(words, code: .emptyViewport) }
    }

    /// Whether `element` stands in a split view's pane - itself or an element holding it - shut along the side it
    /// lacks, `width` or else height: every element with a frame on the way up to the pane stands with none of it.
    static func inAPaneShut(_ element: MountedElement, width: Bool) -> Bool {
        var each: MountedElement? = element
        while let holder = each {
            if let frame = holder.native.frameNumbers(), frame.count >= 4, (width ? frame[2] : frame[3]) > 0 { return false }
            if holder.parent?.type == .splitView { return true }
            each = holder.parent
        }
        return false
    }

    /// Takes the entries the element carries now; the changes from the ones before, or nil where they stand.
    @discardableResult
    public func takeEntries() -> ItemsChanges? {
        let now = element?.value(.items).flatMap(ItemsEntries.init(memberValue:)) ?? ItemsEntries(sections: [])
        if element?.frameRequest?.preserveItem != true { placeIsKeptNoMore() }
        guard now != entries else { return nil }
        let old = identities
        let items = Set(itemPositions.keys)
        entries = now
        identities = now.identities
        // Its first entries end it from the start: a host busy enough tells what shows only after the room has turned.
        if endTold == nil { endTold = identities.last }
        positions = Dictionary(identities.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        itemPositions = [:]
        itemsInOrder = now.sections.flatMap(\.items)
        for (position, identity) in itemsInOrder.enumerated() { itemPositions[identity] = position }
        if Set(itemPositions.keys) != items { endWatch.itemsCameOrWent() }
        held = held.filter { positions[$0] != nil }
        built = built.filter { positions[$0] != nil }
        // A cell holding an entry that went lets it go: the cells keep nothing of what the list no longer has.
        for (identity, holder) in holders.sorted(by: { $0.key < $1.key }) where positions[identity] == nil {
            if holder.identity == identity { holder.letGo() }
            holders[identity] = nil
        }
        if let scrollTarget, positions[scrollTarget.identity] == nil {
            self.scrollTarget = nil
            endAwaited()
        }
        let changes = ItemsChanges(from: old, to: identities)
        if !changes.isEmpty {
            stood = nil
            restore(old, after: changes)
        }
        return changes
    }

    // MARK: - The program's scroll

    /// The program scrolls the list to the item of `identity`, to stand where `alignment` says - held while a cell
    /// waits for its entry; `call`, where a caller awaits one, is answered once it stands, and a scroll asked before
    /// it ends.
    public func scroll(to identity: String, alignment: ScrollAlignment, answering call: HostActCall?) {
        endAwaited()
        placeIsKeptNoMore()
        (scrollTarget, stood) = (nil, nil)
        // An item gone between the call and its turn here is nowhere to stand.
        guard isItem(identity) else {
            if let call { CoreLink().cancel(call) }
            return
        }
        awaited = call
        scrollTarget = ItemsScrollTarget(identity: identity, alignment: alignment)
    }

    /// The collection laid out what its cells hold: the item to stand again, where one is held - let go after this
    /// once a cell shows its entry and no cell waits for one.
    /// Design: docs/design/host/items.md#scrolling-to-an-item
    public func laidOut() -> ItemsScrollTarget? {
        guard let scrollTarget else { return nil }
        let waiting = holders.contains { $0.key == $0.value.identity && $0.value.shown == nil }
        guard holder(of: scrollTarget.identity)?.shown != nil, !waiting else { return scrollTarget }
        (self.scrollTarget, stood) = (nil, scrollTarget)
        // The caller resumes after the host's last stand: an answer runs nothing before this pass returns.
        if let awaited { CoreLink().reply(awaited, []) }
        awaited = nil
        return scrollTarget
    }

    /// The list's room changed - its size, or what it keeps clear of the bars over it: the item the program scrolled
    /// to, to stand again where the program put it, held or stood since; nil once anything else moved the list.
    /// Design: docs/design/host/items.md#scrolling-to-an-item
    public func roomChanged() -> ItemsScrollTarget? {
        scrollTarget ?? stood
    }

    /// The list stood at its end as its room turned: its last item is brought to the end again, as one scrolled to is -
    /// until its height is known, where a toolkit guesses the heights of items out of sight. An item the program stood
    /// stays the program's, brought where it put it. Whether an item holds the list: none does one that a footer ends,
    /// which its host stands at its reach.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    public func keepsItsEnd() -> Bool {
        guard scrollTarget == nil else { return true }
        if let stood {
            scrollTarget = stood
            return true
        }
        guard let last = identities.last, isItem(last) else { return false }
        scroll(to: last, alignment: .end, answering: nil)
        return true
    }

    /// The entry the list ended by as the host last told the entries in view, before that the last it began with; nil for a
    /// list with none yet.
    private var endTold: String?

    /// Whether the list ends by the entry it ended by as its host last told what shows, none come after it: a list at its end
    /// as its room turns stays by that entry, and follows nothing that comes. Where it stands is its host's to say, and that
    /// may be told a frame later.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    public var endStands: Bool { endTold != nil && endTold == identities.last }

    /// The user may move the list - a drag, a wheel, a key, a press: where it stands is theirs. A press or a key that moves
    /// nothing leaves it where it was last told to stand, so what is read there is still what is kept.
    public func userScrolled() {
        restoring = nil
        scrollTarget = nil
        stood = nil
        keptEntryStands?(nil)
        endAwaited()
    }

    /// The list left: a scroll its caller awaits ends, and no room turning under it as it is drawn on stands an item again.
    func left() {
        placeIsKeptNoMore()
        (scrollTarget, stood) = (nil, nil)
        endAwaited()
    }

    /// Ends the scroll a caller awaits, which nothing answers any more: its caller hears its cancellation.
    private func endAwaited() {
        if let awaited { CoreLink().cancel(awaited) }
        awaited = nil
    }

    /// Down, across or in columns.
    public var layout: ItemsLayout {
        element?.value(.itemsLayout).flatMap(ItemsLayout.init(memberValue:)) ?? .list()
    }

    /// How many items the user can select.
    public var selectionMode: SelectionMode {
        element?.value(.selectionMode).flatMap(SelectionMode.init(memberValue:)) ?? .none
    }

    /// The selected identities, in the order they show.
    public var selected: [String] {
        element?.value(.selectedItems)?.strings ?? []
    }

    /// Whether `identity` is an item, not a header or a footer.
    public func isItem(_ identity: String) -> Bool {
        itemPositions[identity] != nil
    }

    // MARK: - The cells

    /// The collection asked `holder` for the entry of `identity`: the cell takes it - from a cell before, which
    /// then shows nothing - and its subtree: one built within reach of the cells, else built now with those within
    /// reach where the tree can build it, else with the turn under way.
    /// Design: docs/design/host/items.md#one-cell-an-entry
    public func hold(_ identity: String, in holder: any ItemHolder) {
        hold([(identity, holder)], endingShowing: [])
    }

    /// The cells that came near the view and those that went away from it, told together as one frame saw them: the
    /// ones gone let their entries go first, the ones near take theirs, and the tree is told once - for where the
    /// cells stand now.
    /// Design: docs/design/host/items.md#cells-told-together
    public func hold(_ near: [(identity: String, holder: any ItemHolder)], endingShowing gone: [any ItemHolder]) {
        for holder in gone { endShowing(in: holder) }
        for (identity, holder) in near {
            if let previous = holder.identity, previous != identity { letGo(previous, from: holder) }
            if let other = holders[identity], other !== holder { other.letGo() }
            holders[identity] = holder
            held.insert(identity)
        }
        if near.contains(where: { !built.contains($0.identity) || nearsTheBuiltEnd($0.identity) }) { tell() }
        for (identity, holder) in near where holders[identity] === holder {
            let item = item(identity)
            if holder.identity != identity || holder.shown !== item { holder.hold(identity, item) }
        }
    }

    /// `holder` comes on screen showing the entry of `identity`: a collection shows again, without asking for it, a
    /// cell that ended showing the entry a moment before and let it go - the cell takes it again.
    public func show(_ identity: String, in holder: any ItemHolder) {
        guard holders[identity] !== holder || holder.identity != identity || holder.shown == nil else { return }
        hold(identity, in: holder)
    }

    /// `holder` ended showing its entry, which no cell holds then where no other cell took it since; the tree lets
    /// it go once the cells move out of its reach.
    public func endShowing(in holder: any ItemHolder) {
        guard let identity = holder.identity else { return }
        letGo(identity, from: holder)
    }

    /// The tree's entries changed: every cell takes its entry as it is now - one built with the turn under way, built
    /// again after the one before was let go, or saying another size. Answers the cells that hold another for it.
    @discardableResult
    public func childrenChanged() -> [any ItemHolder] {
        var changed: [any ItemHolder] = []
        for (identity, holder) in holders.sorted(by: { $0.key < $1.key }) where holder.identity == identity {
            if holder.hold(identity, item(identity)) { changed.append(holder) }
        }
        if endAsked, !changed.isEmpty { runtime?.frames.asksForItsEnd(self) }
        return changed
    }

    /// The cell holding the entry of `identity`, where one does.
    public func holder(of identity: String) -> (any ItemHolder)? {
        guard let holder = holders[identity], holder.identity == identity else { return nil }
        return holder
    }

    /// `holder` lets the entry of `identity` go; the cells no longer hold it only where that cell still owns it.
    private func letGo(_ identity: String, from holder: any ItemHolder) {
        if holder.identity == identity { holder.letGo() }
        guard holders[identity] === holder else { return }
        holders[identity] = nil
        held.remove(identity)
    }

    /// The identity of a mounted entry; nil for anything else.
    public func identity(of item: MountedElement) -> String? {
        guard let element, item.parent === element, case .named(let identity) = item.id else { return nil }
        return identity
    }

    /// The mounted subtree of `identity`, where there is one.
    public func item(_ identity: String) -> MountedElement? {
        element?.children.first { $0.id == .named(identity) }
    }

    /// The actions on `identity`'s item as a list offers them to a swipe: the items of the context menu standing on
    /// it that can be chosen, in order - a line and a submenu left out, as a swipe shows neither.
    /// Design: docs/design/host/items.md#an-items-actions
    public func actions(of identity: String) -> [MenuEntry] {
        // The menu stands on the item's view, inside its anchor where one holds it.
        guard let menu = item(identity)?.placed?.children.first(where: { $0.type == .contextMenu }) else {
            return []
        }
        return MenuEntry.entries(of: menu).filter { $0.kind == .item && $0.isEnabled }
    }

    /// The user selected `identities` - every item selected now - told in the order they show; what the program
    /// selects is not the user's.
    public func userSelected(_ identities: some Sequence<String>) {
        guard !ProgramWrite.isWriting else { return }
        let ordered = Set(identities).filter(isItem).sorted { positions[$0, default: 0] < positions[$1, default: 0] }
        guard ordered != selected, let element, let runtime else { return }
        element.send(.selectedItemsChanged, [.strings(ordered)], in: runtime)
    }

    /// A pointer pressed the list on the item of `identity`, nil for none: the only item its click, let go, may open.
    public func pressBegan(on identity: String?) {
        pressedItem = identity
    }

    /// The pointer let go on the item of `identity`: that item where the press began on it - a row whose record changed
    /// under the press is the click of neither - else nil.
    public func pressEnded(on identity: String?) -> String? {
        defer { pressedItem = nil }
        guard let identity, identity == pressedItem, isItem(identity) else { return nil }
        return identity
    }

    /// The user tapped the item of `identity` - the `count`th tap of its run - where the toolkit's collection
    /// decides nothing of a tap (`ItemsTap`).
    public func userTapped(_ identity: String, count: Int) {
        guard isItem(identity) else { return }
        let tap = ItemsTap(on: identity, mode: selectionMode, selected: selected, count: count)
        if let selected = tap.selected { userSelected(selected) }
        if tap.opens { userActivated(identity) }
    }

    /// Whether the list, holding the keyboard, takes `key` (`ItemsKey`): Return, an arrow moving its selection.
    public func takes(_ key: Key) -> Bool {
        ItemsKey(key, items: entries.sections.flatMap(\.items), layout: layout, mode: selectionMode, selected: selected).isTaken
    }

    /// The user pressed `key` on the list holding the keyboard (`ItemsKey`); an item it opens stands selected as its
    /// opening is heard. What the key did: the host brings an item it selects into view.
    @discardableResult
    public func userPressed(_ key: Key) -> ItemsKey {
        let items = entries.sections.flatMap(\.items)
        let press = ItemsKey(key, items: items, layout: layout, mode: selectionMode, selected: selected)
        if let moved = press.selected { userSelected(moved) }
        if let item = press.opens { userActivated(item) }
        return press
    }

    /// The user opened the item of `identity`.
    public func userActivated(_ identity: String) {
        guard isItem(identity), let element, let runtime else { return }
        element.send(.itemActivated, [.string(identity)], in: runtime)
    }

    /// Asks the next display frame to check visibility after scrolling.
    public func viewportMoved() {
        runtime?.frames.laidOut()
        // An end told may be left by a scroll that brings no cell and takes none away.
        endAsked = endAsked || endWatch.isTold
        if endAsked { runtime?.frames.asksForItsEnd(self) }
    }

    /// The entries the toolkit holds in view, for the end reached. Near the end that is a guess until the list is laid out,
    /// an item not measured yet taken for a lower one: whether the user came to it is asked on the display's next frame.
    /// Design: docs/design/host/items.md#the-end-reached
    public func showing(_ inView: some Sequence<String>) {
        endTold = identities.last
        guard let element, let runtime else { return }
        runtime.frames.laidOut()
        guard element.handler(.endReached) != nil else { return }
        let last = seen(with: inView.compactMap { itemPositions[$0] }.max() ?? -1)
        // With no toolkit to lay it out, a list stands as it is told. An end told is left only once the layout says so: the
        // toolkit's word is as much a guess away from it.
        guard runtime.toolkit != nil, last >= max(nearEnd, 0) || last >= 0 && endWatch.isTold
        else { return tellEnd(last: last) }
        endAsked = true
        runtime.frames.asksForItsEnd(self)
    }

    /// Whether the user came to the end, or left it, by the toolkit's word, and the list has not said since: a toolkit laying
    /// out may name fewer items for a moment, so its word alone takes nothing back.
    private var endAsked = false

    /// The position the end is reached from: the last item's, less how many may follow the one in view.
    private var nearEnd: Int { itemPositions.count - 1 - max(element?.whole(.endReachedWithin) ?? 0, 0) }

    /// The list is laid out: the end is told where an item near it stands in view, every held item built and measured, and may
    /// be told again where none does. A hidden item takes no room: the user sees it with the one before it. Answers whether
    /// the question stands: it is asked again with the next layout, or as a cell takes its entry.
    func findEnd() -> Bool {
        guard endAsked, element?.lifecycle == .active else { return false }
        // A list out of sight, standing nowhere or covered whole shows the user nothing yet.
        guard element?.standsInSight == true, let frame = element?.native.frameNumbers(), frame.count >= 6, uncovered(of: frame) != nil else { return true }
        let nearEnd = nearEnd
        var (last, ahead, hidden, near) = (-1, Int.max, [Int](), false)
        for id in held {
            guard let position = itemPositions[id], let holder = holders[id], holder.standsInItsList else { continue }
            guard let shown = holder.shown, !holder.needsItemLayout else { return true }
            near = near || position >= nearEnd
            if shown.placed?.standsShown == false {
                hidden.append(position)
            } else if origin(of: id, in: frame) != nil {
                last = max(last, position)
            } else if isAhead(id, in: frame) {
                ahead = min(ahead, position)
            }
        }
        // Among hidden ones alone, the user is as far as the list holds them, short of the next that shows.
        last = seen(with: last < 0 ? hidden.filter { $0 < ahead }.max() ?? -1 : last)
        // With no item in view and none seen ahead, nothing says where the user is: the end is neither reached nor left.
        guard last >= 0 || ahead < Int.max else { return true }
        let isThere = last >= max(nearEnd, 0)
        endAsked = near && !isThere
        tellEnd(last: isThere ? last : nearEnd - 1)
        return endAsked
    }

    /// The last item the user sees with the one at `position` in view: the hidden ones after it take no room, and a toolkit may
    /// neither name them nor ask a cell for them, though their entries are built.
    private func seen(with position: Int) -> Int {
        guard itemsInOrder.indices.contains(position + 1), item(itemsInOrder[position + 1])?.placed?.standsShown == false
        else { return position }
        // A list filtered out may end in hundreds of them: its entries are looked through once for all.
        var entries: [String: MountedElement] = [:]
        for child in element?.children ?? [] {
            if case .named(let identity) = child.id { entries[identity] = child }
        }
        var last = position + 1
        while last + 1 < itemsInOrder.count, entries[itemsInOrder[last + 1]]?.placed?.standsShown == false { last += 1 }
        return last
    }

    /// Tells the end once for `last`, the position of the last item in view.
    private func tellEnd(last: Int) {
        guard let element, let runtime, element.handler(.endReached) != nil else { return }
        let within = element.whole(.endReachedWithin) ?? 0
        guard endWatch.reached(count: itemPositions.count, last: last, within: within) else { return }
        element.send(.endReached, [], in: runtime)
    }

    /// Tells the tree to build the entries within reach of the cells, in the order they show: as many before and
    /// after each cell as the cells hold, eight at least.
    /// Design: docs/design/host/items.md#within-reach
    private func tell() {
        guard let element, let runtime else { return }
        var within: [String] = []
        var end = -1
        for place in held.compactMap({ positions[$0] }).sorted() {
            let first = max(place - reach, end + 1)
            let last = min(place + reach, identities.count - 1)
            guard first <= last else { continue }
            within += identities[first...last]
            end = last
        }
        built = Set(within)
        element.send(.itemsReachChanged, [.strings(within)], in: runtime)
    }

    /// How many entries before and after each cell the tree builds: as many as the cells hold, eight at least.
    private var reach: Int { max(8, held.count) }

    /// Whether `identity` stands within half a reach of the end of the entries built: a cell coming that near asks
    /// for the next ones before it finds one unbuilt, so each render builds about half a reach.
    /// Design: docs/design/host/items.md#within-reach
    private func nearsTheBuiltEnd(_ identity: String) -> Bool {
        guard let place = positions[identity] else { return false }
        let half = reach / 2
        return !built.contains(identities[min(place + half, identities.count - 1)])
            || !built.contains(identities[max(place - half, 0)])
    }
}
