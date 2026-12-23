// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// An ItemsView: AndroidX's recycler over the list's identities, in the relay's `StateUIItemsView`, a cell holding
/// each entry's subtree as the recycler binds it (`ItemHolders`). The recycler scrolls, reuses its cells and tells
/// TalkBack; StateUI builds what a cell holds and decides what a tap selects and opens (`ItemsTap`).
/// Design: docs/design/platforms/android/items.md
@MainActor
final class AndroidItemsView: AndroidView, AndroidRefreshing, InsetScroller {
    let holders: ItemHolders

    private var layout = ItemsLayout.list()
    private var placement: AndroidItemsPlacement?
    private var selection: Selection?

    /// Every cell the recycler asked for: its pool keeps each one, so each is the list's for as long as it stands.
    private var made: [AndroidItemCell] = []

    /// Whether the list left the tree: what the recycler still says is heard by nobody.
    private var released = false

    /// Whether the motion of a change or of a scroll the tree asks for is left out.
    private let reducesMotion: () -> Bool

    var onRefreshPulled: (() -> Bool)?

    /// The swipe to refresh the recycler stands in, from the first time its parent holds it.
    private lazy var pull: AndroidRefresh = {
        let pull = AndroidRefresh(number: number)
        Java.call(pull.layout.reference, JavaAPI.addView, .object(reference), .int(-1), .int(-1))
        return pull
    }()

    var refresh: AndroidRefresh? { pull }

    /// The swipe to refresh, which its parent holds and places.
    override var outermost: jobject { pull.layout.reference }

    /// What the cells show selected, how many the user may select, and whether a tap does anything.
    private struct Selection: Equatable {
        var selected: [String]
        var mode: SelectionMode
        var tappable: Bool
    }

    init(holders: ItemHolders, reducesMotion: @escaping () -> Bool) {
        self.holders = holders
        self.reducesMotion = reducesMotion
        super.init { number in
            Java.new(JavaAPI.itemsView, JavaAPI.newItemsView, .object(AndroidRuntime.context), .long(number))
        }
    }

    // MARK: - What the tree says

    /// The entries, the layout, how many may be selected and which are.
    func apply(layout: ItemsLayout, mode: SelectionMode) {
        if holders.bringItem == nil {
            holders.bringItem = { [weak self] identity in
                guard let self else { return }
                Java.frame {
                    Java.call(reference, JavaAPI.scrollToItem, .object(Java.string(identity)),
                              .int(ScrollAlignment.start.rawValue), .bool(false))
                }
            }
            holders.shiftContent = { [weak self] delta in
                guard let self else { return }
                Java.call(reference, JavaAPI.scrollItemsAlong, .int(pixels(delta)))
            }
        }
        let old = holders.identities.count
        let changes = holders.takeEntries()
        self.layout = layout
        let placement = place()
        if let changes {
            writeEntries(changes, placement: placement, animated: old > 0 && !reducesMotion())
        } else if placement != self.placement {
            writePlacement(placement)
        }
        self.placement = placement

        let selection = Selection(
            selected: holders.selected, mode: mode,
            tappable: mode != .none || holders.element?.handler(.itemActivated) != nil)
        guard selection != self.selection else { return }
        self.selection = selection
        Java.frame {
            let selected = Java.strings(selection.selected)
            Java.call(
                reference, JavaAPI.setItemsSelection, .object(selected), .int(selection.mode.rawValue),
                .bool(selection.tappable))
        }
    }

    /// Places the list at `place`: a grid's columns follow its width, told before the recycler lays its cells out in
    /// it; at its end, it stays at its end as its room changes - an inset growing beside it.
    override func layout(_ place: Rect) {
        if case .grid = layout, place.width != width {
            width = place.width
            placeColumns()
        }
        let before = standing
        super.layout(place)
        // The recycler lays out from its first item. Design: docs/design/host/layout.md#a-scrollers-end
        guard let turn = room.laidOut(in: Size(width: place.width, height: place.height), from: before) else { return }
        standsAgain(turn)
        // One brought from out of sight is laid out in the pass under way, the same frame: asked for here, no other would come.
        super.layout(place)
    }

