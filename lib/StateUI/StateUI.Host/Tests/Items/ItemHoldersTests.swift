// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What the page's list heard, in order.
private enum Heard {
    nonisolated(unsafe) static var selected: [Int?] = []
    nonisolated(unsafe) static var ends = 0
    nonisolated(unsafe) static var opened: [Int] = []
    nonisolated(unsafe) static var selectedAsOpened: [Int?] = []
}

private struct ListApplication: Application {
    var body: some Scene { WindowGroup { ListPage() } }
}

/// A hundred numbered items, one selected at a time, more asked for near the end.
private struct ListPage: View {
    @State private var selected: Int?

    var body: some View {
        ItemsView(0..<100) { Text("\($0)") }
            .selection($selected)
            .onItemActivated {
                Heard.opened.append($0)
                Heard.selectedAsOpened.append(selected)
            }
            .onEndReached(within: 5) { Heard.ends += 1 }
            .onChanged(selected) { Heard.selected.append(selected) }
    }
}

/// How many items the shrinking list shows, which a test lowers.
private enum Shrinking {
    nonisolated(unsafe) static var count = 10
}

private struct ShrinkingApplication: Application {
    var body: some Scene { WindowGroup { ShrinkingPage() } }
}

private struct ShrinkingPage: View {
    var body: some View { ItemsView(0..<Shrinking.count) { Text("\($0)") } }
}

/// The items a changing list shows and the header it has, which a test replaces, and how often its end was told.
private enum Changing {
    nonisolated(unsafe) static var items = Array(0..<10)
    nonisolated(unsafe) static var header: String?
    nonisolated(unsafe) static var ends = 0
}

private struct ChangingApplication: Application {
    var body: some Scene { WindowGroup { ChangingPage() } }
}

private struct ChangingPage: View {
    var body: some View {
        var list = ItemsView(Changing.items) { Text("\($0)") }
        if let header = Changing.header { list = list.header { Text(header) } }
        return list.onEndReached(within: 0) { Changing.ends += 1 }
    }
}

/// How tall each row of a list says it is, which a test turns.
private enum Taller {
    nonisolated(unsafe) static var height = 20.0
}

private struct TallerApplication: Application {
    var body: some Scene { WindowGroup { TallerPage() } }
}

private struct TallerPage: View {
    var body: some View { ItemsView(0..<3) { Text("\($0)").height(Taller.height) } }
}

/// A native cell as the host layer holds it.
@MainActor
private final class Cell: ItemHolder {
    var identity: String?
    var shown: MountedElement?
    var needsItemLayout = false
    var standsInItsList = true

    /// What the cell placed its entry by, as a host's cell keeps it with the entry's view.
    var taken: LayoutValues?

    @discardableResult
    func hold(_ identity: String, _ item: MountedElement?) -> Bool {
        let another = shown !== item || taken != item?.layoutValues
        self.identity = identity
        (shown, taken) = (item, item?.layoutValues)
        return another
    }

    func letGo() {
        identity = nil
        shown = nil
    }
}

/// A list whose mail item offers its actions in a context menu, and whose other item offers none.
private struct ActionsApplication: Application {
    var body: some Scene { WindowGroup { ActionsPage() } }
}

private struct ActionsPage: View {
    var body: some View {
        ItemsView(["mail", "plain", "pinned"]) { item in
            if item == "pinned" {
                Flipping(word: item).onChanged(item) {}.contextMenu { Button("Unpin") {} }
            } else if item == "mail" {
                Text(item).contextMenu {
                    Button("Archive") {}
                    Separator()
                    Menu("Move") { Button("Inbox") {} }
                    Button("Flag") {}.isEnabled(false)
                    Button("Delete") {}.role(.destructive)
                }
            } else {
                Text(item)
            }
        }
    }
}

/// A view building one root or another, which a watch written on it anchors.
private struct Flipping: View {
    let word: String

    var body: some View {
        if word.isEmpty { Text("-") } else { Text(word) }
    }
}

/// A platform's collection over the real core: what it holds is built at once, what it lets go leaves, and what the
/// user does reaches the page in the list's order.
@MainActor
final class ItemHoldersTests: XCTestCase {
    private var runtime: HostRuntime!
    private var holders: ItemHolders!

    override func setUp() async throws {
        Heard.selected = []
        Heard.ends = 0
        Heard.opened = []
        Heard.selectedAsOpened = []
        ListApplication.register()
        runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        holders = ItemHolders(list, in: runtime)
        holders.takeEntries()
    }

    private func token(_ position: Int, in holders: ItemHolders, file: StaticString = #filePath,
        line: UInt = #line) -> String {
        let items = holders.entries.sections.flatMap(\.items)
        guard items.indices.contains(position) else {
            XCTFail("no emitted item token at position \(position)", file: file, line: line)
            return "<missing item \(position)>"
        }
        return items[position]
    }

    /// A cell keeps, before its entry is measured, the room of a row down a list and of an item across a row - one
    /// estimate for every host, wide enough across that a row asks for about as many entries as it shows.
    func testACellKeepsOneEstimateBeforeItsEntryIsMeasured() {
        XCTAssertEqual(ItemHolders.estimatedExtent(across: false), 44)
        XCTAssertEqual(ItemHolders.estimatedExtent(across: true), 100)
    }

    /// A cell before its entry keeps the room the list's items last took along it - the estimate before any - so a
    /// cell given another entry answers as the one before it did; a header's room is not an item's, nor one axis's
    /// the other's.
    func testACellBeforeItsEntryKeepsTheRoomTheItemsTook() throws {
        Changing.items = Array(0..<10)
        Changing.header = "Header"
        ChangingApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        let (cell, heading) = (Cell(), Cell())
        let header = try XCTUnwrap(holders.identities.first { !holders.isItem($0) })
        func waiting(across: Bool = false) -> Size {
            holders.contentSize(of: Cell(), across: across, width: 300, showing: false) { Size(width: 1,
                height: 1) }
        }
        func shows(_ holder: Cell, _ identity: String, _ size: Size) {
            holder.hold(identity, nil)
            XCTAssertEqual(holders.contentSize(of: holder, across: false, width: 300, showing: true) { size }, size)
        }

        XCTAssertEqual(waiting(), Size(width: 300, height: 44), "the estimate before any item")
        shows(cell, token(3, in: holders), Size(width: 300, height: 43.2))
        XCTAssertEqual(waiting(), Size(width: 300, height: 43.2), "the room the items last took")
        shows(heading, header, Size(width: 300, height: 120))
        XCTAssertEqual(waiting(), Size(width: 300, height: 43.2), "a header's room is not an item's")
        XCTAssertEqual(waiting(across: true), Size(width: 100, height: 0), "across, its own estimate")
    }

    /// A size changing inside an entry is measured again from there up to the entry, whose cell measures it - the
    /// list's own size never follows its items; outside a list every layout up to the root measures again.
    func testMeasuringAgainStopsAtTheEntryACellMeasures() throws {
        let cell = Cell()
        holders.hold(token(42, in: holders), in: cell)
        let entry = try XCTUnwrap(cell.shown)

        let inside = entry.measuredUpward()
        XCTAssertTrue(inside.layouts.isEmpty, "the entry is its cell's to measure")
        XCTAssertTrue(inside.entry === entry)

        let list = try XCTUnwrap(holders.element)
        let outside = list.measuredUpward()
        XCTAssertNil(outside.entry)
        XCTAssertTrue(outside.layouts.first === list)
        XCTAssertTrue(outside.layouts.last === runtime.tree.root, "up to the root")
    }

