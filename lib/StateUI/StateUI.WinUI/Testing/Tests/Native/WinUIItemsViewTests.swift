// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

/// What the library said, as a test hears it.
private final class Said: @unchecked Sendable {
    var complaints: [Complaint] = []
    var emptyViewports: [String] { complaints.filter { $0.code == .emptyViewport }.map(\.message) }
}

/// WinUI's own ItemsView under the host: a list measured in the room it stands in.
final class WinUIItemsViewTests: XCTestCase {
    func testMultipleSelectionCentersTheCheckboxInEachListRow() throws {
        try onUIThread {
            let selected = State(wrappedValue: Set([0]))
            let host = WinUIRuntime.running(reducesMotion: true) {
                ItemsView(0..<2) { row in
                    Rectangle().fill(.red).height(row == 0 ? 48 : 68)
                }
                .selection(selected.projectedValue)
                .height(150)
            }
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { list.selectedForTesting.count == 1 && list.list.frame.width > 40 && list.list.frame.height >= 116 }
            let x = list.list.frame.width - 18
            let samples = (0..<116).map { (x, Double($0)) }
            var pixels: [UInt32] = []
            host.settle {
                pixels = list.list.pixels(at: samples)
                return Set(pixels.prefix(48)).count > 1 && Set(pixels.suffix(68)).count > 1
            }
            for row in [0..<48, 48..<116] {
                let mark = row.filter { pixels[$0] != pixels[row.lowerBound + 1] }
                let top = try XCTUnwrap(mark.first, "row \(row), \(list.list.frame) colors \(Set(pixels))")
                let bottom = try XCTUnwrap(mark.last)
                XCTAssertEqual(Double(top + bottom + 1) / 2, Double(row.lowerBound + row.upperBound) / 2,
                               accuracy: 1, "checkbox at \(top)...\(bottom) in \(row)")
            }
        }
    }

    func testOnlyMultipleSelectionClearsTheSelectionOutline() throws {
        try onUIThread {
            let selected = State(wrappedValue: Set([1, 3]))
            let host = WinUIRuntime.running {
                ItemsView(0..<6) { Text("Row \($0)") }.selection(selected.projectedValue)
            }
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { list.selectedForTesting.count == 2 }
            let driver = WinUIDriver()
            let outline = { try driver.read(list.list, "selectionOutline") }
            XCTAssertEqual(list.selectedForTesting.count, 2)
            let clear = String(repeating: "#00000000", count: 8)
            XCTAssertEqual(try outline(), clear)
            for mode in [SelectionMode.single, .multiple, .none] {
                stateui_winui_items_set_selection(list.list.handle, mode.rawValue, nil, 0, false)
                XCTAssertEqual(try outline(), mode == .multiple ? clear : "")
            }
        }
    }

    func testActionsOutsideTwoHorizontalListsStillRunAfterScrolling() throws {
        try onUIThread {
            let count = State(wrappedValue: 0)
            let host = WinUIRuntime.running {
                VStack {
                    ItemsView(1...200) { Text("Card \($0)").width(120) }
                        .layout(.row(spacing: 8)).height(80)
                    ItemsView(1...20) { Text("Tag \($0)").padding(horizontal: 14, vertical: 0) }
                        .layout(.row(spacing: 8)).height(40)
                    Button("Change") { count.wrappedValue += 1 }
                    Text("Count \(count.wrappedValue)").id("count")
                }.width(320)
            }
            let lists = host.views(WinUIItemsView.self)
            let label = try XCTUnwrap(host.view(id: .named("count")) as? WinUITextView)
            XCTAssertEqual(lists.count, 2)
            for (index, list) in lists.enumerated() {
                host.settle { list.standing.reach.x > 0 && stateui_winui_is_loaded(list.list.handle) }
                let target = try XCTUnwrap(list.holders.entries.sections.first?.items[14])
                list.scroll(to: target, alignment: .start, answering: nil)
                host.settle { list.standing.offset.x > 0 }
                XCTAssertGreaterThan(list.standing.offset.x, 0, "row \(index), reach \(list.standing.reach.x)")
                try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
                host.settle { label.text == "Count \(index + 1)" }
                XCTAssertEqual(count.wrappedValue, index + 1)
                XCTAssertEqual(label.text, "Count \(index + 1)")
            }
        }
    }

