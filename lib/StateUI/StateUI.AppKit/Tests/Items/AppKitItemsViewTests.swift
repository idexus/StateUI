// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
import XCTest

/// Two chores in a grid's row, selected and refreshed by a pull, as the record-editing sample lists them.
private struct ChoresPage: View {
    @State private var selected: Int? = 1
    @State private var refreshing = false

    var body: some View {
        Grid {
            VStack { Text("A value and its event") }.gridRow(0)
            ItemsView(["Dishes", "Laundry ✓"].indices) { index in
                Text(["Dishes", "Laundry ✓"][index]).padding(horizontal: 14, vertical: 10)
            }
            .selection($selected)
            .isRefreshing($refreshing)
            .onRefreshRequested { refreshing = false }
            .gridRow(1)
        }
        .rows(.automatic, .fixed(300))
        .width(300)
    }
}

/// Three items, the first selected.
private struct ChoosingPage: View {
    @State private var selected: Int? = 0

    var body: some View {
        ItemsView(0..<3) { Text("Item \($0)").padding(12) }
            .selection($selected)
            .width(300).height(400)
    }
}

/// What a list opened, in order, and what stood selected as it did.
private enum Opened {
    nonisolated(unsafe) static var items: [Int] = []
    nonisolated(unsafe) static var selectedAsOpened: [String] = []
}

/// Three items selecting one, the second selected, telling what it opens.
private struct OpeningOnePage: View {
    @State private var selected: Int? = 1

    var body: some View {
        ItemsView(0..<3) { Text("Item \($0)").padding(12) }
            .selection($selected)
            .onItemActivated {
                Opened.items.append($0)
                Opened.selectedAsOpened.append(selected.map(String.init) ?? "none")
            }
            .width(300).height(400)
    }
}

/// Three items selecting many, the second selected, telling what it opens.
private struct OpeningManyPage: View {
    @State private var selected: Set<Int> = [1]

    var body: some View {
        ItemsView(0..<3) { Text("Item \($0)").padding(12) }
            .selection($selected)
            .onItemActivated { Opened.items.append($0) }
            .width(300).height(400)
    }
}

/// What the library said, as a test hears it.
private final class Said: @unchecked Sendable {
    var complaints: [Complaint] = []
    var emptyViewports: [String] { complaints.filter { $0.code == .emptyViewport }.map(\.message) }
}

@MainActor
final class AppKitItemsViewTests: XCTestCase {
    /// A list with entries that AppKit lays out with no room says so once the host rests: one in a column with no
    /// height of its own, one whose column was given none. A list given its height says nothing.
    func testAListLaidOutWithNoRoomIsSaidOnce() throws {
        let said = Said()
        Complaints.route(to: { said.complaints.append($0) })
        defer { Complaints.route(to: nil) }
        let host = AppKitRuntime.running(reducesMotion: true) {
            VStack {
                Text("Above")
                ItemsView(0..<5) { Text("Natural \($0)") }
                VStack { ItemsView(0..<3) { Text("Folded \($0)") } }.height(0)
                ItemsView(0..<4) { Text("Kept \($0)") }.height(160)
            }
            .width(301)
        }
        defer { host.finish() }
        for _ in 0..<60 {
            guard said.emptyViewports.count < 2 else { break }
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
            host.displayFrameForTesting()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
        }
        for _ in 0..<10 {
            host.runtime.pump.turn()
            host.displayFrameForTesting()
        }
        XCTAssertEqual(said.emptyViewports.count, 2, "\(said.emptyViewports)")
        XCTAssertTrue(said.emptyViewports.contains { $0.contains("5 entries") }, "the list in a column")
        XCTAssertTrue(said.emptyViewports.contains { $0.contains("3 entries") }, "the list its column gave nought")
        XCTAssertFalse(said.emptyViewports.contains { $0.contains("4 entries") }, "the list given its height")
    }