    /// A scroll to an item glides there, unless the user asked for less motion.
    func testAScrollToAnItemGlidesUnlessTheUserAsksForLessMotion() {
        XCTAssertTrue(ItemsScrollTarget.glides(reducingMotion: false))
        XCTAssertFalse(ItemsScrollTarget.glides(reducingMotion: true))
    }

    /// Every identity is taken in order, and nothing is built before a cell holds it.
    func testTheEntriesAreTakenAndNothingIsBuiltUnasked() {
        XCTAssertEqual(holders.identities.count, 100)
        XCTAssertEqual(Set(holders.identities).count, 100)
        XCTAssertEqual(holders.identities, holders.entries.identities, "in the described order")
        XCTAssertEqual(holders.element?.children.count, 0)
        XCTAssertNil(holders.takeEntries(), "the same entries change nothing")
    }

    /// A cell asked for an entry shows its subtree at once, and the tree builds the entries within reach of the
    /// cells with it - eight before and after a single cell - and nothing further.
    func testAnEntryHeldIsBuiltAtOnceWithThoseWithinReach() throws {
        let cell = Cell()
        holders.hold(token(42, in: holders), in: cell)
        let item = try XCTUnwrap(cell.shown, "built while the cell waits")
        XCTAssertEqual(item.type, .text)
        XCTAssertEqual(item.value(.text), .string("42"))
        XCTAssertNotNil(holders.item(token(34, in: holders)))
        XCTAssertNotNil(holders.item(token(50, in: holders)))
        XCTAssertNil(holders.item(token(33, in: holders)), "nothing beyond reach")
        XCTAssertNil(holders.item(token(51, in: holders)))
    }

    /// A cell asked for an entry already built, half a reach from the built end, takes it without a render: a scroll
    /// costs a render a half reach, not one a cell.
    func testAnEntryWithinReachIsHeldWithoutARender() {
        holders.hold(token(0, in: holders), in: Cell())
        let renders = runtime.core.tally.renders
        for identity in 1...4 { holders.hold(token(identity, in: holders), in: Cell()) }
        XCTAssertEqual(runtime.core.tally.renders, renders)
    }

    /// A cell coming within half a reach of the entries built asks for the next ones before it finds one unbuilt:
    /// each render builds half a reach, twice as often, rather than a whole reach at once.
    func testACellHalfAReachFromTheBuiltEndBuildsTheNext() {
        holders.hold(token(0, in: holders), in: Cell())
        for identity in 1...4 { holders.hold(token(identity, in: holders), in: Cell()) }
        XCTAssertNil(holders.item(token(9, in: holders)), "a reach of eight around the first cell")
        let renders = runtime.core.tally.renders

        holders.hold(token(5, in: holders), in: Cell())

        XCTAssertEqual(runtime.core.tally.renders, renders + 1, "built already, and half a reach from the end")
        XCTAssertNotNil(holders.item(token(13, in: holders)), "a reach around every cell held")
    }

    /// Cells coming near and going away in one batch - a fast scroll seen in one frame - are told together: the ones
    /// gone let their entries go first, the tree is told once, and builds around the cells near now alone.
    func testCellsComingAndGoingTogetherTellTheTreeOnce() {
        let gone = (60..<70).map { _ in Cell() }
        for (offset, cell) in gone.enumerated() { holders.hold(token(60 + offset, in: holders), in: cell) }
        let coming = (0..<10).map { (identity: token($0, in: holders), value: $0, holder: Cell()) }
        let renders = runtime.core.tally.renders

        holders.hold(coming.map { ($0.identity, $0.holder as any ItemHolder) }, endingShowing: gone)

        XCTAssertEqual(runtime.core.tally.renders, renders + 1, "one render for the batch")
        XCTAssertNotNil(holders.item(token(19, in: holders)), "a reach of ten after the last cell near")
        XCTAssertNil(holders.item(token(20, in: holders)))
        XCTAssertNil(holders.item(token(65, in: holders)), "nothing kept around the holders gone")
        for item in coming { XCTAssertEqual(item.holder.shown?.value(.text), .string(String(item.value))) }
        XCTAssertTrue(gone.allSatisfy { $0.identity == nil })
    }

    /// A cell that ended showing its entry tells the tree nothing at once; the entry leaves once the cells moved out
    /// of its reach.
    func testAnEntryLetGoLeavesOnceTheCellsMoveAway() {
        let cell = Cell()
        holders.hold(token(0, in: holders), in: cell)
        let renders = runtime.core.tally.renders
        holders.endShowing(in: cell)
        XCTAssertEqual(runtime.core.tally.renders, renders, "a cell leaving costs no render")
        XCTAssertNil(cell.identity)
        XCTAssertNotNil(holders.item(token(0, in: holders)), "within reach still")

        holders.hold(token(60, in: holders), in: Cell())
        XCTAssertNil(holders.item(token(0, in: holders)), "gone once the holders moved away")
        XCTAssertNotNil(holders.item(token(60, in: holders)))
    }

    /// The item the program scrolled to is stood again after every pass while a cell waits for its entry - one
    /// measured as it comes moves the items after it - once more as the last entry comes, and then let go.
    func testAnItemScrolledToStandsAgainWhileACellWaitsForItsEntry() {
        let waiting = Cell()
        holders.hold(token(79, in: holders), in: waiting)
        holders.hold(token(80, in: holders), in: Cell())
        waiting.shown = nil
        holders.scroll(to: token(80, in: holders), alignment: .start, answering: nil)

        XCTAssertEqual(holders.laidOut(), ItemsScrollTarget(identity: token(80, in: holders), alignment: .start),
            "a cell waits")
        XCTAssertEqual(holders.laidOut(), ItemsScrollTarget(identity: token(80, in: holders), alignment: .start),
            "and waits still")
        holders.childrenChanged()
        XCTAssertEqual(holders.laidOut(), ItemsScrollTarget(identity: token(80, in: holders), alignment: .start),
            "its entry came")
        XCTAssertNil(holders.laidOut(), "none waits any more")
    }

    /// The item scrolled to is held until a cell shows its own entry, though no cell waits for one: the cells near
    /// the place it was scrolled to may come after the pass.
    func testAnItemScrolledToIsHeldUntilItsOwnCellShowsIt() {
        holders.hold(token(0, in: holders), in: Cell())
        holders.scroll(to: token(90, in: holders), alignment: .start, answering: nil)
        XCTAssertEqual(holders.laidOut(), ItemsScrollTarget(identity: token(90, in: holders), alignment: .start),
            "no cell holds it yet")

        holders.hold(token(90, in: holders), in: Cell())
        XCTAssertEqual(holders.laidOut(), ItemsScrollTarget(identity: token(90, in: holders), alignment: .start),
            "its cell shows it")
        XCTAssertNil(holders.laidOut())
    }

    /// The user moving the list lets the item the program scrolled to go, and so does the next scroll: the last
    /// word on where the list stands is theirs.
    func testTheUsersMoveAndTheNextScrollLetTheItemScrolledToGo() {
        let waiting = Cell()
        holders.hold(token(10, in: holders), in: waiting)
        waiting.shown = nil
        holders.scroll(to: token(10, in: holders), alignment: .center, answering: nil)
        holders.userScrolled()
        XCTAssertNil(holders.laidOut(), "the user moved the list")

        holders.scroll(to: token(10, in: holders), alignment: .center, answering: nil)
        holders.scroll(to: token(20, in: holders), alignment: .end, answering: nil)
        XCTAssertEqual(holders.laidOut(), ItemsScrollTarget(identity: token(20, in: holders), alignment: .end),
            "the next scroll's")
    }

