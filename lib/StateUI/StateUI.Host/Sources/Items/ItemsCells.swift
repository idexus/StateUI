// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A cell of a platform's collection, as the host layer holds it to the entry it shows.
@_spi(Host) @MainActor public protocol ItemsHolding: AnyObject {
    /// The identity the cell holds, where it holds one.
    var identity: String? { get }

    /// The entry whose subtree the cell shows, where it shows one.
    var shown: MountedElement? { get }

    /// Holds the entry of `identity`, showing `item`'s subtree, or nothing until it is built.
    func hold(_ identity: String, _ item: MountedElement?)

    /// Holds nothing, and shows nothing.
    func letGo()
}

@_spi(Host) extension ItemsHolding {
    /// Whether the cell is to show `item` anew, its view `showing` a subtree or not: another entry than it shows, an
    /// entry where its view shows nothing, or nothing where its view shows one.
    public func showsAnew(_ item: MountedElement?, viewShowing showing: Bool) -> Bool {
        item !== shown || showing != (item != nil)
    }
}

/// What a platform's collection holds of one ItemsView, and what it tells the tree - alike on every host: the
/// entries in order, the ones held in cells and built for them, the user's choice and opening in the list's order,
/// and the end reached.
/// Design: docs/design/host/items.md
@_spi(Host) @MainActor public final class ItemsCells {
    /// The room a cell keeps along the list before any entry is measured: a row's height down, an item's width
    /// across - so the collection asks for about as many entries as it shows.
    /// Design: docs/design/host/items.md#a-cell-before-its-entry
    public static func estimatedExtent(across: Bool) -> Double {
        across ? 100 : 44
    }