    /// A list with entries that WinUI lays out with no room says so once the host rests: one whose column was given none. A list given its
    /// height says nothing.
    func testAListLaidOutWithNoRoomIsSaidOnce() throws {
        onUIThread {
            let said = Said()
            Complaints.route(to: { said.complaints.append($0) })
            defer { Complaints.route(to: nil) }
            let host = WinUIRuntime.running {
                VStack {
                    Text("Above")
                    VStack { ItemsView(0..<3) { Text("Folded \($0)") } }.height(0)
                    ItemsView(0..<4) { Text("Kept \($0)") }.height(160)
                }
                .width(304)
            }
            host.settle(until: { !said.emptyViewports.isEmpty })
            XCTAssertEqual(said.emptyViewports.count, 1, "\(said.emptyViewports)")
            XCTAssertTrue(said.emptyViewports.contains { $0.contains("3 entries") }, "the list its column gave nought")
            XCTAssertFalse(said.emptyViewports.contains { $0.contains("4 entries") }, "the list given its height")
        }
    }

    /// A list whose window is widened and narrowed stands at each new width: a layout WinUI cannot settle ends the
    /// process. Every width fits a screen of 1024 x 768, where a larger window is cut to the screen.
    func testAListWhoseWindowChangesItsWidthSettles() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Grid {
                    ItemsView(0..<1_000) { number in
                        HStack {
                            Text("\(number)").width(90)
                            Text("\(number * number)")
                        }
                        .padding(horizontal: 14, vertical: 10)
                    }
                    .header { Text("N and N²").padding(horizontal: 14, vertical: 8) }
                    .gridRow(0)

                    Text("Tap a row.").gridRow(1)
                }
                .rows(.fill, .automatic)
            }
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            let window = try XCTUnwrap(host.window)

            for (width, height) in [(750.0, 600.0), (1000.0, 700.0), (650.0, 500.0), (900.0, 650.0)] {
                window.request(WindowFrameRequest(width: width, height: height))
                host.settle(until: { abs(list.laidOutFrame.width - width) < 0.5 })
                XCTAssertEqual(list.laidOutFrame.width, width, accuracy: 0.5, "the list stands as wide as its window")
            }
        }
    }

    /// A row's scroller views the whole height the row stands in: its scroll bar lies over the items, taking none
    /// of their room. Where it does not, the failure says what the scroller holds - its viewport, the list's size,
    /// the bar's visibility as asked and as computed, whether the system hides bars by itself, and the scale.
    func testARowsScrollerViewsItsWholeHeight() throws {
        try onUIThread {
            let driver = WinUIDriver()
            defer { driver.close() }
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    ItemsView(0..<1_000) { Text("Item \($0)").padding(12) }.layout(.row(spacing: 8)).width(300).height(60)
                }
            }
            let host = try XCTUnwrap(driver.runtime)
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { !host.views(WinUITextView.self).isEmpty }
            var state = [Double](repeating: 0, count: 8)
            stateui_winui_items_scroller_state(list.list.handle, &state)
            let said = "viewport \(state[0]) x \(state[1]), list \(state[2]) x \(state[3]), bar asked \(state[4]) computed "
                + "\(state[5]), system hides bars \(state[6]), scale \(state[7])"
            XCTAssertEqual(state[1], 60, accuracy: 0.5, said)
        }
    }

    /// A list of items alike is as long as its items once laid out: no cell is measured in a room the list never
    /// stood in, which WinUI's estimate of its extent would keep - at any scale.
    func testAListOfItemsAlikeIsAsLongAsItsItems() throws {
        try onUIThread {
            let driver = WinUIDriver()
            defer { driver.close() }
            _ = driver.start(clock: nil, reducesMotion: true) {
                ItemsView(0..<1_000) { Text("Item \($0)").padding(12) }.height(300)
            }
            let host = try XCTUnwrap(driver.runtime)
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { list.standing.reach.y > 0 }
            let item = try XCTUnwrap(host.views(WinUITextView.self).first).laidOutFrame.height
            XCTAssertEqual(list.standing.reach.y + 300, 1_000 * item, accuracy: 0.01, "as long as its items")
        }
    }

    /// A scroll to the end asked in the breath after the list is told what to keep clear stands its last item clear
    /// of it.
    /// Design: docs/design/platforms/winui/items.md#scrolling-to-an-item
    func testAScrollAskedAsTheClearanceTurnsStandsItsItemClear() throws {
        try onUIThread {
            let driver = WinUIDriver()
            defer { driver.close() }
            _ = driver.start(clock: nil, reducesMotion: true) {
                ItemsView(0..<60) { Text("Item \($0)").padding(12) }.height(300)
            }
            let host = try XCTUnwrap(driver.runtime)
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { list.standing.reach.y > 0 && stateui_winui_is_loaded(list.list.handle) }
            for _ in 0..<20 { host.step() }
            let reach = list.standing.reach.y
            let last = try XCTUnwrap(list.holders.entries.sections.first?.items.last)

            // The room turns and is laid out, and the scroll comes before WinUI's own layout has run.
            list.applyClearance(Clearance(top: 0, left: 0, bottom: 43, right: 0))
            list.arrange(in: list.laidOutFrame)
            list.scroll(to: last, alignment: .end, answering: nil)

            host.settle { abs(list.standing.offset.y - (reach + 43)) < 1 }
            XCTAssertEqual(list.standing.offset.y, reach + 43, accuracy: 1, "the last item clear above what the list keeps clear")
        }
    }

    /// A room that turns while WinUI's bring is under way stands the item again once that bring has landed: a bring
    /// asked before the first lands is lost, and the list would rest where the room it had put the item.
    /// Design: docs/design/platforms/winui/items.md#scrolling-to-an-item
    func testARoomTurningWhileAnItemIsBroughtStandsItAgainOnceItLanded() throws {
        try onUIThread {
            let driver = WinUIDriver()
            defer { driver.close() }
            _ = driver.start(clock: nil, reducesMotion: true) {
                ItemsView(0..<60) { Text("Item \($0)").padding(12) }.height(300)
            }
            let host = try XCTUnwrap(driver.runtime)
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { list.standing.reach.y > 0 && stateui_winui_is_loaded(list.list.handle) }
            for _ in 0..<20 { host.step() }
            let reach = list.standing.reach.y
            let last = try XCTUnwrap(list.holders.entries.sections.first?.items.last)

            // The scroll is asked, and before it lands the list is told what to keep clear.
            list.scroll(to: last, alignment: .end, answering: nil)
            list.applyClearance(Clearance(top: 0, left: 0, bottom: 43, right: 0))

            host.settle { abs(list.standing.offset.y - (reach + 43)) < 1 }
            XCTAssertEqual(list.standing.offset.y, reach + 43, accuracy: 1, "the last item clear above what the list keeps clear")
        }
    }

    /// Narrator reads a row by its container's name alone: each row is named by what its item says, and named again
    /// as that changes.
    func testARowIsNamedByWhatItsItemSays() throws {
        try onUIThread {
            let doubled = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                ItemsView(0..<50) { number in
                    HStack {
                        Text("\(number)")
                        Text("\(doubled.wrappedValue ? number * 2 : number * number)")
                    }
                }
                .height(300)
            }
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { Self.rowName(list, 3) == "3, 9" }
            XCTAssertEqual(Self.rowName(list, 3), "3, 9")

            doubled.wrappedValue = true
            host.settle { Self.rowName(list, 3) == "3, 6" }
            XCTAssertEqual(Self.rowName(list, 3), "3, 6", "named again")
        }
    }

    /// A list whose panel leaves by an effect in the middle of a glide stands still where it is while the panel fades:
    /// it left the tree, and a row it glided to would come empty.
    func testAListLeavingInAGlideStandsStill() throws {
        try onUIThread {
            let shown = State(wrappedValue: true)
            let host = WinUIRuntime.running {
                VStack {
                    Text("Above")
                    if shown.wrappedValue {
                        VStack { ItemsView(0..<200) { Text("Row \($0)").height(40) }.width(300).height(400) }
                            .transition(Transition(enter: .identity, exit: .opacity))
                            .motionLaw(.eased(.milliseconds(900), curve: .linear))
                    }
                }
            }
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { list.standing.reach.y > 0 && stateui_winui_is_loaded(list.list.handle) }
            for _ in 0..<20 { host.step() }
            list.scroll(to: try XCTUnwrap(list.holders.entries.sections.first?.items[14]), alignment: .start, answering: nil)
            host.settle { list.standing.offset.y > 1 }
            XCTAssertLessThan(list.standing.offset.y, list.standing.reach.y - 1, "on its way")

            shown.wrappedValue = false
            host.runtime.pump.turn()
            for _ in 0..<4 { host.step() }
            let stood = list.standing.offset.y
            for _ in 0..<10 {
                for _ in 0..<2 { host.step() }
                XCTAssertEqual(list.standing.offset.y, stood, accuracy: 1, "still while its panel fades")
            }
        }
    }

    /// The screen runs ahead of what the program heard: a list leaving in a glide as the thread was busy stands where
    /// the glide had brought it, not back where its last report said.
    func testAListLeavingInAGlideStandsWhereTheScreenShowsIt() throws {
        try onUIThread {
            let shown = State(wrappedValue: true)
            let host = WinUIRuntime.running {
                VStack {
                    if shown.wrappedValue {
                        VStack { ItemsView(0..<200) { Text("Row \($0)").height(40) }.width(300).height(400) }
                            .transition(Transition(enter: .identity, exit: .opacity))
                            .motionLaw(.eased(.milliseconds(900), curve: .linear))
                    }
                }
            }
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { list.standing.reach.y > 0 && stateui_winui_is_loaded(list.list.handle) }
            for _ in 0..<20 { host.step() }
            list.scroll(to: try XCTUnwrap(list.holders.entries.sections.first?.items[14]), alignment: .start, answering: nil)
            host.settle { list.standing.offset.y > 1 }
            let heard = list.standing.offset.y
            let destination = 14.0 * 40
            XCTAssertGreaterThan(heard, 1, "the native scroll started")
            Thread.sleep(forTimeInterval: 0.1)

            shown.wrappedValue = false
            host.runtime.pump.turn()
            var seen = [list.standing.offset.y]
            for _ in 0..<20 {
                Thread.sleep(forTimeInterval: 0.02)
                host.step()
                seen.append(list.standing.offset.y)
            }
            XCTAssertEqual([heard] + seen, ([heard] + seen).sorted(), "it never goes back")
            let stopped = list.standing.offset.y
            XCTAssertLessThanOrEqual(stopped, destination + 1)
            if heard >= destination - 1 {
                // Windows can complete the entire scroll before the first report, including with animations disabled.
                XCTAssertTrue(seen.allSatisfy { abs($0 - destination) <= 1 }, "a completed scroll stays at its target")
            } else {
                XCTAssertGreaterThan(stopped, heard, "the compositor advanced while the thread was busy")
                XCTAssertEqual(seen.suffix(4).min() ?? 0, stopped, accuracy: 1, "the exiting list stopped")
            }
        }
    }

    /// A list that comes back into the window - its tab selected again - hears its scroller once: its handlers hang on
    /// a scroller once, however often WinUI loads the list.
    func testAListHearsItsScrollerOnceHoweverOftenItComesBack() throws {
        try onUIThread {
            let tab = State(wrappedValue: 0)
            let host = WinUIRuntime.running {
                TabView([0, 1]) { number in
                    if number == 0 {
                        ItemsView(0..<50) { Text("\($0)") }.pageTitle("List")
                    } else {
                        Text("Other").pageTitle("Other")
                    }
                }
                .selection(tab.projectedValue)
            }
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            host.settle { stateui_winui_items_scroller_handlers(list.list.handle) == 1 }
            XCTAssertEqual(stateui_winui_items_scroller_handlers(list.list.handle), 1)

            for _ in 0..<3 {
                tab.wrappedValue = 1
                host.settle { !stateui_winui_is_loaded(list.list.handle) }
                XCTAssertFalse(stateui_winui_is_loaded(list.list.handle), "out of the window with its tab")
                tab.wrappedValue = 0
                host.settle { stateui_winui_is_loaded(list.list.handle) }
            }
            XCTAssertEqual(stateui_winui_items_scroller_handlers(list.list.handle), 1, "one set, not one a load")
        }
    }

    /// A native selection keeps each authored string whole: an empty identity and a line feed are values too.
    func testNativeSelectionKeepsEachAuthoredStringIdentityWhole() throws {
        try onUIThread {
            let selected = State<Set<String>>(wrappedValue: [])
            var heard: [Set<String>] = []
            let driver = WinUIDriver()
            defer { driver.close() }
            _ = driver.start(clock: nil, reducesMotion: true) {
                ItemsView(Self.authoredIdentities) { identity in
                    Text(identity.isEmpty ? "empty item" : identity)
                }
                .selection(selected.projectedValue)
                .onSelectionChanged { heard.append(selected.wrappedValue) }
                .height(360)
            }
            let host = try XCTUnwrap(driver.runtime)
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            XCTAssertEqual(list.holders.identities, Self.authoredIdentities,
                "distinct authored strings reached the host whole")

            let selections: [[String]] = [["ordinary"], ["a\nb"], [""], ["a\nb", ""], []]
            for wanted in selections {
                selected.wrappedValue = Set(wanted)
                host.settle { list.selectedForTesting == wanted }
                XCTAssertEqual(list.selectedForTesting, wanted, "native selection for \(wanted.debugDescription)")
                XCTAssertEqual(selected.wrappedValue, Set(wanted), "a program's write is not a user report")
            }
            XCTAssertEqual(heard, [], "program selection raises no user event")
        }
    }

    /// WinUI's SelectionChanged reaches the same state and event without splitting or dropping an identity.
    func testNativeSelectionReportsEachAuthoredStringIdentityWhole() throws {
        try onUIThread {
            let selected = State<Set<String>>(wrappedValue: [])
            var heard: [Set<String>] = []
            let driver = WinUIDriver()
            defer { driver.close() }
            _ = driver.start(clock: nil, reducesMotion: true) {
                ItemsView(Self.authoredIdentities) { identity in
                    Text(identity.isEmpty ? "empty item" : identity)
                }
                .selection(selected.projectedValue)
                .onSelectionChanged { heard.append(selected.wrappedValue) }
                .height(360)
            }
            let host = try XCTUnwrap(driver.runtime)
            let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
            XCTAssertEqual(list.holders.identities, Self.authoredIdentities)

            for place in 0..<3 {
                selected.wrappedValue = []
                host.settle { list.selectedForTesting.isEmpty }
                heard = []
                let wanted: Set<String> = [Self.authoredIdentities[place]]

                list.chooseForTesting(place)
                host.settle { selected.wrappedValue == wanted && !heard.isEmpty }

                XCTAssertEqual(
                    selected.wrappedValue, wanted,
                    "native event for \(Self.authoredIdentities[place].debugDescription)")
                XCTAssertEqual(
                    heard, [wanted], "the event is heard once, the state holding exactly the selected item")
                XCTAssertEqual(
                    list.selectedForTesting, [Self.authoredIdentities[place]], "the same item stays selected natively")
            }
        }
    }

    private static let authoredIdentities = ["ordinary", "a\nb", "", "a", "b"]

    /// What Narrator calls the row at `position`; nil where no cell holds it.
    @MainActor
    private static func rowName(_ list: WinUIItemsView, _ position: Int) -> String? {
        let ids = list.holders.entries.sections.flatMap(\.items)
        guard ids.indices.contains(position), let cell = list.holders.holder(of: ids[position]) as? WinUIItemCell
        else { return nil }
        var bytes = [CChar](repeating: 0, count: 256)
        let length = stateui_winui_items_row_name(list.list.handle, cell.number, &bytes, Int32(bytes.count))
        return String(decoding: bytes.prefix(Int(max(length, 0))).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}