    /// The item the program scrolled to stands again as its list's room changes - a sheet laid out at the screen's
    /// size first, then at its own - stood or held, until anything else moves the list: the user, the next scroll.
    func testAnItemScrolledToStandsAgainAsItsListsRoomChanges() {
        let end = ItemsScrollTarget(identity: token(19, in: holders), alignment: .end)
        holders.hold(token(19, in: holders), in: Cell())
        holders.scroll(to: token(19, in: holders), alignment: .end, answering: nil)
        XCTAssertEqual(holders.roomChanged(), end, "held")
        XCTAssertEqual(holders.laidOut(), end)
        XCTAssertNil(holders.laidOut(), "let go of as its cell shows it")
        XCTAssertEqual(holders.roomChanged(), end, "stood: its room changed")
        XCTAssertEqual(holders.roomChanged(), end, "and changed again")

        holders.userScrolled()
        XCTAssertNil(holders.roomChanged(), "the user moved the list")

        holders.scroll(to: token(19, in: holders), alignment: .end, answering: nil)
        _ = holders.laidOut()
        holders.scroll(to: token(5, in: holders), alignment: .start, answering: nil)
        XCTAssertEqual(holders.roomChanged(), ItemsScrollTarget(identity: token(5, in: holders), alignment: .start),
            "the next scroll's")
    }

    /// The item stood is let go of as the list's entries change: an item come or gone moves what stands where.
    func testAnItemStoodIsLetGoAsTheEntriesChange() throws {
        Shrinking.count = 10
        ShrinkingApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        holders.hold(token(2, in: holders), in: Cell())
        holders.scroll(to: token(2, in: holders), alignment: .end, answering: nil)
        _ = holders.laidOut()
        XCTAssertNotNil(holders.roomChanged())

        Shrinking.count = 5
        Renderer.shared.setNeedsRender()
        runtime.pump.turn()
        holders.takeEntries()
        XCTAssertNil(holders.roomChanged())
    }

    /// Cells far apart - a jump to another place in the list - build what is within reach of each, nothing between.
    func testCellsFarApartBuildOnlyAroundThemselves() {
        holders.hold(token(0, in: holders), in: Cell())
        holders.hold(token(90, in: holders), in: Cell())
        XCTAssertNotNil(holders.item(token(8, in: holders)))
        XCTAssertNotNil(holders.item(token(82, in: holders)))
        XCTAssertNotNil(holders.item(token(98, in: holders)))
        XCTAssertNil(holders.item(token(45, in: holders)))
    }

    /// A second cell asked for an entry takes it from the first, which shows nothing; the first ending showing lets
    /// nothing go - only the cell holding the entry does.
    /// An entry the list no longer has is let go of by the cell holding it: the cells keep nothing of what went.
    func testACellOfAnEntryThatWentLetsItGo() throws {
        Shrinking.count = 10
        ShrinkingApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        let cell = Cell()
        let removed = token(7, in: holders)
        holders.hold(removed, in: cell)

        Shrinking.count = 5
        Renderer.shared.setNeedsRender()
        runtime.pump.turn()
        holders.takeEntries()

        XCTAssertNil(holders.holder(of: removed))
        XCTAssertNil(cell.identity, "the cell let the entry go")
    }

    /// An item's actions as a swipe shows them are its context menu's items the user can choose, in order - a line,
    /// a submenu and an item turned off left out, a destructive one marked; an item with no menu offers none.
    func testAnItemsActionsAreTheItemsOfItsContextMenuASwipeShows() throws {
        ActionsApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        holders.hold("mail", in: Cell())
        holders.hold("plain", in: Cell())

        let actions = holders.actions(of: "mail")
        XCTAssertEqual(actions.map(\.title), ["Archive", "Delete"])
        XCTAssertEqual(actions.map(\.isDestructive), [false, true])
        XCTAssertEqual(holders.actions(of: "plain").count, 0)
    }

    /// An item whose view stands in an anchor offers the actions of that view's context menu.
    func testAnAnchoredItemOffersItsViewsActions() throws {
        ActionsApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        holders.hold("pinned", in: Cell())

        XCTAssertEqual(holders.item("pinned")?.type, .anchor, "the item's view stands in an anchor")
        XCTAssertEqual(holders.actions(of: "pinned").map(\.title), ["Unpin"])
    }

    func testOnlyTheCellHoldingAnEntryLetsItGo() {
        let (first, second) = (Cell(), Cell())
        holders.hold(token(5, in: holders), in: first)
        holders.hold(token(5, in: holders), in: second)
        XCTAssertNil(first.identity, "the first cell shows nothing")
        XCTAssertTrue(second.shown === holders.item(token(5, in: holders)))

        holders.endShowing(in: first)
        XCTAssertTrue(holders.holder(of: token(5, in: holders)) === second, "the second cell still holds it")
        holders.endShowing(in: second)
        XCTAssertNil(holders.holder(of: token(5, in: holders)))
    }

    /// A cell shown again after it ended showing its entry - a collection keeps recent cells aside and shows them
    /// without asking - takes its entry back.
    func testACellShownAgainTakesItsEntryBack() {
        let cell = Cell()
        holders.hold(token(7, in: holders), in: cell)
        holders.endShowing(in: cell)
        XCTAssertNil(cell.identity)

        holders.show(token(7, in: holders), in: cell)
        XCTAssertEqual(cell.identity, token(7, in: holders))
        XCTAssertNotNil(cell.shown)
        XCTAssertTrue(cell.shown === holders.item(token(7, in: holders)))
    }

    /// After the tree's entries change, every cell shows the subtree its entry has now.
    func testEveryCellShowsItsEntrysSubtreeAfterAChange() {
        let cell = Cell()
        holders.hold(token(3, in: holders), in: cell)
        cell.shown = nil

        let changed = holders.childrenChanged()
        XCTAssertTrue(cell.shown === holders.item(token(3, in: holders)))
        XCTAssertEqual(changed.count, 1)
        XCTAssertTrue(holders.childrenChanged().isEmpty, "nothing more to change")
    }

    /// An entry whose own size turned in its cell is the same entry, and its cell takes it again: what places it is
    /// another. Design: docs/design/host/items.md#an-entry-turning-in-its-cell
    func testACellTakesItsEntryAgainAsItSaysAnotherSize() throws {
        Taller.height = 20
        TallerApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        let cell = Cell()
        holders.hold(token(1, in: holders), in: cell)
        XCTAssertEqual(cell.taken?.height, 20)
        XCTAssertTrue(holders.childrenChanged().isEmpty, "as it was taken")

        Taller.height = 60
        Renderer.shared.setNeedsRender()
        runtime.pump.turn()
        XCTAssertEqual(holders.childrenChanged().count, 1)
        XCTAssertEqual(cell.taken?.height, 60)
    }

    /// The user's selection reaches the page as the item's id; what the program selects is not told.
    func testTheUsersSelectionReachesThePage() {
        holders.userSelected([token(7, in: holders)])
        XCTAssertEqual(Heard.selected, [7])

        ProgramWrite.perform { holders.userSelected([token(8, in: holders)]) }
        XCTAssertEqual(Heard.selected, [7], "what the program selects is not the user's")
    }