    /// The size of `holding`'s content, offered `width`: its entry's, `measured`, where it shows one - and an
    /// item's is the room the list's items take along it then; else the room the items last took, the estimate
    /// before any - so a cell given another entry answers as the one before it did.
    /// Design: docs/design/host/items.md#a-cell-before-its-entry
    public func contentSize(
        of holding: any ItemsHolding, across: Bool, width: Double?, showing: Bool, measured: () -> LayoutSize
    ) -> LayoutSize {
        guard showing else {
            let extent = itemsTook.flatMap { $0.across == across ? $0.extent : nil }
                ?? Self.estimatedExtent(across: across)
            return across ? LayoutSize(width: extent, height: 0) : LayoutSize(width: width ?? 0, height: extent)
        }
        let size = measured()
        let along = across ? size.width : size.height
        if let identity = holding.identity, isItem(identity), along.isFinite, along > 0 {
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

    /// Every entry's identity in the order it shows.
    public private(set) var identities: [String] = []

    private var positions: [String: Int] = [:]
    private var itemPositions: [String: Int] = [:]
    private var held: Set<String> = []
    private var endWatch = EndReachedWatch()

    /// The one cell holding each entry: a subtree stands in one cell at a time.
    private var holders: [String: any ItemsHolding] = [:]

    /// The entries the tree was last told to build: those within reach of the cells.
    private var built: Set<String> = []

    /// The item the program scrolled to, which the host stands again after every pass while a cell waits for its
    /// entry: a cell measured as its entry comes moves the items after it.
    /// Design: docs/design/host/items.md#scrolling-to-an-item
    public private(set) var scrollTarget: ItemsScrollTarget?

    /// The item the program last stood, kept past its standing while nothing else moved the list - no scroll of the
    /// user's, no other of the program's, no entry come or gone - so a room that changes stands it again.
    private var stood: ItemsScrollTarget?

    /// The cells of `element`, telling `runtime`.
    public init(_ element: MountedElement, in runtime: HostRuntime) {
        self.element = element
        self.runtime = runtime
    }

    /// Takes the entries the element carries now; the changes from the ones before, or nil where they stand.
    @discardableResult
    public func takeEntries() -> ItemsChanges? {
        let now = element?.value(.items).flatMap(ItemsEntries.init(memberValue:)) ?? ItemsEntries(sections: [])
        guard now != entries else { return nil }
        let old = identities
        let items = Set(itemPositions.keys)
        entries = now
        identities = now.identities
        positions = Dictionary(identities.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        itemPositions = [:]
        for (position, identity) in now.sections.flatMap(\.items).enumerated() {
            itemPositions[identity] = position
        }
        if Set(itemPositions.keys) != items { endWatch.itemsCameOrWent() }
        held = held.filter { positions[$0] != nil }
        built = built.filter { positions[$0] != nil }
        // A cell holding an entry that went lets it go: the cells keep nothing of what the list no longer has.
        for (identity, holding) in holders.sorted(by: { $0.key < $1.key }) where positions[identity] == nil {
            if holding.identity == identity { holding.letGo() }
            holders[identity] = nil
        }
        if let scrollTarget, positions[scrollTarget.identity] == nil { self.scrollTarget = nil }
        if old != identities { stood = nil }
        return ItemsChanges(from: old, to: identities)
    }

    // MARK: - The program's scroll

    /// The program scrolls the list to the item of `identity`, to stand where `anchor` says - held while a cell
    /// waits for its entry.
    public func scroll(to identity: String, anchor: ScrollAnchor) {
        scrollTarget = ItemsScrollTarget(identity: identity, anchor: anchor)
        stood = nil
    }

    /// The collection laid out what its cells hold: the item to stand again, where one is held - let go after this
    /// once a cell shows its entry and no cell waits for one.
    /// Design: docs/design/host/items.md#scrolling-to-an-item
    public func laidOut() -> ItemsScrollTarget? {
        guard let scrollTarget else { return nil }
        let waiting = holders.contains { $0.key == $0.value.identity && $0.value.shown == nil }
        if holding(of: scrollTarget.identity)?.shown != nil, !waiting { (self.scrollTarget, stood) = (nil, scrollTarget) }
        return scrollTarget
    }

    /// The list's room changed - its size, or what it keeps clear of the bars over it: the item the program scrolled
    /// to, to stand again where the program put it, held or stood since; nil once anything else moved the list.
    /// Design: docs/design/host/items.md#scrolling-to-an-item
    public func roomChanged() -> ItemsScrollTarget? {
        scrollTarget ?? stood
    }

    /// The user moved the list: where it stands is theirs.
    public func userScrolled() {
        scrollTarget = nil
        stood = nil
    }

    /// Down, across or in columns.
    public var layout: ItemsLayout {
        element?.value(.itemsLayout).flatMap(ItemsLayout.init(memberValue:)) ?? .list()
    }

    /// How many items the user can choose.
    public var selectionMode: SelectionMode {
        element?.value(.selectionMode).flatMap(SelectionMode.init(memberValue:)) ?? .none
    }

    /// The chosen identities, in the order they show.
    public var selected: [String] {
        element?.value(.selectedItems)?.strings ?? []
    }

    /// Whether `identity` is an item, not a header or a footer.
    public func isItem(_ identity: String) -> Bool {
        itemPositions[identity] != nil
    }

    // MARK: - The cells

    /// The collection asked `holding` for the entry of `identity`: the cell takes it - from a cell before, which
    /// then shows nothing - and its subtree: one built within reach of the cells, else built now with those within
    /// reach where the tree can build it, else with the turn under way.
    /// Design: docs/design/host/items.md#one-cell-an-entry
    public func hold(_ identity: String, in holding: any ItemsHolding) {
        hold([(identity, holding)], endingShowing: [])
    }

    /// The cells that came near the view and those that went away from it, told together as one frame saw them: the
    /// ones gone let their entries go first, the ones near take theirs, and the tree is told once - for where the
    /// cells stand now.
    /// Design: docs/design/host/items.md#cells-told-together
    public func hold(_ near: [(identity: String, holding: any ItemsHolding)], endingShowing gone: [any ItemsHolding]) {
        for holding in gone { endShowing(in: holding) }
        for (identity, holding) in near {
            if let previous = holding.identity, previous != identity { letGo(previous, from: holding) }
            if let other = holders[identity], other !== holding { other.letGo() }
            holders[identity] = holding
            held.insert(identity)
        }
        if near.contains(where: { !built.contains($0.identity) || nearsTheBuiltEnd($0.identity) }) { tell() }
        for (identity, holding) in near where holders[identity] === holding {
            let item = item(identity)
            if holding.identity != identity || holding.shown !== item { holding.hold(identity, item) }
        }
    }

    /// `holding` comes on screen showing the entry of `identity`: a collection shows again, without asking for it, a
    /// cell that ended showing the entry a moment before and let it go - the cell takes it again.
    public func show(_ identity: String, in holding: any ItemsHolding) {
        guard holders[identity] !== holding || holding.identity != identity || holding.shown == nil else { return }
        hold(identity, in: holding)
    }

    /// `holding` ended showing its entry, which no cell holds then where no other cell took it since; the tree lets
    /// it go once the cells move out of its reach.
    public func endShowing(in holding: any ItemsHolding) {
        guard let identity = holding.identity else { return }
        letGo(identity, from: holding)
    }

    /// The tree's entries changed: every cell shows the subtree its entry has now - one built with the turn under
    /// way, or built again after the one before was let go. Answers the cells that took another.
    @discardableResult
    public func childrenChanged() -> [any ItemsHolding] {
        var changed: [any ItemsHolding] = []
        for (identity, holding) in holders.sorted(by: { $0.key < $1.key }) where holding.identity == identity {
            let item = item(identity)
            guard holding.shown !== item else { continue }
            holding.hold(identity, item)
            changed.append(holding)
        }
        return changed
    }

    /// The cell holding the entry of `identity`, where one does.
    public func holding(of identity: String) -> (any ItemsHolding)? {
        guard let holding = holders[identity], holding.identity == identity else { return nil }
        return holding
    }

    /// `holding` lets the entry of `identity` go; the cells no longer hold it only where that cell still owns it.
    private func letGo(_ identity: String, from holding: any ItemsHolding) {
        if holding.identity == identity { holding.letGo() }
        guard holders[identity] === holding else { return }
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

    /// The user chose `chosen` - every item chosen now - told in the order they show; what the program selects is
    /// not the user's.
    public func userChose(_ chosen: some Sequence<String>) {
        guard !ProgramWrite.isWriting else { return }
        let ordered = Set(chosen).filter(isItem).sorted { positions[$0, default: 0] < positions[$1, default: 0] }
        guard ordered != selected, let element, let runtime else { return }
        element.send(.selectedItemsChanged, [.strings(ordered)], in: runtime)
    }

    /// The user tapped the item of `identity`, where the toolkit's collection decides nothing of a tap (`ItemsTap`).
    public func userTapped(_ identity: String) {
        guard isItem(identity) else { return }
        let tap = ItemsTap(on: identity, mode: selectionMode, chosen: selected)
        if let chosen = tap.chosen { userChose(chosen) }
        if tap.opens { userActivated(identity) }
    }

    /// The user opened the item of `identity`.
    public func userActivated(_ identity: String) {
        guard isItem(identity), let element, let runtime else { return }
        element.send(.itemActivated, [.string(identity)], in: runtime)
    }

    /// The entries in view now, the list's view moved: whoever reads a frame says it on the display's next frame, and
    /// the end is told reached as the last item among them comes near the last of all.
    /// Design: docs/design/host/items.md#the-view-moving
    public func showing(_ inView: some Sequence<String>) {
        guard let element, let runtime else { return }
        runtime.frames.laidOut()
        guard element.handler(.endReached) != nil else { return }
        let last = inView.compactMap { itemPositions[$0] }.max() ?? -1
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
        element.send(.realizedChanged, [.strings(within)], in: runtime)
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