    /// Stands the list where it stood in a room that turned: at its end, its last entry there again whatever row it stands in
    /// now, or the item the program put somewhere, which stays the program's.
    private func standsAgain(_ turn: ScrollerRoom.Turn) {
        let ends = turn.wasAtEnd && holders.endStands
        if ends, !holders.keepsItsEnd(), let last = holders.identities.last {
            return stand(ItemsScrollTarget(identity: last, alignment: .end), by: JavaAPI.standItemAgain)
        }
        if !ends, let end = turn.end {
            let after = standing.offset
            let along = layout.isAcross ? end.x - after.x : end.y - after.y
            Java.call(reference, JavaAPI.scrollItemsAlong, .int(pixels(along)))
        }
        // The item the program scrolled to stands again. Design: docs/design/host/items.md#scrolling-to-an-item
        if let target = holders.roomChanged() { stand(target, by: JavaAPI.standItemAgain) }
    }

    /// The room its items stand in.
    private var room = ScrollerRoom()

    /// The width the list was last given, in points.
    private var width = 0.0

    private func place() -> AndroidItemsPlacement {
        AndroidItemsPlacement(holders.entries, layout: layout, width: holders.uncoveredWidth(width), density: density)
    }

    /// Writes how the entries stand, where the width their columns share, the list's own or what it keeps clear of it, has them
    /// stand otherwise.
    private func placeColumns() {
        let placement = self.place()
        guard placement != self.placement else { return }
        self.placement = placement
        writePlacement(placement)
    }

    /// The identities with their kinds, columns and room, and the changes as runs.
    private func writeEntries(_ changes: ItemsChanges, placement: AndroidItemsPlacement, animated: Bool) {
        if placement.layoutKind != self.placement?.layoutKind || placement.columns != self.placement?.columns {
            writePlacement(placement)
        }
        Java.frame {
            let identities = Java.strings(holders.identities)
            let runs = { (runs: [Range<Int>]) in Java.ints(runs.flatMap { [Int32($0.lowerBound), Int32($0.count)] }) }
            Java.call(
                reference, JavaAPI.setItemsEntries, .object(identities), .object(Java.ints(placement.kinds)),
                .object(Java.ints(placement.spans)), .object(Java.ints(placement.insets)),
                .object(runs(changes.removedRuns)), .object(runs(changes.insertedRuns)), .bool(animated))
        }
    }

    private func writePlacement(_ placement: AndroidItemsPlacement) {
        Java.frame {
            Java.call(
                reference, JavaAPI.setItemsPlacement, .int(placement.layoutKind), .int(Int32(placement.columns)),
                .object(Java.ints(placement.spans)), .object(Java.ints(placement.insets)))
        }
    }

    /// The tree's entries changed: every cell shows the subtree its entry has now (`ItemHolders.childrenChanged`).
    func childrenChanged() {
        holders.childrenChanged()
    }

    /// An entry's size would change: the cell holding it is measured again.
    func remeasure(_ item: MountedElement) {
        guard let identity = holders.identity(of: item) else { return }
        (holders.holder(of: identity) as? AndroidItemCell)?.invalidateMeasurements()
    }

    // MARK: - What the recycler says

    /// A new cell, of an item or of a header or a footer; the list keeps it.
    func makeCell(item: Bool) -> AndroidItemCell {
        let cell = AndroidItemCell(item: item)
        cell.list = self
        made.append(cell)
        return cell
    }

    /// The recycler bound `cell` to the entry of `identity`.
    func held(_ identity: String, in cell: AndroidItemCell) {
        guard !released else { return }
        cell.across = layout.isAcross
        holders.hold(identity, in: cell)
    }

    /// `cell` came on screen showing the entry of `identity`: the recycler shows a cell it kept aside again without
    /// binding it.
    func shown(_ identity: String, in cell: AndroidItemCell) {
        guard !released else { return }
        holders.show(identity, in: cell)
    }

    /// The recycler let `cell` go into its pool.
    func letGo(_ cell: AndroidItemCell) {
        guard !released else { return }
        holders.endShowing(in: cell)
    }

    /// The items in view, told once a scroll or a layout is over: the edges over the list follow them.
    func showing(_ identities: [String]) {
        guard !released else { return }
        holders.showing(identities)
        scrollEdgesChanged()
    }

    // MARK: - A page's scroller

    /// What the list keeps clear of the bars over it, in points: the recycler's own padding, its items drawn through.
    private var kept = Clearance.none

    var scrollClearances = ScrollClearances()