    /// An item opened is handed over as its id; a header or none is not.
    func testAnItemOpenedIsHandedOver() {
        holders.userActivated(token(12, in: holders))
        holders.userActivated("no such item")
        XCTAssertEqual(Heard.opened, [12])
    }

    /// A tap on an item of a list selecting one selects it and opens it; a tap on a header or on nothing does nothing.
    func testATapSelectsTheItemAndOpensIt() {
        holders.userTapped(token(4, in: holders), count: 1)
        holders.userTapped("no such item", count: 1)
        XCTAssertEqual(Heard.selected, [4])
        XCTAssertEqual(Heard.opened, [4])
        XCTAssertEqual(Heard.selectedAsOpened, [4], "the item stands selected as its opening is heard")
    }

    /// The second click of a double-click neither selects nor opens again.
    func testTheSecondClickOfADoubleClickDoesNothing() {
        holders.userTapped(token(4, in: holders), count: 1)
        holders.userTapped(token(4, in: holders), count: 2)
        holders.userTapped(token(5, in: holders), count: 2)
        XCTAssertEqual(Heard.selected, [4])
        XCTAssertEqual(Heard.opened, [4])
    }

    /// Return opens the selected item, which stands selected as its opening is heard; with none selected it opens
    /// nothing, and the list takes it all the same.
    func testReturnOpensTheSelectedItem() {
        let none = holders.userPressed(.return)
        XCTAssertNil(none.opens, "none selected")
        XCTAssertTrue(none.isTaken)
        holders.userSelected([token(3, in: holders)])
        XCTAssertTrue(holders.userPressed(.return).isTaken)
        XCTAssertEqual(Heard.opened, [3])
        XCTAssertEqual(Heard.selectedAsOpened, [3])
    }

    /// Down moves the selection to the next item, which the press names for the host to bring into view; up at the
    /// first item is not taken, and no arrow opens anything.
    func testTheArrowsMoveTheSelection() {
        holders.userSelected([token(3, in: holders)])
        XCTAssertEqual(holders.userPressed(.downArrow).selected, [token(4, in: holders)])
        XCTAssertEqual(Heard.selected, [3, 4])
        holders.userSelected([token(0, in: holders)])
        XCTAssertFalse(holders.userPressed(.upArrow).isTaken)
        XCTAssertEqual(Heard.opened, [], "an arrow opens nothing")
    }

    /// The end is told as the last item in view comes within five of the last, once.
    func testTheEndIsToldOnce() {
        holders.showing([token(90, in: holders), token(93, in: holders)])
        XCTAssertEqual(Heard.ends, 0)
        holders.showing([token(94, in: holders), token(95, in: holders)])
        holders.showing([token(96, in: holders), token(99, in: holders)])
        XCTAssertEqual(Heard.ends, 1)
    }

    /// The end is told again once items came or went - the items replaced by as many others, one more added - and
    /// not as the same items stand in another order or a header comes, the view staying at the end throughout.
    func testTheEndIsToldAgainOnceItemsCameOrWent() throws {
        Changing.items = Array(0..<10)
        Changing.header = nil
        Changing.ends = 0
        ChangingApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        func replace(_ items: [Int], header: String? = nil) {
            Changing.items = items
            Changing.header = header
            Renderer.shared.setNeedsRender()
            runtime.pump.turn()
            holders.takeEntries()
        }

        holders.showing([token(9, in: holders)])
        XCTAssertEqual(Changing.ends, 1)
        replace(Array((0..<10).reversed()))
        holders.showing([token(9, in: holders)])
        XCTAssertEqual(Changing.ends, 1, "the same items in another order")
        replace(Array(0..<10), header: "Header")
        holders.showing([token(9, in: holders)])
        XCTAssertEqual(Changing.ends, 1, "a header is no item")
        replace(Array(10..<20), header: "Header")
        holders.showing([token(9, in: holders)])
        XCTAssertEqual(Changing.ends, 2, "others came, as many as went")
        replace(Array(10..<21), header: "Header")
        holders.showing([token(10, in: holders)])
        XCTAssertEqual(Changing.ends, 3, "one more came")
    }

    /// A list's view moving moves its items in the window though nothing is laid out: whoever reads a frame says it
    /// on the display's next frame, whatever the list hears.
    func testAListsViewMovingSaysWhereItsItemsStand() throws {
        PlainListApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        let reader = Reader()
        runtime.frames.follow(reader, of: try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), reads: true)
        runtime.frames.commit(now: 16)
        reader.said = 0

        holders.showing([token(3, in: holders), token(4, in: holders), token(5, in: holders)])
        runtime.frames.commit(now: 32)

