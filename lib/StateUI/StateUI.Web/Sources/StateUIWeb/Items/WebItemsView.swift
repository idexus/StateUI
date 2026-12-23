// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An ItemsView: a scroller over a cell for each entry, laid out by CSS as a list down, a row across or a grid of
/// columns as wide as fit, a header and a footer across the whole grid; a cell holds its entry's subtree while the
/// browser says it is near the view (`ItemHolders`). The list is a room: it asks for none, and stands where it is put.
/// Design: docs/design/platforms/web/items.md
@MainActor
final class WebItemsView: WebDOMView {
    let holders: ItemHolders

    private let content = WebDOMView(tag: "div")
    private var made: [String: WebItemCell] = [:]
    private var order: [WebItemCell] = []
    private var byNode: [Int32: WebItemCell] = [:]

    /// What hears the cells coming near the view and going away.
    private var nearness: Int32 = 0
    private var shape = ItemsLayout.list()
    private var mode = SelectionMode.none
    private var exposed = true

    override var role: String? { mode == .none ? "list" : "listbox" }

    /// The entries near the view now, which the end reached is told from.
    private var near: Set<String> = []

    init(holders: ItemHolders) {
        self.holders = holders
        super.init(tag: "div")
        attribute("class", "stateui-items")
        listen("scroll") { [weak self] in
            self?.noteEnd()
            self?.holders.viewportMoved()
            self?.scrollEdgesChanged()
        }
        // The room an empty cell keeps, down and across, as every host's does (`ItemHolders.estimatedExtent`).
        style("--stateui-item-down", WebCSS.pixels(ItemHolders.estimatedExtent(across: false)))
        style("--stateui-item-across", WebCSS.pixels(ItemHolders.estimatedExtent(across: true)))
        style("--stateui-selection-highlight", WebCSS.number(SelectionHighlight.opacity * 100) + "%")
        content.attribute("class", "stateui-items-content")
        WebRelay.insert(content.node, into: node, at: 0)
        // Items coming and going move how far the list reaches, and its room how much of it shows: no scroll tells either.
        content.followSize { [weak self] in
            guard let self else { return }
            if room.isStanding(in: WebScrollerPadding.size(of: self)) { noteEnd() }
            scrollEdgesChanged()
        }
        followSize { [weak self] in
            guard let self else { return }
            WebScrollerPadding.keepTheEnd(of: self, in: &room)
            // The browser laid the entries out in other rows already: the end is told from where the list stood before.
            if endStood != nil, endStood == holders.identities.last, !holders.keepsItsEnd() { standAtItsReach() }
            scrollEdgesChanged()
            // The item the program scrolled to stands again in a room that turned.
            // Design: docs/design/host/items.md#scrolling-to-an-item
            stand(holders.roomChanged())
        }
        lay(.list())
        hear(.listKey) { [weak self] in self?.pressed() }
        // The user taking the list: where it stands is theirs.
        for event in ["wheel", "touchstart", "pointerdown", "keydown"] {
            listen(event) { [weak self] in self?.holders.userScrolled() }
        }
        nearness = held(WebRelay.listener { [weak self] in self?.nearnessChanged() })
    }

    /// The last entry, as the list last stood at its end; nil where it stood elsewhere, or its entries grew past it.
    private var endStood: String?

    private func noteEnd() {
        guard WebRelay.isLaidOut(node) else { return }
        let (at, reach) = (WebElement.standing(self), WebElement.reach(self))
        // The browser rounds each number to a pixel its own way, and counts across below nought right to left.
        let ends = shape.isAcross ? reach.x > 0 && abs(at.x) >= reach.x - 1 : reach.y > 0 && at.y >= reach.y - 1
        endStood = ends ? holders.identities.last : nil
    }

    private func standAtItsReach() {
        let reach = WebElement.reach(self)
        if shape.isAcross { WebRelay.setNumber(node, "scrollLeft", isRightToLeft ? -reach.x : reach.x) }
        else { WebRelay.setNumber(node, "scrollTop", reach.y) }
    }

    // MARK: - What the tree says