    /// Keeps `clearance` clear: its first and last items scroll out from under the bars, the items standing where they
    /// stood counted from its edge.
    /// Design: docs/design/platforms/android/items.md#scrolling-to-an-item
    func applyClearance(_ clearance: Clearance) {
        holders.viewportInsets = clearance
        guard clearance != kept else { return }
        room.keepClear(clearance, from: standing)
        kept = clearance
        Java.call(reference, JavaAPI.setClipToPadding, .bool(false))
        Java.call(
            reference, JavaAPI.itemsPad, .int(pixels(clearance.left)), .int(pixels(clearance.top)),
            .int(pixels(clearance.right)), .int(pixels(clearance.bottom)))
        if case .grid = layout { placeColumns() }
    }

    var standing: (offset: Point, reach: Point) {
        let along = Double(Java.callInt(reference, JavaAPI.itemsScrolled)) / density
        let farthest = Double(Java.callInt(reference, JavaAPI.itemsReach)) / density
        return layout.isAcross ? (Point(x: along, y: 0), Point(x: farthest, y: 0))
            : (Point(x: 0, y: along), Point(x: 0, y: farthest))
    }

    /// The user tapped the item of `identity`.
    func tapped(_ identity: String) {
        guard !released else { return }
        holders.userTapped(identity, count: 1)
    }

    /// How far the recycler moves an item from `start` to `end`, in the room from `boxStart` to `boxEnd`, to stand
    /// where `alignment` says - in pixels, the item's way.
    func distance(alignment: Int32, start: Int32, end: Int32, boxStart: Int32, boxEnd: Int32) -> Int32 {
        guard let alignment = ScrollAlignment(rawValue: alignment),
              let place = alignment.place(
                of: Double(start), length: Double(end - start), in: Double(boxEnd - boxStart), at: Double(boxStart))
        else { return 0 }
        return AndroidPixels.distance(Double(boxStart) - place)
    }

    // MARK: - Acts

    /// Scrolls until the item of `identity` stands where `alignment` says, answering `call` once it does.
    /// Design: docs/design/platforms/android/items.md#scrolling-to-an-item
    func scroll(to identity: String, alignment: ScrollAlignment, answering call: HostActCall?) {
        holders.scroll(to: identity, alignment: alignment, answering: call)
        guard holders.scrollTarget != nil else { return }
        Java.frame {
            Java.call(
                reference, JavaAPI.scrollToItem, .object(Java.string(identity)), .int(alignment.rawValue),
                .bool(ItemsScrollTarget.glides(reducingMotion: reducesMotion())))
        }
    }

    /// The list rests laid out after the program's scroll: its item stands again from the cells measured, let go as
    /// the host layer says (`ItemHolders.laidOut`); whether one is held still.
    func rested() -> Bool {
        guard let target = holders.laidOut() else { return false }
        stand(target)
        return holders.scrollTarget != nil
    }

    /// Stands the item `target` names where its alignment says, at once.
    private func stand(_ target: ItemsScrollTarget, by way: jmethodID = JavaAPI.standItem) {
        Java.frame {
            Java.call(reference, way, .object(Java.string(target.identity)), .int(target.alignment.rawValue))
        }
    }

    /// The list left the tree, drawn on or not: nothing it says is heard, and it stands still where it is.
    /// Design: docs/design/host/tree.md#a-view-kept-as-it-leaves
    override func detach() {
        super.detach()
        released = true
        Java.call(reference, JavaAPI.standItemsStill)
    }

    /// The list is drawn no more: the recycler lets its cells go, and they leave with it.
    func releaseRows() {
        Java.call(reference, JavaAPI.releaseItems)
        made.removeAll()
    }

    // MARK: - For the tests

    /// The items the cells show selected, in the order they show.
    var selectedForTesting: [String] {
        Java.frame { Java.texts(Java.callObject(reference, JavaAPI.itemsSelected)) }
    }

    /// How many items the cells let the user select.
    var modeForTesting: SelectionMode {
        SelectionMode(rawValue: Java.callInt(reference, JavaAPI.itemsMode)) ?? .none
    }

    /// The cell showing the entry of `identity`, where one does.
    func cellForTesting(_ identity: String) -> AndroidItemCell? {
        guard let cell = holders.holder(of: identity) as? AndroidItemCell, cell.identity == identity else { return nil }
        return cell
    }

    /// Scrolls to `target` along the list, as far as it goes.
    func scrollForTesting(to target: Point) {
        let along = layout.isAcross ? target.x : target.y
        let now = Java.callInt(reference, JavaAPI.itemsScrolled)
        Java.call(reference, JavaAPI.scrollItemsAlong, .int(pixels(along) - now))
    }
}