        XCTAssertEqual(reader.said, 1)
    }

    /// A click opens the item its press began on, by identity: let go on another - or where the record under the press
    /// changed - it opens nothing; a press begun on no item opens none.
    func testAClickIsTheItemItsPressBeganOn() throws {
        PlainListApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        let (one, four) = (try XCTUnwrap(holders.identities.dropFirst().first), try XCTUnwrap(holders.identities.dropFirst(4).first))

        holders.pressBegan(on: one)
        XCTAssertEqual(holders.pressEnded(on: one), one, "let go where it began")
        holders.pressBegan(on: one)
        XCTAssertNil(holders.pressEnded(on: four), "the record under the press changed")
        XCTAssertNil(holders.pressEnded(on: one), "the press ended once")
        holders.pressBegan(on: nil)
        XCTAssertNil(holders.pressEnded(on: one), "begun on no item")
    }

    /// A prepend keeps the measured inset even if the anchor looks right before another cell gets its entry.
    func testAPrependedListKeepsItsOffsetThroughALateCellMeasurement() throws {
        let data = State(wrappedValue: [7, 8])
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView(data.wrappedValue) { Text("\($0)") }.preservesScrollPosition(true)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let anchor = try XCTUnwrap(items.identities.first)
        let cell = Cell()
        items.hold(anchor, in: cell)
        try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 120, 0, 0, 0, 0]
        let row = try XCTUnwrap(cell.shown?.placed?.native as? NoView)
        row.frame = [0, 0, 100, 52, 0, -17, 0, 0]
        var shifts: [Double] = []
        items.bringItem = { _ in XCTFail("the anchor is already visible") }
        items.shiftContent = { shifts.append($0) }
        var stands: [String] = []
        items.keptEntryStands = { stands += [$0].compactMap { $0 } }
        items.reportVisible()

        data.wrappedValue = [6, 7, 8]
        runtime.pump.turn()
        XCTAssertNotNil(items.takeEntries())
        XCTAssertEqual(items.identities.dropFirst().first, anchor)
        let preceding = Cell()
        let added = try XCTUnwrap(items.identities.first)
        items.hold(added, in: preceding)
        let entry = try XCTUnwrap(preceding.shown)
        preceding.hold(added, nil)
        items.reportVisible()
        XCTAssertTrue(shifts.isEmpty)
        preceding.hold(added, entry)
        preceding.needsItemLayout = true
        row.frame = [0, 0, 100, 52, 0, -28, 0, 0]
        items.reportVisible()
        XCTAssertTrue(shifts.isEmpty, "the cell has its entry but still shows its estimate")
        preceding.needsItemLayout = false
        row.frame = [0, 0, 100, 52, 0, -36, 0, 0]
        items.reportVisible()
        XCTAssertEqual(shifts, [-19])
        XCTAssertEqual(stands, [anchor], "the list moved to it")
        row.frame = [0, 0, 100, 52, 0, -17, 0, 0]
        items.reportVisible()
        XCTAssertEqual(stands, [anchor, anchor], "it stands where it stood")
        row.frame = [0, 0, 100, 52, 0, -22, 0, 0]
        items.reportVisible()
        XCTAssertEqual(shifts, [-19], "once measured, the list is free to move")
        XCTAssertEqual(stands, [anchor, anchor], "told no more")
    }

    /// WHAT IS HELD ONCE THE KEPT ITEM STANDS IS THE FIRST ENTRY IN SIGHT: a header over it, which pushes the item down as it
    /// grows, and the item where the header is out of sight.
    func testAHeaderInSightIsHeldBeforeTheKeptItem() throws {
        for headerShows in [true, false] {
            let data = State(wrappedValue: [7, 8])
            Renderer.shared.setApplication(OneWindowApplication {
                ItemsView(data.wrappedValue) { Text("\($0)") }.header { Text("Header") }.preservesScrollPosition(true)
            })
            let runtime = HostRuntime.still()
            runtime.connectWindow()
            runtime.pump.turn()
            let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
            let items = ItemHolders(list, in: runtime)
            items.takeEntries()
            let (header, anchor) = (try XCTUnwrap(items.identities.first), try XCTUnwrap(items.identities.dropFirst().first))
            let (over, cell) = (Cell(), Cell())
            items.hold(header, in: over)
            items.hold(anchor, in: cell)
            try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 120, 0, 0, 0, 0]
            try XCTUnwrap(over.shown?.placed?.native as? NoView).frame = [0, 0, 100, 30, 0, headerShows ? 0 : -30, 0, 0]
            try XCTUnwrap(cell.shown?.placed?.native as? NoView).frame = [0, 0, 100, 52, 0, headerShows ? 30 : 0, 0, 0]
            var stands: [String] = []
            items.bringItem = { _ in XCTFail("the item is in sight") }
            items.shiftContent = { XCTFail("the item stands: \($0)") }
            items.keptEntryStands = { stands += [$0].compactMap { $0 } }
            items.reportVisible()

            data.wrappedValue = [6, 7, 8]
            runtime.pump.turn()
            XCTAssertNotNil(items.takeEntries())
            items.reportVisible()
            XCTAssertEqual(stands, [headerShows ? header : anchor], "the header in sight: \(headerShows)")
        }
    }

    /// A kept item waits for no cell made ahead of the list's sight, which may be measured only once it shows.
    func testAKeptItemWaitsForNoCellMadeAhead() throws {
        let data = State(wrappedValue: [7, 8, 9])
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView(data.wrappedValue) { Text("\($0)") }.preservesScrollPosition(true)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cell = Cell()
        items.hold(try XCTUnwrap(items.identities.first), in: cell)
        try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 120, 0, 0, 0, 0]
        let row = try XCTUnwrap(cell.shown?.placed?.native as? NoView)
        row.frame = [0, 0, 100, 52, 0, -17, 0, 0]
        var shifts: [Double] = []
        items.bringItem = { _ in XCTFail("the anchor is already visible") }
        items.shiftContent = { shifts.append($0) }
        items.reportVisible()

        data.wrappedValue = [6, 7, 8, 9]
        runtime.pump.turn()
        XCTAssertNotNil(items.takeEntries())
        let ahead = Cell()
        items.hold(try XCTUnwrap(items.identities.last), in: ahead)
        (ahead.needsItemLayout, ahead.standsInItsList) = (true, false)
        row.frame = [0, 0, 100, 52, 0, -36, 0, 0]
        items.reportVisible()
        XCTAssertEqual(shifts, [-19], "a hidden cell held the kept item up")
    }

    /// A list its bars cover whole - meeting across its height, or across its width - shows no item: a row standing
    /// under them is not reported visible, and it is again once they part.
    func testAListItsBarsCoverWholeShowsNoItem() throws {
        var reports: [[Int]] = []
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView([7]) { _ in Text("Seven") }.onVisibleItemsChanged { reports.append($0) }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cell = Cell()
        items.hold(try XCTUnwrap(items.identities.first), in: cell)
        let frame: [Double] = [0, 0, 100, 100, 0, 0, 0, 0]
        try XCTUnwrap(list.native as? NoView).frame = frame
        try XCTUnwrap(cell.shown?.placed?.native as? NoView).frame = frame
        items.reportVisible()
        XCTAssertEqual(reports.last, [7], "uncovered, the row shows")

        items.viewportInsets = Clearance(top: 50, left: 0, bottom: 50, right: 0)
        items.reportVisible()
        XCTAssertEqual(reports.last, [], "the bars meet across its height")
        items.viewportInsets = Clearance(top: 0, left: 60, bottom: 0, right: 60)
        items.reportVisible()
        XCTAssertEqual(reports.last, [], "they cross across its width")
        items.viewportInsets = .none
        items.reportVisible()
        XCTAssertEqual(reports, [[7], [], [7]])
    }

    /// THE END IS THE USER'S TO SEE, NEVER A TOOLKIT'S TO GUESS: a toolkit takes an item not measured yet for a lower one, so it
    /// holds the last in view as a list of tall items is made. The end is asked for on the next frame, and stands asked until the
    /// last item stands in view with its cell laid out; it is told once then, whether the toolkit lays out in the frame or after.
    func testTheEndIsToldOnceTheUserSeesIt() throws {
        for after in [false, true] {
            var ends = 0
            Renderer.shared.setApplication(OneWindowApplication {
                ItemsView([7, 8]) { Text("\($0)") }.onEndReached { ends += 1 }
            })
            let runtime = HostRuntime.still(), toolkit = QuietToolkit()
            toolkit.laysOutAfterFrame = after
            runtime.toolkit = toolkit
            runtime.connectWindow()
            runtime.pump.turn()
            let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
            let items = ItemHolders(list, in: runtime)
            items.takeEntries()
            let last = try XCTUnwrap(items.identities.last), cell = Cell()
            items.hold(last, in: cell)
            try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 100, 0, 0, 0, 0]
            let row = try XCTUnwrap(cell.shown?.placed?.native as? NoView)
            /// The toolkit laid out, the last item from `y` down.
            func layOut(_ y: Double) {
                row.frame = [0, 0, 100, 80, 0, y, 0, y]
                _ = runtime.frames.reportLaidOut()
            }

            items.showing([last])
            XCTAssertEqual(ends, 0, "guessed at")
            XCTAssertTrue(runtime.frames.wantsFrames, "asked on the next frame")
            layOut(80 + 100)
            XCTAssertEqual(ends, 0, "measured, it stands out of view")
            XCTAssertFalse(runtime.frames.wantsFrames, "no frame is spent on waiting for the user")

            items.showing([])
            items.showing([try XCTUnwrap(items.identities.first)])
            cell.needsItemLayout = true
            layOut(20)
            XCTAssertEqual(ends, 0, "in view, its cell not laid out")
            cell.needsItemLayout = false
            layOut(20)
            XCTAssertEqual(ends, 1, "seen, the toolkit laying out after its frame: \(after)")
            items.showing([last])
            layOut(20)
            XCTAssertEqual(ends, 1, "once")
        }
    }

    /// A list whose toolkit has nothing to lay out - scrolled alone - is asked for its end a frame later.
    func testAScrolledListsEndIsToldWithNoLayout() throws {
        var ends = 0
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView([7, 8]) { Text("\($0)") }.onEndReached { ends += 1 }
        })
        let runtime = HostRuntime.still(), toolkit = QuietToolkit()
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let last = try XCTUnwrap(items.identities.last), cell = Cell()
        items.hold(last, in: cell)
        try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 100, 0, 0, 0, 0]
        try XCTUnwrap(cell.shown?.placed?.native as? NoView).frame = [0, 0, 100, 80, 0, 20, 0, 20]

        items.showing([last])
        runtime.frames.commit(now: 16)
        XCTAssertEqual(ends, 0, "its layout may still come")
        runtime.frames.commit(now: 32)
        XCTAssertEqual(ends, 1)
    }

    /// An item that takes no room is never seen: the end is told as the user sees the last that takes some.
    func testTheEndIsToldThoughTheLastItemIsHidden() throws {
        var ends = 0
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView([7, 8]) { Text("\($0)").isVisible($0 != 8) }.onEndReached { ends += 1 }
        })
        let runtime = HostRuntime.still(), toolkit = QuietToolkit()
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cells = items.identities.map { identity in
            let cell = Cell()
            items.hold(identity, in: cell)
            return cell
        }
        try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 100, 0, 0, 0, 0]
        let row = try XCTUnwrap(cells[0].shown?.placed?.native as? NoView)
        row.frame = [0, 0, 100, 80, 0, 180, 0, 180]
        items.showing(items.identities)
        _ = runtime.frames.reportLaidOut()
        XCTAssertEqual(ends, 0, "the last with room out of view")
        row.frame = [0, 0, 100, 80, 0, 0, 0, 0]
        _ = runtime.frames.reportLaidOut()
        XCTAssertEqual(ends, 1, "nothing more to come to")

        // One hidden after it was shown keeps the box its view had, and is seen by none.
        try XCTUnwrap(cells[1].shown?.placed?.native as? NoView).frame = [0, 0, 100, 20, 0, 80, 0, 80]
        XCTAssertFalse(items.isVisible(try XCTUnwrap(items.identities.last)))
    }

    /// Hidden items may fill the whole view, the last that showed long out of it: the user is at the end where only hidden ones
    /// follow, whether their cells are asked for or not, and short of it where one that shows is still to come.
    func testTheEndIsToldAmongHiddenItemsAlone() throws {
        for (last, told) in [(9, 1), (8, 0)] {
            var ends = 0
            Renderer.shared.setApplication(OneWindowApplication {
                ItemsView([6, 7, 8, 9]) { Text("\($0)").isVisible($0 == 6 || $0 > last) }.onEndReached { ends += 1 }
            })
            let runtime = HostRuntime.still(), toolkit = QuietToolkit()
            runtime.toolkit = toolkit
            runtime.connectWindow()
            runtime.pump.turn()
            let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
            let items = ItemHolders(list, in: runtime)
            items.takeEntries()
            try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 100, 0, 0, 0, 0]

            // The first is scrolled away, its cell let go; the second fills the view, hidden.
            let cell = Cell()
            items.hold(items.identities[1], in: cell)
            items.showing([items.identities[1]])
            _ = runtime.frames.reportLaidOut()
            XCTAssertEqual(ends, told, "hidden up to \(last) of 9")
        }
    }

    /// A list filtered out may end in hundreds of hidden items: what each word of the toolkit's asks grows with the run, not with
    /// the run times the entries built. The bound stands between the two, 0.4 seconds and 22 in a debug build.
    func testALongRunOfHiddenItemsIsWalkedOnceAWord() throws {
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView(0..<600) { Text("\($0)").isVisible($0 == 0) }.onEndReached {}
        })
        let runtime = HostRuntime.still(), toolkit = QuietToolkit()
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cells = items.identities.map { (identity: $0, holder: Cell() as any ItemHolder) }
        items.hold(cells, endingShowing: [])
        XCTAssertTrue(cells.allSatisfy { $0.holder.shown != nil }, "every entry built")

        let started = ContinuousClock.now
        for identity in items.identities { items.showing([identity]) }
        let took = ContinuousClock.now - started
        XCTAssertLessThan(took, .seconds(8), "a word for each of six hundred")
    }

    /// A list covered whole shows the user nothing: its end waits, though hidden items stand at its tail.
    func testACoveredListTellsNoEnd() throws {
        var ends = 0
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView([7, 8]) { Text("\($0)").isVisible($0 != 8) }.onEndReached { ends += 1 }
        })
        let runtime = HostRuntime.still(), toolkit = QuietToolkit()
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cells = items.identities.map { identity in
            let cell = Cell()
            items.hold(identity, in: cell)
            return cell
        }
        try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 100, 0, 0, 0, 0]
        try XCTUnwrap(cells[0].shown?.placed?.native as? NoView).frame = [0, 0, 100, 80, 0, 0, 0, 0]
        items.viewportInsets = Clearance(top: 0, left: 0, bottom: 100, right: 0)

        items.showing(items.identities)
        _ = runtime.frames.reportLaidOut()
        XCTAssertEqual(ends, 0, "covered whole")

        items.viewportInsets = .none
        _ = runtime.frames.reportLaidOut()
        XCTAssertEqual(ends, 1, "seen once nothing covers it")
    }

    /// A toolkit laying out names fewer items for a moment: that is no scrolling away, and the end is told no second time.
    func testAGuessAwayFromTheEndTellsItNoSecondTime() throws {
        var ends = 0
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView([7, 8]) { Text("\($0)") }.onEndReached { ends += 1 }
        })
        let runtime = HostRuntime.still(), toolkit = QuietToolkit()
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let (first, last) = (try XCTUnwrap(items.identities.first), try XCTUnwrap(items.identities.last))
        let cell = Cell()
        items.hold(last, in: cell)
        try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 100, 0, 0, 0, 0]
        let row = try XCTUnwrap(cell.shown?.placed?.native as? NoView)
        func layOut(_ y: Double) {
            row.frame = [0, 0, 100, 80, 0, y, 0, y]
            _ = runtime.frames.reportLaidOut()
        }

        items.showing([last])
        layOut(20)
        XCTAssertEqual(ends, 1, "seen")

        items.showing([first])
        items.showing([last])
        layOut(20)
        XCTAssertEqual(ends, 1, "the user never left it")

        items.showing([first])
        layOut(200)
        items.showing([last])
        layOut(20)
        XCTAssertEqual(ends, 2, "gone and come back")
    }

    /// A cell its toolkit keeps aside stands nowhere, whatever place its view last had: its item is not in view.
    func testAnItemWhoseCellIsKeptAsideIsNotVisible() throws {
        var reports: [[Int]] = []
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView([7]) { _ in Text("Seven") }.onVisibleItemsChanged { reports.append($0) }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cell = Cell()
        items.hold(try XCTUnwrap(items.identities.first), in: cell)
        let frame: [Double] = [0, 0, 100, 100, 0, 0, 0, 0]
        try XCTUnwrap(list.native as? NoView).frame = frame
        try XCTUnwrap(cell.shown?.placed?.native as? NoView).frame = frame
        items.reportVisible()
        cell.standsInItsList = false
        items.reportVisible()
        XCTAssertEqual(reports, [[7], []])
    }

    /// The highlight behind a selected item is the accent's hue at a fifth of its strength, packed as a toolkit
    /// takes it.
    func testASelectedItemsHighlightIsTheAccentAtAFifth() {
        XCTAssertEqual(SelectionHighlight.opacity, 0.2)
        XCTAssertEqual(SelectionHighlight.argb(over: 0xFF0A_84FF), 0x330A_84FF)
        XCTAssertEqual(SelectionHighlight.argb(over: 0x8012_3456), 0x3312_3456, "the accent's own alpha gives way")
    }

    /// A LIST KEPT AT ITS END KEEPS THE ITEM THE PROGRAM STOOD: it stands there again as the room turns, never the last
    /// item in its place.
    func testAListKeptAtItsEndKeepsTheItemTheProgramStood() {
        let stood = ItemsScrollTarget(identity: token(97, in: holders), alignment: .start)
        holders.hold(token(97, in: holders), in: Cell())
        holders.scroll(to: token(97, in: holders), alignment: .start, answering: nil)
        XCTAssertEqual(holders.laidOut(), stood)

        XCTAssertTrue(holders.keepsItsEnd())
        XCTAssertEqual(holders.roomChanged(), stood)
    }

    /// THE END A LIST HAD STANDS WHILE NO ENTRY COMES AFTER IT: one come past it is the user's to scroll to, though the list has
    /// told nothing since; and it stands though the scroll that reached it, or anything at all, is told only later.
    func testTheEndAListHadStandsUntilAnEntryComesAfterIt() throws {
        Shrinking.count = 10
        ShrinkingApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let holders = ItemHolders(try XCTUnwrap(runtime.tree.root?.first(type: .itemsView)), in: runtime)
        holders.takeEntries()
        XCTAssertTrue(holders.endStands, "nothing told yet, the list as it began")
        holders.showing([token(0, in: holders)])
        XCTAssertTrue(holders.endStands, "scrolled there since, or not")

        Shrinking.count = 12
        Renderer.shared.setNeedsRender()
        runtime.pump.turn()
        holders.takeEntries()
        XCTAssertFalse(holders.endStands, "two come after it")
        holders.showing([token(11, in: holders)])
        XCTAssertTrue(holders.endStands, "told with them")
    }

    /// A list out of sight tells no end though its cells stand in it, and a layout that finds no item in view neither tells the
    /// end nor forgets that it was told.
    func testAnInvisibleListAndAnEmptyPassDoNotChangeItsEnd() throws {
        let toolkit = QuietToolkit()
        runtime.toolkit = toolkit
        defer { withExtendedLifetime(toolkit) {} }

        let list = try XCTUnwrap(holders.element)
        let last = token(99, in: holders)
        let cell = Cell()
        holders.hold(last, in: cell)
        let frame: [Double] = [0, 0, 100, 100, 0, 0, 0, 0]
        try XCTUnwrap(list.native as? NoView).frame = frame
        try XCTUnwrap(cell.shown?.placed?.native as? NoView).frame = frame

        holders.showing([last])
        list.measuringOnly = true
        _ = runtime.frames.reportLaidOut()
        XCTAssertFalse(holders.isVisible(last))
        XCTAssertEqual(Heard.ends, 0, "an invisible list asked for more")

        list.measuringOnly = false
        holders.showing([last])
        _ = runtime.frames.reportLaidOut()
        XCTAssertEqual(Heard.ends, 1)

        cell.standsInItsList = false
        holders.showing([last])
        _ = runtime.frames.reportLaidOut()
        cell.standsInItsList = true
        holders.showing([last])
        _ = runtime.frames.reportLaidOut()
        XCTAssertEqual(Heard.ends, 1, "an empty pass rearmed the end")
    }

    /// A SECOND CHANGE BEFORE THE KEPT ROW STANDS KEEPS THE NEXT ROW, no row that is gone.
    func testTwoRemovalsBeforeTheKeptRowStandsFollowTheNextRow() throws {
        let data = State(wrappedValue: ["A", "B", "C", "D"])
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView(data.wrappedValue) { Text($0) }
                .preservesScrollPosition(true)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cell = Cell()
        items.hold("A", in: cell)
        try XCTUnwrap(list.native as? NoView).frame =
            [0, 0, 100, 120, 0, 0, 0, 0]
        try XCTUnwrap(cell.shown?.placed?.native as? NoView).frame =
            [0, 0, 100, 40, 0, -17, 0, 0]

        var brought: [String] = []
        items.bringItem = { brought.append($0) }
        items.reportVisible()

        data.wrappedValue = ["B", "C", "D"]
        runtime.pump.turn()
        XCTAssertNotNil(items.takeEntries())

        data.wrappedValue = ["C", "D"]
        runtime.pump.turn()
        XCTAssertNotNil(items.takeEntries())
        items.reportVisible()

        XCTAssertEqual(brought, ["C"],
                       "the second removal left the list seeking a deleted row")
    }

    /// A HANDLER COME LATER HEARS WHAT SHOWS, though the list worked it out before for keeping its place.
    func testANewObserverHearsTheRowsAlreadyBeingPreserved() throws {
        let observing = State(wrappedValue: false)
        var reports: [[Int]] = []
        Renderer.shared.setApplication(OneWindowApplication {
            let rows = ItemsView([7]) { _ in Text("Seven") }
                .preservesScrollPosition(true)
            (observing.wrappedValue
                ? rows.onVisibleItemsChanged { reports.append($0) }
                : rows).id("list")
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cell = Cell()
        items.hold(try XCTUnwrap(items.identities.first), in: cell)
        let frame: [Double] = [0, 0, 100, 100, 0, 0, 0, 0]
        try XCTUnwrap(list.native as? NoView).frame = frame
        try XCTUnwrap(cell.shown?.placed?.native as? NoView).frame = frame
        items.reportVisible()
        XCTAssertTrue(reports.isEmpty)

        observing.wrappedValue = true
        runtime.pump.turn()
        items.takeEntries()
        items.childrenChanged()
        try XCTUnwrap(cell.shown?.placed?.native as? NoView).frame = frame
        items.reportVisible()
        XCTAssertEqual(reports, [[7]],
                       "the first report was suppressed before anybody heard it")
    }

    /// WHAT THE USER READS IS KEPT WHERE A KEY OR A PRESS MOVED NOTHING: a toolkit tells the user taking the list before it knows
    /// whether it scrolls; an item on its way back is given up all the same.
    func testAUsersInputThatMovesNothingKeepsWhatIsRead() throws {
        let data = State(wrappedValue: [7, 8])
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView(data.wrappedValue) { Text("\($0)") }.preservesScrollPosition(true)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cell = Cell()
        let read = try XCTUnwrap(items.identities.first)
        items.hold(read, in: cell)
        try XCTUnwrap(list.native as? NoView).frame = [0, 0, 100, 120, 0, 0, 0, 0]
        let row = try XCTUnwrap(cell.shown?.placed?.native as? NoView)
        row.frame = [0, 0, 100, 52, 0, -17, 0, 0]
        var shifts: [Double] = []
        items.shiftContent = { shifts.append($0) }
        items.bringItem = { _ in XCTFail("the row is in sight") }
        items.reportVisible()

        items.userScrolled()
        data.wrappedValue = [6, 7, 8]
        runtime.pump.turn()
        XCTAssertNotNil(items.takeEntries())
        row.frame = [0, 0, 100, 52, 0, 35, 0, 0]
        items.reportVisible()
        XCTAssertEqual(shifts, [52], "the row read is brought back where it was")

        row.frame = [0, 0, 100, 52, 0, 35, 0, 0]
        items.userScrolled()
        items.reportVisible()
        XCTAssertEqual(shifts, [52], "the user took the list while the row was on its way")
    }

    /// AN OBSERVER PUT BACK HEARS WHAT SHOWS, though the one before it was told the same.
    func testAnObserverPutBackHearsTheRowsStillShown() throws {
        let observing = State(wrappedValue: true)
        var reports: [[Int]] = []
        Renderer.shared.setApplication(OneWindowApplication {
            let rows = ItemsView([7]) { _ in Text("Seven") }
            (observing.wrappedValue ? rows.onVisibleItemsChanged { reports.append($0) } : rows).id("list")
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cell = Cell()
        items.hold(try XCTUnwrap(items.identities.first), in: cell)
        let frame: [Double] = [0, 0, 100, 100, 0, 0, 0, 0]
        func report() throws {
            try XCTUnwrap(list.native as? NoView).frame = frame
            try XCTUnwrap(cell.shown?.placed?.native as? NoView).frame = frame
            items.reportVisible()
        }
        try report()
        XCTAssertEqual(reports, [[7]])

        observing.wrappedValue = false
        runtime.pump.turn()
        try report()
        observing.wrappedValue = true
        runtime.pump.turn()
        try report()
        XCTAssertEqual(reports, [[7], [7]], "the observer put back heard nothing")
    }

    /// WHERE THE USER LEFT THE LIST IS READ AS THE RECORDS CHANGE, not as it was last told: a record that comes before the frame does
    /// takes no move back.
    func testAnAppendBeforeTheScrollReportLeavesTheUsersMoveAlone() throws {
        let data = State(wrappedValue: ["A", "B", "C"])
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView(data.wrappedValue) { Text($0) }
                .preservesScrollPosition(true)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()

        let cell = Cell()
        items.hold("A", in: cell)
        let room = try XCTUnwrap(list.native as? NoView)
        let row = try XCTUnwrap(cell.shown?.placed?.native as? NoView)
        room.frame = [0, 0, 100, 20, 0, 0, 0, 0]
        row.frame = [0, 0, 100, 52, 0, -7, 0, 0]

        var shifts: [Double] = []
        items.bringItem = { _ in XCTFail("the row is in sight") }
        items.shiftContent = { shifts.append($0) }
        items.reportVisible()

        items.userScrolled()
        row.frame = [0, 0, 100, 52, 0, -24, 0, 0]
        items.showing(["A"])

        // The records arrive before the display's next report.
        data.wrappedValue.append("D")
        runtime.pump.turn()
        XCTAssertNotNil(items.takeEntries())
        items.reportVisible()

        XCTAssertEqual(shifts, [],
                       "an append took back the user's seventeen points")

        // One coming before what is read brings it back to where the user left it, and no farther.
        items.userScrolled()
        row.frame = [0, 0, 100, 52, 0, -30, 0, 0]
        data.wrappedValue.insert("Z", at: 0)
        runtime.pump.turn()
        XCTAssertNotNil(items.takeEntries())
        row.frame = [0, 0, 100, 52, 0, 15, 0, 0]
        items.reportVisible()
        XCTAssertEqual(shifts, [45], "the row read goes back where the user left it")
    }

    /// A RECORD NAMED AS A KEPT VIEW IS THE LIST'S OWN: the scope's view and the row both stand.
    func testAListsInternalEntryCannotClaimAnEditorsIdentity() throws {
        for showingEditor in [false, true] {
            let draft = State(wrappedValue: "Unsaved")
            Renderer.shared.setApplication(OneWindowApplication {
                VStack {
                    if showingEditor {
                        TextEditor(draft.projectedValue).id("Plan")
                    }
                    ItemsView(["Plan"]) { Text($0) }
                }
                .identityScope(keeping: ["Plan"])
            })
            let runtime = HostRuntime.still()
            runtime.connectWindow()
            runtime.pump.turn()
            let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
            let items = ItemHolders(list, in: runtime)
            items.takeEntries()
            let cell = Cell()
            items.hold("Plan", in: cell)
            runtime.pump.turn()
            items.childrenChanged()

            XCTAssertEqual(cell.shown?.id, .named("Plan"),
                           "the reservation swallowed the record, editor \(showingEditor)")
            if showingEditor {
                XCTAssertNotNil(runtime.tree.root?.first(type: .textEditor))
            }
        }
    }

    /// A HEADER THE USER SCROLLED TO IS WHAT IS READ: records that come bring back no row left behind.
    func testAHeaderFillingTheViewportLeavesNoPreviousRowToRestore() throws {
        let data = State(wrappedValue: ["A", "B"])
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView(data.wrappedValue) { Text($0) }
                .header { Text("Introduction").height(200) }
                .preservesScrollPosition(true)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let heading = try XCTUnwrap(items.entries.header)
        let (header, row) = (Cell(), Cell())
        items.hold(heading, in: header)
        items.hold("A", in: row)
        let room = try XCTUnwrap(list.native as? NoView)
        let h = try XCTUnwrap(header.shown?.placed?.native as? NoView)
        let a = try XCTUnwrap(row.shown?.placed?.native as? NoView)
        room.frame = [0, 0, 100, 120, 0, 0, 0, 0]
        h.frame = [0, 0, 100, 200, 0, -100, 0, 0]
        a.frame = [0, 0, 100, 52, 0, 100, 0, 0]
        var brought: [String] = []
        items.bringItem = { brought.append($0) }
        items.reportVisible()

        items.userScrolled()
        h.frame = [0, 0, 100, 200, 0, -40, 0, 0]
        a.frame = [0, 0, 100, 52, 0, 160, 0, 0]
        XCTAssertTrue(items.isVisible(heading))
        XCTAssertFalse(items.isVisible("A"))

        data.wrappedValue.insert("Z", at: 0)
        runtime.pump.turn()
        XCTAssertNotNil(items.takeEntries())
        items.reportVisible()
        XCTAssertEqual(brought, [],
                       "reading the header brought back the earlier row")
    }

    /// A ROW IS KEPT WHERE IT STANDS PAST WHAT THE LIST KEEPS CLEAR, whatever comes to be kept clear meanwhile.
    func testTheKeptOffsetIsFromTheUncoveredViewport() throws {
        let data = State(wrappedValue: ["A", "B"])
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView(data.wrappedValue) { Text($0) }
                .preservesScrollPosition(true)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let items = ItemHolders(list, in: runtime)
        items.takeEntries()
        let cell = Cell()
        items.hold("A", in: cell)
        try XCTUnwrap(list.native as? NoView).frame =
            [0, 0, 100, 120, 0, 0, 0, 0]
        let row = try XCTUnwrap(cell.shown?.placed?.native as? NoView)
        row.frame = [0, 0, 100, 52, 0, -17, 0, 0]
        var shifts: [Double] = []
        items.bringItem = { _ in XCTFail("the row is in sight") }
        items.shiftContent = { shifts.append($0) }
        items.reportVisible()

        data.wrappedValue.insert("Z", at: 0)
        runtime.pump.turn()
        XCTAssertNotNil(items.takeEntries())

        items.viewportInsets = Clearance(
            top: 24, left: 0, bottom: 0, right: 0)
        row.frame = [0, 0, 100, 52, 0, 7, 0, 0]
        items.reportVisible()

        XCTAssertEqual(shifts, [],
                       "the row is still seventeen points above the clear edge")
    }
}

private struct PlainListApplication: Application {
    var body: some Scene { WindowGroup { ItemsView(0..<100) { Text("\($0)") } } }
}

/// An element whose frame the tree reads, counting how often it said where it stands.
@MainActor
private final class Reader: ViewFrameReporter {
    var said = 0

    func reportFrame() {
        said += 1
    }
}