    /// The entries, the layout, how many may be selected and which are.
    func apply(layout: ItemsLayout, mode: SelectionMode) {
        if holders.bringItem == nil {
            holders.bringItem = { [weak self] identity in
                guard let self else { return }
                stand(ItemsScrollTarget(identity: identity, alignment: .start))
            }
            holders.shiftContent = { [weak self] delta in
                guard let self else { return }
                var point = WebRelay.scroll(of: node)
                if shape.isAcross { point.x += delta } else { point.y += delta }
                WebRelay.scroll(node, to: point)
            }
        }
        if layout != shape { lay(layout) }
        let turned = mode != self.mode
        self.mode = mode
        let entriesChanged = holders.takeEntries() != nil
        if entriesChanged { writeEntries() }
        if entriesChanged || turned { writeRoles() }
        let selected = Set(holders.selected)
        for cell in order where holders.isItem(cell.entry) {
            cell.attribute("aria-selected", mode == .none ? nil : selected.contains(cell.entry) ? "true" : "false")
        }
        writeRole()
    }

    override func setAccessibility(_ description: AccessibilityDescription) {
        exposed = description.isElement(standing: true)
        super.setAccessibility(description)
    }

    override func writeRole() {
        super.writeRole()
        attribute("tabindex", exposed ? "0" : nil)
        attribute("aria-multiselectable", exposed && mode == .multiple ? "true" : nil)
        let active = exposed && mode == .single ? holders.selected.first.flatMap { made[$0]?.optionID } : nil
        attribute("aria-activedescendant", active)
    }

    /// The tree's entries changed: every cell shows the subtree its entry has now, and the entry the program scrolled
    /// to stands again from the cells built.
    func childrenChanged() {
        holders.childrenChanged()
        stand(holders.laidOut())
    }

    /// A cell for each entry, in order: one already made keeps its room, one new is watched for coming near; the
    /// cells of entries gone go in the order they stood.
    private func writeEntries() {
        var kept: [String: WebItemCell] = [:]
        let before = order
        order = holders.identities.map { identity in
            let cell = made[identity] ?? makeCell(identity)
            kept[identity] = cell
            return cell
        }
        for cell in before where kept[cell.entry] !== cell {
            holders.endShowing(in: cell)
            cell.release()
        }
        made = kept
        byNode = Dictionary(uniqueKeysWithValues: order.map { ($0.node, $0) })
        near = near.filter { kept[$0] != nil }
        for (index, cell) in order.enumerated() {
            WebRelay.insert(cell.node, into: content.node, at: index)
            cell.attribute("data-part", holders.isItem(cell.entry) ? nil : "")
        }
    }

    /// Each cell's role: an item, an option where the user selects, or nothing for a header's or a footer's.
    private func writeRoles() {
        for cell in order {
            let item = holders.isItem(cell.entry)
            cell.attribute("role", item ? (mode == .none ? "listitem" : "option") : "presentation")
            cell.attribute("id", item && mode != .none ? cell.optionID : nil)
        }
    }

    private func makeCell(_ identity: String) -> WebItemCell {
        let cell = WebItemCell(identity)
        cell.across = shape.isAcross
        // A finger's press taps an item as a button takes one (`ButtonPress`), each tap a run of its own; any other
        // tap is its click - the pointer's, counted in its run as the page counts it, the keyboard's or a screen
        // reader's, a run of one. A finger's click comes after the tap its press told.
        cell.hearPress { [weak self, weak cell] phase, at, size, byFinger in
            guard let self, let cell else { return }
            let over = ButtonPress.isOver(at, in: size, byFinger: byFinger)
            let tapped = cell.press.step(phase, over: over).contains(.tapped)
            cell.acceptsPointerClick = tapped && !byFinger
            if tapped && byFinger { holders.userTapped(cell.entry, count: 1) }
        }
        cell.hear(.itemTap) { [weak self, weak cell] in
            guard let self, let cell else { return }
            let count = WebRelay.eventClicks
            guard count == 0 || cell.acceptsPointerClick else { return }
            cell.acceptsPointerClick = false
            holders.userTapped(cell.entry, count: max(1, count))
        }
        WebRelay.watchNearness(cell.node, of: node, nearness)
        return cell
    }

