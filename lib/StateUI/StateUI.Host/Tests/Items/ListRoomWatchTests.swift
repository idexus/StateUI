// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The one rule every host and the test model keep for a list with entries laid out with no room.
final class ListRoomWatchTests: XCTestCase {
    private func standing(
        entries: Int = 3, inSight: Bool = true, width: Double = 320, height: Double = 0, folded: Bool = false,
        foldedByUser: Bool = false, parent: String = "Stack", giver: ListRoomWatch.Giver = .stack
    ) -> ListRoomWatch.Standing {
        ListRoomWatch.Standing(entries: entries, inSight: inSight, width: width, height: height,
                               foldedByAuthor: folded, foldedByUser: foldedByUser, parent: parent, giver: giver)
    }

    /// Said once while it stands with no room, said again only after it had room between.
    func testItIsSaidOnceAStretchAndAgainOnlyAfterItHadRoom() {
        var watch = ListRoomWatch()
        XCTAssertNotNil(watch.complaint(standing()))
        XCTAssertNil(watch.complaint(standing()), "the same stretch")
        XCTAssertNil(watch.complaint(standing(height: 0.5)), "a sliver is room")
        XCTAssertNotNil(watch.complaint(standing()), "nought again after room")
    }

    /// A list with no width is as empty as one with no height; either says so, and asks for the side it lacks.
    func testNoWidthIsNoRoomEither() throws {
        var watch = ListRoomWatch()
        let across = try XCTUnwrap(watch.complaint(standing(width: 0, height: 400, parent: "Row")))
        XCTAssertTrue(across.contains("Give the list a width"), across)
        var down = ListRoomWatch()
        let column = try XCTUnwrap(down.complaint(standing()))
        XCTAssertTrue(column.contains("Give the list a height"), column)
    }

    /// Nothing is said for an empty list, one out of sight or one its author folded - and each is a stretch's end,
    /// so the nought after it is said anew.
    func testAnEmptyAHiddenOrAFoldedListIsNotSaid() {
        var watch = ListRoomWatch()
        XCTAssertNil(watch.complaint(standing(entries: 0)))
        XCTAssertNil(watch.complaint(standing(inSight: false)))
        XCTAssertNil(watch.complaint(standing(folded: true)))
        XCTAssertNil(watch.complaint(standing(foldedByUser: true)), "a pane the user dragged shut")
        XCTAssertNotNil(watch.complaint(standing()))
        XCTAssertNil(watch.complaint(standing(inSight: false)), "hidden ends the stretch")
        XCTAssertNotNil(watch.complaint(standing()), "shown again with no room")
    }

    /// A list stands in a pane the user shut where every element from it up to a split view's pane that has a frame
    /// stands with none of the side it lacks - one with no view of its own passed over - across or down; not where
    /// the pane has room, nor where no split view holds it.
    @MainActor
    func testAPaneShutIsFoundThroughWhatHasNoViewAcrossAndDown() throws {
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { false }, makeNative: { patch in
            patch.id == .named("between") ? NoView(presentsView: false) : NoView()
        }, log: { _ in })
        func tree(_ holder: NodeType) -> HostPatch {
            var between = HostPatch(id: .named("between"), type: .stack)
            between.children = .arranged([HostPatch(id: .named("list"), type: .itemsView)])
            var pane = HostPatch(id: .named("pane"), type: .grid)
            pane.children = .arranged([between])
            var split = HostPatch(id: .named("split"), type: holder)
            split.children = .arranged([pane])
            return split
        }
        for (holder, shut) in [(NodeType.splitView, true), (.stack, false)] {
            runtime.tree.apply(tree(holder), complete: true)
            let root = try XCTUnwrap(runtime.tree.root)
            let list = try XCTUnwrap(root.first(id: .named("list")))
            let frame = { (id: String, numbers: [Double]?) in (root.first(id: .named(id))?.native as? NoView)?.frame = numbers }
            frame("between", nil)
            frame("split", [0, 0, 206, 160, 0, 0, 0, 0])
            frame("pane", [0, 0, 0, 160, 0, 0, 0, 0])
            frame("list", [0, 0, 0, 160, 0, 0, 0, 0])
            XCTAssertEqual(ItemHolders.inAPaneShut(list, width: true), shut, "\(holder): across, through a holder of no view")
            frame("pane", [0, 0, 206, 0, 0, 0, 0, 0])
            frame("list", [0, 0, 206, 0, 0, 0, 0, 0])
            XCTAssertEqual(ItemHolders.inAPaneShut(list, width: false), shut, "\(holder): down")
            frame("pane", [0, 0, 206, 160, 0, 0, 0, 0])
            XCTAssertFalse(ItemHolders.inAPaneShut(list, width: false), "\(holder): a pane with room")
        }
    }

    /// The words carry what the author needs to find the list: its size, its entries and its parent - and who gave
    /// the room says why, each giver its own reason.
    func testTheWordsNameTheSizeTheEntriesAndTheParent() throws {
        var watch = ListRoomWatch()
        let words = try XCTUnwrap(watch.complaint(standing(entries: 12, width: 320, height: 0, parent: "Stack")))
        XCTAssertTrue(words.contains("320 × 0"), words)
        XCTAssertTrue(words.contains("12"), words)
        XCTAssertTrue(words.contains("Stack"), words)
        var reasons: Set<String> = []
        for giver in [ListRoomWatch.Giver.stack, .scroller, .parent("Grid")] {
            var each = ListRoomWatch()
            reasons.insert(try XCTUnwrap(each.complaint(standing(giver: giver))))
        }
        XCTAssertEqual(reasons.count, 3, "each giver says its own reason")
    }
}