    @MainActor
    func testPrependingKeepsTheFirstVisibleItem() throws {
        let data = State(wrappedValue: Array(50..<130))
        var reports: [[Int]] = []
        let host = AppKitRuntime.running(reducesMotion: true) {
            ItemsView(data.wrappedValue) { id in
                Text("Record \(id)").height(40)
            }.height(120).width(300)
                .onVisibleItemsChanged { reports.append($0) }
                .preservesScrollPosition(true)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        func settle(_ condition: () -> Bool) {
            for _ in 0..<120 {
                host.runtime.pump.turn()
                host.windowsForTesting.first?.window?.layoutIfNeeded()
                host.displayFrameForTesting()
                if condition() { return }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            }
        }
        settle { reports.last?.first == 50 }
        XCTAssertEqual(reports.last?.first, 50)
        items.scrollForTesting(to: Point(x: 0, y: 17))
        settle { reports.last?.count == 4 }
        func leadingOffset(_ item: Int) -> Double? {
            items.collection.layoutAttributesForItem(at: IndexPath(item: item, section: 0))
                .map { $0.frame.minY - items.collection.visibleRect.minY }
        }
        let offset = try XCTUnwrap(leadingOffset(0))
        XCTAssertEqual(offset, -17, accuracy: 1)
        let original = try XCTUnwrap(reports.last)
        XCTAssertEqual(original.first, 50)
        data.wrappedValue = Array(0..<130)
        settle { abs((leadingOffset(50) ?? 1000) - offset) <= 1 && reports.last == original }
        XCTAssertEqual(reports.last, original)
        XCTAssertEqual(try XCTUnwrap(leadingOffset(50)), offset, accuracy: 1)
    }

    /// RECORDS THAT COME AT THE END WHILE THE USER SCROLLS TAKE NO MOVE BACK: each step of the hand stands, whichever side of a
    /// frame the records come on.
    @MainActor
    func testRecordsAddedUnderALiveScrollTakeNoMoveBack() throws {
        let data = State(wrappedValue: Array(0..<120))
        let host = AppKitRuntime.running(reducesMotion: true) {
            ItemsView(data.wrappedValue) { id in Text("Record \(id)").height(Double(30 + id % 3 * 25)) }.height(240).width(300)
                .preservesScrollPosition(true)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        let scroller = try XCTUnwrap(items.collection.enclosingScrollView)
        func step() {
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
            host.displayFrameForTesting()
        }
        for _ in 0..<20 { step() }
        /// Moves the list as the hand does, and says how far the record at its top went.
        func drag(_ by: Double) throws -> Double {
            let clip = scroller.contentView
            let path = try XCTUnwrap(items.collection.indexPathForItem(at: NSPoint(x: 10, y: clip.bounds.minY + 1)))
            func stands() throws -> Double {
                try XCTUnwrap(items.collection.layoutAttributesForItem(at: path)).frame.minY - clip.bounds.minY
            }
            let before = try stands()
            clip.scroll(to: NSPoint(x: 0, y: clip.bounds.minY + by))
            scroller.reflectScrolledClipView(clip)
            data.wrappedValue.append(data.wrappedValue.count)
            step()
            return try before - stands()
        }
        for _ in 0..<20 { _ = try drag(40) }
        for _ in 0..<20 { step() }
        NotificationCenter.default.post(name: NSScrollView.willStartLiveScrollNotification, object: scroller)
        defer { NotificationCenter.default.post(name: NSScrollView.didEndLiveScrollNotification, object: scroller) }
        let steps = try (0..<12).map { _ in try drag(17) }
        // At the first change after a rest AppKit guesses again what it had measured, a row's height at most.
        XCTAssertGreaterThan(steps[0], 17 - 80)
        for (at, step) in steps.enumerated().dropFirst() { XCTAssertEqual(step, 17, accuracy: 1, "step \(at) of the hand") }
    }

    /// RECORDS THAT COME BEFORE WHAT IS READ WHILE THE USER SCROLLS KEEP IT IN SIGHT: each step of the hand stands, and the older
    /// messages go in above.
    @MainActor
    func testRecordsComingBeforeUnderALiveScrollKeepWhatIsRead() throws {
        for still in [true, false] { try scrollsAsRecordsComeBefore(still: still) }
    }

    /// Scrolls a list as records come before what is read, the change animated or not.
    @MainActor
    private func scrollsAsRecordsComeBefore(still: Bool) throws {
        let data = State(wrappedValue: Array(1_000..<1_120))
        let host = AppKitRuntime.running(reducesMotion: still) {
            ItemsView(data.wrappedValue) { id in Text("Record \(id)").height(Double(30 + id % 3 * 25)) }.height(240).width(300)
                .preservesScrollPosition(true)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        let scroller = try XCTUnwrap(items.collection.enclosingScrollView)
        func step() {
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
            host.displayFrameForTesting()
        }
        for _ in 0..<20 { step() }
        /// Moves the list as the hand does, and says how far the record at its top went.
        func drag(_ by: Double) throws -> Double {
            let clip = scroller.contentView
            let path = try XCTUnwrap(items.collection.indexPathForItem(at: NSPoint(x: 10, y: clip.bounds.minY + 1)))
            func stands(_ path: IndexPath) throws -> Double {
                try XCTUnwrap(items.collection.layoutAttributesForItem(at: path)).frame.minY - clip.bounds.minY
            }
            let before = try stands(path)
            // The records are in, and the hand moves on before a frame tells where they left the list.
            data.wrappedValue.insert(data.wrappedValue[0] - 1, at: 0)
            host.runtime.pump.turn()
            clip.scroll(to: NSPoint(x: 0, y: clip.bounds.minY + by))
            scroller.reflectScrolledClipView(clip)
            NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: scroller)
            step()
            return try before - stands(IndexPath(item: path.item + 1, section: 0))
        }
        for _ in 0..<20 { _ = try drag(40) }
        for _ in 0..<20 { step() }
        NotificationCenter.default.post(name: NSScrollView.willStartLiveScrollNotification, object: scroller)
        defer { NotificationCenter.default.post(name: NSScrollView.didEndLiveScrollNotification, object: scroller) }
        let steps = try (0..<12).map { _ in try drag(17) }
        // AppKit measures a row it guessed at now and then, a row's height off at most, and the hand's way is kept.
        XCTAssertEqual(steps.reduce(0, +), 12 * 17, accuracy: 80, "\(steps), motion reduced \(still)")
        XCTAssertGreaterThan(steps.filter { abs($0 - 17) <= 1 }.count, 8, "\(steps), motion reduced \(still)")
    }

    @MainActor
    func testPrependWithVariableRowsGridAndHorizontalReadingDirections() throws {
        for (layout, rtl) in [(ItemsLayout.list(), false), (.grid(minimumItemWidth: 90, spacing: 0), false),
                              (.row(spacing: 0), false), (.row(spacing: 0), true)] {
            let data = State(wrappedValue: Array(50..<130))
            var reports: [[Int]] = []
            let host = AppKitRuntime.running(reducesMotion: true) {
                ItemsView(data.wrappedValue) { id in
                    Text("Item \(id)").width(70).height(id.isMultiple(of: 2) ? 48 : 36)
                }.layout(layout).width(300).height(120)
                    .layoutDirection(rtl ? .rightToLeft : .leftToRight)
                    .onVisibleItemsChanged { reports.append($0) }
                    .preservesScrollPosition(true)
            }
            defer { host.finish() }
            let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
            func settle(_ condition: () -> Bool) {
                for _ in 0..<120 {
                    host.runtime.pump.turn()
                    host.windowsForTesting.first?.window?.layoutIfNeeded()
                    host.displayFrameForTesting()
                    if condition() { return }
                    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
                }
            }
            func offset(_ index: Int) -> Double? {
                let viewport = items.collection.visibleRect
                return items.collection.layoutAttributesForItem(at: IndexPath(item: index, section: 0)).map {
                    layout.isAcross ? $0.frame.minX - viewport.minX : $0.frame.minY - viewport.minY
                }
            }
            settle { reports.last?.isEmpty == false }
            let visible = try XCTUnwrap(reports.last)
            XCTAssertEqual(visible, visible.sorted())
            let anchor = try XCTUnwrap(visible.first)
            let before = try XCTUnwrap(offset(anchor - 50))
            data.wrappedValue = Array(0..<130)
            settle { abs((offset(anchor) ?? 10000) - before) <= 1 && reports.last?.contains(anchor) == true }
            XCTAssertEqual(try XCTUnwrap(offset(anchor)), before, accuracy: 1, "\(layout), rtl \(rtl)")
            XCTAssertTrue(reports.last?.contains(anchor) == true)
        }
    }

    /// A selected item lays the platform's accent over the page at a fifth of its strength, as every host's list shows
    /// the user's selection; an item at rest lays nothing.
    @MainActor
    func testASelectedItemShowsTheAccentOverThePage() throws {
        let host = autoreleasepool { AppKitRuntime.running { ChoosingPage() } }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        for _ in 0..<100 {
            guard items.collection.visibleItems().isEmpty else { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
        }

        let holders = items.collection.visibleItems()
            .compactMap { $0.view as? AppKitItemCellView }
            .sorted { $0.frame.minY < $1.frame.minY }
        XCTAssertEqual(holders.count, 3)
        XCTAssertEqual(holders.first?.fill, NSColor.controlAccentColor.withAlphaComponent(0.2),
            "the selection in the accent")
        XCTAssertEqual(holders.dropFirst().map(\.fill), [nil, nil], "an item at rest lays a color")
    }
    /// Every row's words stand in the list's accessibility tree, below the list - what VoiceOver reads of a row, and
    /// what a row is pressed by its name with - and no row stands there twice.
    /// Design: docs/design/platforms/appkit/items.md#a-row-to-accessibility
    @MainActor
    func testEveryRowsWordsStandInTheListsAccessibility() throws {
        let host = autoreleasepool { AppKitRuntime.running { ChoresPage() } }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        for _ in 0..<100 {
            guard items.collection.visibleItems().isEmpty else { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
        }

        var said: [String] = []
        // AppKit's own elements - a section of the collection - answer accessibility by its methods, not by type.
        func words(_ element: AnyObject) -> String? {
            (element as? NSObject)?.value(forKey: "accessibilityValue") as? String
        }
        func read(_ element: AnyObject, depth: Int) {
            guard depth < 12 else { return }
            let role = element.accessibilityRole?()
            if role == .staticText, let words = words(element) { said.append(words) }
            for child in element.accessibilityChildren?() ?? [] { read(child as AnyObject, depth: depth + 1) }
        }
        read(items.collection, depth: 0)

        XCTAssertEqual(said.sorted(), ["Dishes", "Laundry ✓"])
    }

    /// A section added before the others brings its own header, and every other section keeps its own: a section is
    /// known by its name, not its place.
    @MainActor
    func testASectionAddedOnTopBringsItsOwnHeader() throws {
        let days = State(wrappedValue: ["Yesterday"])
        let host = autoreleasepool {
            AppKitRuntime.running {
                ItemsView(sections: days.wrappedValue.map { day in
                    ItemsSection([day + " note"]) { Text($0) }.id(day).header { Text(day) }
                })
                .width(300).height(400)
            }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        func texts(in view: NSView) -> [String] {
            ((view as? AppKitTextView)?.stringValue).map { [$0] } ?? view.subviews.flatMap(texts)
        }
        func headers() -> [String] {
            let headers = items.collection.visibleSupplementaryViews(ofKind: AppKitItemsLayout.header)
            return headers.sorted { $0.frame.minY < $1.frame.minY }.map { texts(in: $0).joined() }
        }
        func settle(until done: () -> Bool) {
            for _ in 0..<100 {
                guard !done() else { break }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
                host.runtime.pump.turn()
                host.windowsForTesting.first?.window?.layoutIfNeeded()
            }
        }
        settle { headers() == ["Yesterday"] }

        days.wrappedValue = ["Today", "Yesterday"]
        settle { headers() == ["Today", "Yesterday"] }

        XCTAssertEqual(headers(), ["Today", "Yesterday"])
    }

    /// The list's own header stands throughout a change of its items that moves every row: AppKit takes its own
    /// boundary views down while it animates a change, and a section's stand.
    @MainActor
    func testTheListsHeaderStandsWhileItsRowsMove() throws {
        let numbers = State(wrappedValue: Array(0..<1_000))
        let host = autoreleasepool {
            AppKitRuntime.running {
                ItemsView(numbers.wrappedValue) { Text("Row \($0)").padding(10) }
                    .header { Text("Rows").padding(8) }
                    .width(300).height(500)
            }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        func header() -> AppKitItemSupplement? {
            items.collection.visibleSupplementaryViews(ofKind: AppKitItemsLayout.listHeader).first as? AppKitItemSupplement
        }
        func step() {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
        }
        for _ in 0..<100 {
            guard header()?.holder.shown == nil || items.collection.visibleItems().count < 5 else { break }
            step()
        }
        XCTAssertNotNil(header()?.holder.shown, "the header stands at rest")

        numbers.wrappedValue = [999] + Array(0..<999)
        var gone: [Int] = []
        for index in 0..<40 {
            step()
            if header().map({ $0.holder.shown == nil || $0.isHidden }) ?? true { gone.append(index) }
        }

        XCTAssertEqual(gone, [], "the steps the header was gone in")
    }

    /// A header the list gains stands above its rows, and one it loses leaves.
    @MainActor
    func testAHeaderTheListGainsStandsAndOneItLosesLeaves() throws {
        let headed = State(wrappedValue: false)
        let host = autoreleasepool {
            AppKitRuntime.running {
                let list = ItemsView(0..<3) { Text("Row \($0)") }
                (headed.wrappedValue ? list.header { Text("Rows") } : list).width(300).height(400)
            }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        func texts(in view: NSView) -> [String] {
            ((view as? AppKitTextView)?.stringValue).map { [$0] } ?? view.subviews.flatMap(texts)
        }
        func shown() -> [String] {
            let headers = items.collection.visibleSupplementaryViews(ofKind: AppKitItemsLayout.listHeader)
            let rows = items.collection.visibleItems().map(\.view)
            return (headers + rows).filter { !$0.isHidden }.sorted { $0.frame.minY < $1.frame.minY }
                .map { texts(in: $0).joined() }
        }
        func settle(until done: () -> Bool) {
            for _ in 0..<100 {
                guard !done() else { break }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
                host.runtime.pump.turn()
                host.windowsForTesting.first?.window?.layoutIfNeeded()
            }
        }
        settle { shown() == ["Row 0", "Row 1", "Row 2"] }

        headed.wrappedValue = true
        settle { shown() == ["Rows", "Row 0", "Row 1", "Row 2"] }
        XCTAssertEqual(shown(), ["Rows", "Row 0", "Row 1", "Row 2"])
        XCTAssertTrue(host.nativeViews(AppKitItemsView.self).first === items, "the same list gains the header")

        headed.wrappedValue = false
        settle { shown() == ["Row 0", "Row 1", "Row 2"] }
        XCTAssertEqual(shown(), ["Row 0", "Row 1", "Row 2"])
    }

    /// Every row moved one place down travels from where it stood to where the next one stood, never past it: the
    /// entry the change brings to the top is measured as the change is laid out, not once it ends.
    @MainActor
    func testRowsMovedOnePlaceDownTravelStraightToTheirPlace() throws {
        let numbers = State(wrappedValue: Array(0..<1_000))
        let host = autoreleasepool {
            AppKitRuntime.running {
                ItemsView(numbers.wrappedValue) { Text("Row \($0)").padding(10) }.width(300).height(500)
            }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        func drawn() -> [String: CGFloat] {
            Dictionary(uniqueKeysWithValues: items.collection.visibleItems().compactMap { item in
                guard let cell = item as? AppKitItemCell, let identity = cell.holder.identity else { return nil }
                return (identity, cell.view.layer?.presentation()?.frame.minY ?? cell.view.frame.minY)
            })
        }
        func step() {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
        }
        for _ in 0..<100 {
            let holders = items.collection.visibleItems().compactMap { $0 as? AppKitItemCell }
            guard holders.count < 5 || holders.contains(where: { $0.holder.shown == nil }) else { break }
            step()
        }
        let ids = Array(items.holders.entries.sections.flatMap(\.items).prefix(6))
        XCTAssertEqual(ids.count, 6)
        guard ids.count == 6 else { return }
        let firstRows = Set(ids)
        let stood = drawn().filter { firstRows.contains($0.key) }

        numbers.wrappedValue = [999] + Array(0..<999)
        var astray: [String] = []
        for index in 0..<40 {
            step()
            let now = drawn()
            for row in 0..<5 {
                guard let at = now[ids[row]], let from = stood[ids[row]], let to = stood[ids[row + 1]] else { continue }
                if at < from - 0.5 || at > to + 0.5 { astray.append("step \(index): row \(row) at \(at), not within \(from)...\(to)") }
            }
        }
        for _ in 0..<100 {
            guard drawn()[ids[0]] != stood[ids[1]] else { break }
            step()
        }

        XCTAssertEqual(astray, [])
        XCTAssertEqual(drawn()[ids[0]], stood[ids[1]], "row 0 ends where row 1 stood")
    }

    /// The list's collection once AppKit shows its cells.
    private func collection(of host: AppKitRuntime) throws -> NSCollectionView {
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        for _ in 0..<100 {
            guard items.collection.visibleItems().isEmpty else { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
        }
        return items.collection
    }

    /// A click on the item at `place` - the `count`th of its run - pressed and let go at its middle, `held` held.
    private func click(
        _ place: Int, count: Int, held: NSEvent.ModifierFlags = [], in collection: NSCollectionView
    ) throws {
        let cell = try XCTUnwrap(collection.item(at: IndexPath(item: place, section: 0))?.view)
        let window = try XCTUnwrap(collection.window)
        let point = cell.convert(NSPoint(x: cell.bounds.midX, y: cell.bounds.midY), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: held, timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: count,
                pressure: type == .leftMouseDown ? 1 : 0))
            if type == .leftMouseDown { collection.mouseDown(with: event) } else { collection.mouseUp(with: event) }
        }
    }

    /// A click with ⌘ held on the item a list selecting one holds selected takes it away, and opens nothing.
    /// Design: docs/design/platforms/appkit/items.md#a-click-and-a-key
    func testAClickTakingTheItemAwayOpensNothing() throws {
        Opened.items = []
        let host = autoreleasepool { AppKitRuntime.running { OpeningOnePage() } }
        defer { host.finish() }
        let collection = try collection(of: host)

        try click(1, count: 1, held: .command, in: collection)
        host.runtime.pump.turn()
        XCTAssertEqual(collection.selectionIndexPaths, [], "⌘ took the item away")
        XCTAssertEqual(Opened.items, [], "and the click opened nothing")
    }

    /// Return pressed alone on `collection`, as a keyboard sends it.
    private func pressReturn(on collection: NSCollectionView) throws {
        let window = try XCTUnwrap(collection.window)
        collection.keyDown(with: try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
            isARepeat: false, keyCode: 36)))
    }

    /// A click opens the item it leaves selected - selected as its opening is heard - and the second click of a
    /// double-click opens it no more.
    /// Design: docs/design/platforms/appkit/items.md#a-click-and-a-key
    func testAClickOpensTheItemItLeavesSelectedOnce() throws {
        Opened.items = []
        Opened.selectedAsOpened = []
        let host = autoreleasepool { AppKitRuntime.running { OpeningOnePage() } }
        defer { host.finish() }
        let collection = try collection(of: host)

        try click(2, count: 1, in: collection)
        host.runtime.pump.turn()
        XCTAssertEqual(Opened.items, [2], "one click opens the item")
        XCTAssertEqual(Opened.selectedAsOpened, ["2"], "standing selected as it opens")
        try click(2, count: 2, in: collection)
        host.runtime.pump.turn()
        XCTAssertEqual(Opened.items, [2], "the second click of a double-click")
    }

    /// Return opens the selected item of a list selecting one; in a list selecting many neither Return nor a click
    /// opens anything.
    /// Design: docs/design/platforms/appkit/items.md#a-click-and-a-key
    func testReturnOpensTheSelectedItemOfAListSelectingOneAlone() throws {
        Opened.items = []
        let one = autoreleasepool { AppKitRuntime.running { OpeningOnePage() } }
        let single = try collection(of: one)
        try pressReturn(on: single)
        one.runtime.pump.turn()
        XCTAssertEqual(Opened.items, [1], "the selected item of a list selecting one")
        one.finish()

        Opened.items = []
        let many = autoreleasepool { AppKitRuntime.running { OpeningManyPage() } }
        defer { many.finish() }
        let multiple = try collection(of: many)
        try pressReturn(on: multiple)
        try click(2, count: 1, in: multiple)
        many.runtime.pump.turn()
        XCTAssertEqual(Opened.items, [], "a list selecting many opens nothing")
    }

    /// A HIDDEN ITEM'S CELL ASKS FOR NO OTHER SIZE THAN IT STANDS AT: no cell stands at none, so its entry's nought is the
    /// least a cell takes. One that asked would have the list measure it in every pass, and never rest.
    func testAHiddenItemsCellStandsAtTheSizeItAsksFor() throws {
        for across in [false, true] {
            let shown = State(wrappedValue: true)
            let host = autoreleasepool {
                AppKitRuntime.running(reducesMotion: true) {
                    ItemsView(0..<3) { each in
                        Text("Row \(each)").width(40).height(40).isVisible(each != 1 || shown.wrappedValue)
                    }
                    .layout(across ? .row() : .list()).width(300).height(400)
                }
            }
            defer { host.finish() }
            let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
            func cell() -> AppKitItemCell? { items.collection.item(at: IndexPath(item: 1, section: 0)) as? AppKitItemCell }
            func extent() -> CGFloat? { cell().map { across ? $0.view.frame.width : $0.view.frame.height } }
            func settle(until done: () -> Bool) {
                for _ in 0..<100 {
                    guard !done() else { break }
                    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
                    host.runtime.pump.turn()
                    host.windowsForTesting.first?.window?.layoutIfNeeded()
                }
            }
            settle { extent() == 40 }
            XCTAssertEqual(extent(), 40, "as made, across \(across)")

            shown.wrappedValue = false
            settle { (extent() ?? 40) < 2 }
            let hidden = try XCTUnwrap(cell())
            XCTAssertLessThan(extent() ?? 40, 2, "folded, across \(across)")
            XCTAssertFalse(hidden.holder.asksAnotherSize(than: hidden.view.frame.size), "at the size it asks for, across \(across)")
        }
    }

    /// A NOTCH OF A MOUSE'S WHEEL IS THE USER'S: no live scroll brackets it, and AppKit says the move alone.
    @MainActor
    func testARecordAtTheEndTakesNoNotchOfAMousesWheelBack() throws {
        let data = State(wrappedValue: Array(0..<120))
        let host = AppKitRuntime.running(reducesMotion: true) {
            ItemsView(data.wrappedValue) { Text("Record \($0)").height(44) }.height(240).width(300)
                .preservesScrollPosition(true)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        let scroller = try XCTUnwrap(items.collection.enclosingScrollView)
        func step() {
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
            host.displayFrameForTesting()
        }
        for _ in 0..<20 { step() }
        items.scrollForTesting(to: Point(x: 0, y: 440))
        for _ in 0..<20 { step() }

        data.wrappedValue.append(120)
        host.runtime.pump.turn()
        let clip = scroller.contentView
        let before = clip.bounds.minY
        clip.scroll(to: NSPoint(x: 0, y: before + 17))
        scroller.reflectScrolledClipView(clip)
        NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: scroller)
        for _ in 0..<5 { step() }
        XCTAssertEqual(clip.bounds.minY, before + 17, accuracy: 1, "the record took the wheel's notch back")
    }

    /// A HAND THAT MOVES THE LIST ON TAKES IT from a row on its way back, within one live scroll too.
    func testALiveMoveAfterAPrependCancelsThePendingReturn() throws {
        let data = State(wrappedValue: Array(0..<120))
        let host = AppKitRuntime.running(reducesMotion: true) {
            ItemsView(data.wrappedValue) { Text("Record \($0)").height(44) }
                .height(240).width(300)
                .preservesScrollPosition(true)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        let scroller = try XCTUnwrap(items.collection.enclosingScrollView)
        func step() {
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.layoutIfNeeded()
            host.displayFrameForTesting()
        }
        for _ in 0..<20 { step() }
        let read = try XCTUnwrap(items.holders.identities.first)
        XCTAssertTrue(items.holders.isVisible(read))
        host.runtime.tree.reportFrameSets()

        let center = NotificationCenter.default
        center.post(name: NSScrollView.willStartLiveScrollNotification,
                    object: scroller)
        defer {
            center.post(name: NSScrollView.didEndLiveScrollNotification,
                        object: scroller)
        }

        data.wrappedValue.insert(-1, at: 0)
        host.runtime.pump.turn()

        var brought: [String] = []
        items.holders.bringItem = { brought.append($0) }

        let clip = scroller.contentView
        clip.scroll(to: NSPoint(x: 0, y: 880))
        scroller.reflectScrolledClipView(clip)
        center.post(name: NSScrollView.didLiveScrollNotification,
                    object: scroller)
        XCTAssertFalse(items.holders.isVisible(read))

        host.runtime.tree.reportFrameSets()
        XCTAssertEqual(brought, [],
                       "the live scroll was sent back to the row it left")
    }
}
#endif