    /// Cells came near the view or went away from it, all a frame saw: those going keep the room they take, read
    /// before any changes, the cells take their entries together, telling the tree once, and the item the program
    /// scrolled to stands again once they all have.
    /// Design: docs/design/platforms/web/items.md#a-cell-an-entry
    private func nearnessChanged() {
        var coming: [(identity: String, holder: any ItemHolder)] = []
        var going: [WebItemCell] = []
        for (element, isNear) in WebRelay.eventNearness {
            guard let cell = byNode[element] else { continue }
            if isNear {
                near.insert(cell.entry)
                coming.append((cell.entry, cell))
            } else {
                near.remove(cell.entry)
                going.append(cell)
            }
        }
        for cell in going { cell.measureRoom() }
        holders.hold(coming, endingShowing: going)
        stand(holders.laidOut())
        holders.showing(near)
    }

    /// The layout as CSS: a column, a row, or a grid of as many columns as fit the narrowest width.
    private func lay(_ layout: ItemsLayout) {
        shape = layout
        for cell in order { cell.across = layout.isAcross }
        switch layout {
        case .list(let spacing):
            attribute("data-layout", "list")
            content.style("gap", WebCSS.pixels(spacing))
            content.style("grid-template-columns", nil)
        case .row(let spacing):
            attribute("data-layout", "row")
            content.style("gap", WebCSS.pixels(spacing))
            content.style("grid-template-columns", nil)
        case .grid(let width, let spacing):
            attribute("data-layout", "grid")
            content.style("gap", WebCSS.pixels(spacing))
            let narrowest = WebCSS.pixels(width) ?? "0px"
            content.style("grid-template-columns", "repeat(auto-fill, minmax(min(100%, \(narrowest)), 1fr))")
        }
    }

    /// Scrolls the entry of `identity` into view at once, standing where `alignment` says - and again as the cells near
    /// it come and take their entries, while the host layer holds it. A scroll gliding there would build every entry
    /// it passed, each then keeping its own size, and the entry would stand elsewhere when it arrived.
    /// Design: docs/design/platforms/web/items.md#scrolling-to-an-item
    func scroll(to identity: String, alignment: ScrollAlignment, answering call: HostActCall?) {
        holders.scroll(to: identity, alignment: alignment, answering: call)
        stand(holders.scrollTarget)
        // An item whose cell shows it already, no cell waiting, stands now: no cell comes to say it does.
        stand(holders.laidOut())
    }

    /// A key pressed on the list itself: what `ItemsKey` takes reaches nothing else, and an item it selects is
    /// brought into view.
    private func pressed() {
        let key: Key = switch Int(WebRelay.eventDetail) {
        case 1: .upArrow
        case 2: .downArrow
        default: .return
        }
        let press = holders.userPressed(key)
        guard press.isTaken else { return }
        WebRelay.takeEvent()
        if let item = press.selected?.first { stand(ItemsScrollTarget(identity: item, alignment: .nearest)) }
    }

    /// Scrolls the entry `target` names into view, standing where its alignment says.
    private func stand(_ target: ItemsScrollTarget?) {
        guard let target, let cell = made[target.identity] else { return }
        WebRelay.scrollIntoView(cell.node, alignment: target.alignment.rawValue)
    }

    override func release() {
        for cell in order { cell.release() }
        content.release()
        super.release()
    }

    /// The author's padding, and what the list keeps clear of what stands over it (`keepClear`).
    private var padded = WebScrollerPadding()

    var scrollClearances = ScrollClearances()

    /// The room its items stand in.
    var room = ScrollerRoom()

    /// What it padded itself by last.
    private var written = WebScrollerPadding()

    func applyClearance(_ clearance: Clearance) {
        holders.viewportInsets = clearance
        padded.clearance = clearance
        pad()
    }

    /// Pads the list as `padded` says, where it says otherwise than it did, in one write.
    private func pad() {
        guard padded != written else { return }
        written = padded
        WebScrollerPadding.keepingTheEnd(of: self) { padded.write(on: self) }
        stand(holders.roomChanged())
    }

    override func setDirection(_ direction: LayoutDirection) {
        super.setDirection(direction)
        padded.write(on: self)
    }
}
