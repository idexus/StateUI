// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class RowTests: XCTestCase {
    func testResizeKeepsIdentityAndExpectationNamesItsStep() async throws {
        var layout = TestLayout(size: Size(width: 320, height: 640))
        layout.measure("name") { _ in TestMeasure(size: Size(width: 112, height: 32)) }
        let window = try await TestWindow(configuration: .init(layout: layout)) {
            VStack { Text("Ada").accessibilityIdentifier("name") }.accessibilityIdentifier("card")
        }
        let name = try window.element("card").element("name")
        let generation = try name.presentation().generation
        try name.expect(TextElementContract.text, "Ada")
        XCTAssertThrowsError(try name.expect(TextElementContract.text, "Eva")) { error in
            for part in ["Step 2", "card", "name", "text", "Ada", "Eva"] {
                XCTAssertTrue(String(describing: error).contains(part))
            }
        }
        try await window.resize(to: Size(width: 640, height: 320))
        XCTAssertEqual(try name.presentation().generation, generation)
        XCTAssertEqual(try name.frame().height, 32)
        try await window.close()
    }

    func testScrollChangesTheSetOfMountedRows() async throws {
        let list = Control<ItemsView<Int>>()
        let window = try await TestWindow {
            VStack {
                ItemsView(Array(0..<50000)) { i in Text("Item \(i)").accessibilityIdentifier("item.\(i)") }
                    .height(120).control(list)
                Button("End", policy: .ignoreWhileRunning) { try await list.scroll(to: 49999) }.accessibilityIdentifier("end")
            }
        }
        XCTAssertEqual(try window.count("item.0"), 1)
        XCTAssertEqual(try window.count("item.49999"), 0)
        try await window.element("end").perform(.activate)
        XCTAssertEqual(try window.count("item.49999"), 1)
        XCTAssertEqual(try window.count("item.0"), 0)
        try await window.close()
    }

    /// A list with entries its parent gave no height says so once the page settles; an empty one does not, nor one
    /// its author folded to nought on purpose.
    func testAListItsParentGaveNoHeightReportsOnceAfterSettling() async throws {
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 321, height: 640)))) {
            VStack {
                VStack { ItemsView([1]) { _ in Text("One") } }.height(0)
                VStack { ItemsView([Int]()) { _ in Text("Empty") } }.height(0)
                ItemsView([2]) { _ in Text("Folded") }.height(0)
            }
        }
        try await window.flush()
        XCTAssertEqual(window.complaints.filter { $0.code == .emptyViewport }.count, 1)
        try window.expectComplaint(.emptyViewport)
        try await window.close()
    }

    /// R22 trial: a handler that awaits the scroll to a record and asks its field for the keyboard at once - no turn
    /// between - finds the field: the awaited scroll returns once the record's row stands. A sort between the request
    /// and the arrival moves the record, never the request: the field focused is the record's, by identity.
    func testAFieldTakesFocusTheMomentItsRecordsScrollReturns() async throws {
        let list = Control<ItemsView<Int>>()
        let fields = [49_999: Control<TextField>(), 0: Control<TextField>()]
        let words = State(wrappedValue: "")
        let ids = State(wrappedValue: Array(0..<50_000))
        let seen = Heard()
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                ItemsView(ids.wrappedValue) { id in
                    if let field = fields[id] {
                        TextField(words.projectedValue).control(field).accessibilityIdentifier("email.\(id)")
                    } else { Text("Item \(id)") }
                }.height(120).control(list)
                Button("Go", policy: .ignoreWhileRunning) {
                    try await list.scroll(to: 49_999)
                    seen.values.append(try await fields[49_999]!.focus() ? "focused" : "refused")
                }
                .accessibilityIdentifier("go")
                Button("Sort") { ids.wrappedValue.reverse() }.accessibilityIdentifier("sort")
            }
        }
        try await window.element("go").perform(.activate)
        XCTAssertEqual(seen.values, ["focused"], "the field stood as the scroll returned")
        XCTAssertTrue(try window.element("email.49999").hasFocus(), "the record's own field")

        try await window.element("sort").perform(.activate)
        try await window.element("go").perform(.activate)
        XCTAssertEqual(seen.values, ["focused", "focused"], "sorted, the request follows the record")
        XCTAssertTrue(try window.element("email.49999").hasFocus(), "by identity, not by index")
        try await window.close()
    }

    func testTheLastFieldTakesFocusOnlyAfterItsRecordArrives() async throws {
        let list = Control<ItemsView<Int>>()
        let field = Control<TextField>()
        let word = State(wrappedValue: "")
        let ids = State(wrappedValue: Array(0..<50_000))
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                ItemsView(ids.wrappedValue) { id in
                    if id == 49_999 {
                        TextField(word.projectedValue).control(field).accessibilityIdentifier("email.49999")
                    } else { Text("Item \(id)") }
                }.height(120).control(list)
                Button("End", policy: .ignoreWhileRunning) { try await list.scroll(to: 49_999) }
                    .accessibilityIdentifier("end")
                Button("Focus", policy: .ignoreWhileRunning) { _ = try await field.focus() }
                    .accessibilityIdentifier("focus")
            }
        }
        XCTAssertEqual(try window.count("email.49999"), 0)
        try await window.element("end").perform(.activate)
        let email = try window.element("email.49999")
        try await window.element("focus").perform(.activate)
        XCTAssertTrue(try email.hasFocus())
        try await email.perform(.type("Ada"))
        XCTAssertEqual(word.wrappedValue, "Ada")
        ids.wrappedValue.removeLast()
        try await window.flush()
        XCTAssertThrowsError(try email.value(TextElementContract.text))
        try await window.close()
    }

    func testVisibleIDsExcludeBuffersAndAnchorSurvivesPrependingAndRemoval() async throws {
        let ids = State(wrappedValue: Array(50..<100))
        var reports: [[Int]] = []
        let layout = TestLayout(size: Size(width: 180, height: 88))
        let window = try await TestWindow(configuration: .init(layout: layout)) {
            ItemsView(ids.wrappedValue) { id in
                Text("Record \(id)").height(44)
            }.onVisibleItemsChanged { reports.append($0) }.preservesScrollPosition(true)
        }
        XCTAssertEqual(reports.last, [50, 51])
        let recorded = reports.count
        ids.wrappedValue = Array(0..<100)
        try await window.flush()
        XCTAssertEqual(reports.last, [50, 51])
        XCTAssertEqual(reports.count, recorded)
        ids.wrappedValue.remove(at: 50)
        try await window.flush()
        XCTAssertEqual(reports.last, [51, 52])
        ids.wrappedValue = []
        try await window.flush()
        XCTAssertEqual(reports.last, [])
        try await window.close()
    }

    /// Rows stand at the height they are given, a row of 60 filling 60: two fill 120, the third is out of view.
    func testRowsStandAtTheHeightTheyAreGiven() async throws {
        var shown: [Int] = []
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 320, height: 120)))) {
            ItemsView(Array(0..<10)) { id in Text("Record \(id)").height(60).accessibilityIdentifier("row.\(id)") }
                .onVisibleItemsChanged { shown = $0 }
        }
        XCTAssertEqual(shown, [0, 1])
        XCTAssertEqual(try window.element("row.1").frame(), Rect(x: 0, y: 60, width: 320, height: 60))
        try await window.close()
    }

    /// Rows a test measures stand at their measure, the rows after them at the room the measured ones took.
    func testRowsStandAtTheMeasureTheTestGives() async throws {
        var layout = TestLayout(size: Size(width: 320, height: 150))
        for id in 0..<3 {
            layout.measure("row.\(id)") { _ in TestMeasure(size: Size(width: 320, height: 50)) }
        }
        var shown: [Int] = []
        let window = try await TestWindow(configuration: .init(layout: layout)) {
            ItemsView(Array(0..<3)) { id in Text("Record \(id)").accessibilityIdentifier("row.\(id)") }
                .onVisibleItemsChanged { shown = $0 }
        }
        XCTAssertEqual(shown, [0, 1, 2])
        XCTAssertEqual(try window.element("row.2").frame().height, 50)
        try await window.close()
    }

    /// A row nothing measures stands at the host layer's estimate, so a list of many shows a few, never all; and a
    /// frame read in it says what is missing rather than an invented size.
    func testARowNothingMeasuresStandsAtTheEstimateAndSaysSo() async throws {
        var shown: [Int] = []
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 320, height: 120)))) {
            ItemsView(Array(0..<50_000)) { id in
                VStack { Text("Record \(id)").accessibilityIdentifier("words.\(id)") }.accessibilityIdentifier("row.\(id)")
            }
            .onVisibleItemsChanged { shown = $0 }
        }
        XCTAssertEqual(shown, [0, 1, 2], "120 at the estimate of 44 a row")
        for id in ["row.0", "words.0"] {
            XCTAssertThrowsError(try window.element(id).frame()) { error in
                XCTAssertTrue(String(describing: error).contains("measure"), "\(error)")
            }
        }
        try await window.close()
    }

    /// Rows of different heights each stand at their own, one after another, and so do rows a larger room reveals -
    /// those built near the view before, measured once they show.
    func testRowsOfDifferentHeightsStandAtTheirOwnAsTheRoomGrows() async throws {
        var shown: [Int] = []
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 320, height: 100)))) {
            ItemsView(Array(0..<20)) { id in
                Text("Record \(id)").height(id.isMultiple(of: 2) ? 30 : 60).accessibilityIdentifier("row.\(id)")
            }
            .onVisibleItemsChanged { shown = $0 }
        }
        XCTAssertEqual(shown, [0, 1, 2], "30, 60, 30 fill 100")
        XCTAssertEqual(try window.element("row.1").frame(), Rect(x: 0, y: 30, width: 320, height: 60))
        try await window.resize(to: Size(width: 320, height: 200))
        XCTAssertEqual(shown, [0, 1, 2, 3, 4], "30, 60, 30, 60, 30 fill 200")
        XCTAssertEqual(try window.element("row.3").frame(), Rect(x: 0, y: 120, width: 320, height: 60))
        XCTAssertEqual(try window.element("row.4").frame(), Rect(x: 0, y: 180, width: 320, height: 30))
        try await window.close()
    }

    /// A row that stays as the window shrinks keeps its view and stands at its place, the rows past the new end gone.
    func testARowThatStaysKeepsItsViewAsTheListShrinks() async throws {
        var shown: [Int] = []
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 320, height: 160)))) {
            ItemsView(Array(0..<10)) { id in Text("Record \(id)").height(40).accessibilityIdentifier("row.\(id)") }
                .onVisibleItemsChanged { shown = $0 }
        }
        XCTAssertEqual(shown, [0, 1, 2, 3])
        let generation = try window.element("row.1").presentation().generation
        try await window.resize(to: Size(width: 320, height: 80))
        XCTAssertEqual(shown, [0, 1])
        XCTAssertEqual(try window.element("row.1").presentation().generation, generation)
        XCTAssertEqual(try window.element("row.1").frame(), Rect(x: 0, y: 40, width: 320, height: 40))
        try await window.close()
    }

    /// A cell given another row after a jump shows that row's record, and back again the first row's: a reused cell
    /// keeps nothing of the row it showed.
    func testACellReusedAfterAJumpShowsItsNewRecord() async throws {
        let list = Control<ItemsView<Int>>()
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 320, height: 120)))) {
            VStack {
                ItemsView(Array(0..<50_000)) { id in Text("Record \(id)").height(40).accessibilityIdentifier("row.\(id)") }
                    .control(list).height(120)
                Button("End", policy: .ignoreWhileRunning) { try await list.scroll(to: 49_999) }.accessibilityIdentifier("end")
                Button("Start", policy: .ignoreWhileRunning) { try await list.scroll(to: 0) }.accessibilityIdentifier("start")
            }
        }
        try await window.element("end").perform(.activate)
        try window.element("row.49999").expect(TextElementContract.text, "Record 49999")
        XCTAssertEqual(try window.count("row.0"), 0)
        try await window.element("start").perform(.activate)
        try window.element("row.0").expect(TextElementContract.text, "Record 0")
        XCTAssertEqual(try window.count("row.49999"), 0)
        try await window.close()
    }

    func testVisibleRow() async throws {
        let done = State(wrappedValue: false)
        let window = try await TestWindow(motionLaw: .none) {
            ItemsView([1]) { id in
                Toggle("Done", isOn: done.projectedValue)
                    .accessibilityIdentifier("todo.\(id)")
            }
            .height(240)
            .accessibilityIdentifier("list")
        }
        _ = try window.element("list")
        try await window.element("todo.1").perform(.toggle)
        XCTAssertTrue(done.wrappedValue)
        try await window.close()
    }

    /// A list's spacing stands between its rows and a grid's columns side by side, as the host layer sets them out:
    /// which items are visible and where each stands follow.
    func testSpacingAndAGridsColumnsSetWhereItemsStand() async throws {
        let configuration = TestConfiguration(layout: TestLayout(size: Size(width: 210, height: 90)))
        for grid in [false, true] {
            var visible: [Int] = []
            let window = try await TestWindow(configuration: configuration, motionLaw: .none) {
                ItemsView(0..<30) { id in Text("Item \(id)").height(40).accessibilityIdentifier("item.\(id)") }
                    .layout(grid ? .grid(minimumItemWidth: 100, spacing: 10) : .list(spacing: 10))
                    .onVisibleItemsChanged { visible = $0 }
            }
            let first = try window.element("item.0").frame()
            let next = try window.element("item.1").frame()
            XCTAssertEqual(next.y - first.y, grid ? 0 : 50, grid ? "side by side" : "the spacing between rows")
            XCTAssertEqual(next.x - first.x, grid ? 110 : 0, grid ? "a column and the spacing along" : "one column")
            XCTAssertEqual(visible, grid ? [0, 1, 2, 3] : [0, 1])
            try await window.close()
        }
    }

    /// A row its cell gave up stands nowhere, though the list keeps it built near the view: its frame is no visible
    /// target, and the row the cell shows now stands in its place.
    func testARowItsCellGaveUpStandsNowhere() async throws {
        let selection = State<Int?>(wrappedValue: 1)
        var visible: [Int] = []
        var frames: FrameSet<Int>?
        let configuration = TestConfiguration(layout: TestLayout(size: Size(width: 200, height: 80)))
        let window = try await TestWindow(configuration: configuration, motionLaw: .none) {
            ZStack {
                ItemsView(0..<50) { id in
                    Text("Item \(id)").height(40).frameKey(id).accessibilityIdentifier("row.\(id)")
                }.selection(selection.projectedValue).onVisibleItemsChanged { visible = $0 }
                    .accessibilityIdentifier("list")
            }.onFramesChanged(for: Int.self) { frames = $0 }
        }
        XCTAssertEqual(visible, [0, 1])
        XCTAssertNotNil(frames?.visible(0))

        try await window.element("list").perform(.focus)
        try await window.perform(KeyPress(.downArrow))

        XCTAssertEqual(selection.wrappedValue, 2)
        XCTAssertTrue(visible.contains(2))
        XCTAssertFalse(visible.contains(0))
        XCTAssertNotNil(frames?.visible(2))
        XCTAssertNil(frames?.visible(0), "the row given up is no visible target")
        try await window.close()
    }

    /// A grid's header stands across its columns and its row as tall as its tallest item; a row of items keeps its
    /// spacing along it.
    func testAGridsHeaderSpansItsColumnsAndARowIsItsTallestItem() async throws {
        let configuration = TestConfiguration(layout: TestLayout(size: Size(width: 210, height: 300)))
        let grid = try await TestWindow(configuration: configuration, motionLaw: .none) {
            ItemsView(sections: [
                ItemsSection(0..<4) { id in
                    Text("Item \(id)").height(id == 1 ? 60 : 40).accessibilityIdentifier("item.\(id)")
                }.header { Text("Head").height(20).accessibilityIdentifier("head") },
            ]).layout(.grid(minimumItemWidth: 100, spacing: 10))
        }
        let head = try grid.element("head").frame()
        XCTAssertEqual(head.width, 210, "the header spans the columns")
        XCTAssertEqual(try grid.element("item.0").frame().y - head.y, 20, "the first row stands under the header")
        XCTAssertEqual(try grid.element("item.2").frame().y - head.y, 20 + 60 + 10, "the row is its tallest item tall")
        try await grid.close()

        let row = try await TestWindow(configuration: configuration, motionLaw: .none) {
            ItemsView(0..<4) { id in Text("Item \(id)").width(50).accessibilityIdentifier("item.\(id)") }
                .layout(.row(spacing: 8))
        }
        XCTAssertEqual(try row.element("item.1").frame().x - row.element("item.0").frame().x, 58, "spacing along the row")
        try await row.close()
    }

    /// The start stands an item first, the center in the middle, and nearest moves the least that shows it whole.
    func testEachAlignmentStandsItsItem() async throws {
        let list = Control<ItemsView<Int>>()
        var visible: [Int] = []
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            VStack {
                ItemsView(0..<100) { id in Text("Item \(id)").height(40) }
                    .height(120).control(list).onVisibleItemsChanged { visible = $0 }
                Button("Start", policy: .ignoreWhileRunning) { try await list.scroll(to: 10, alignment: .start) }
                    .accessibilityIdentifier("start")
                Button("Center", policy: .ignoreWhileRunning) { try await list.scroll(to: 20, alignment: .center) }
                    .accessibilityIdentifier("center")
                Button("Near", policy: .ignoreWhileRunning) { try await list.scroll(to: 30) }
                    .accessibilityIdentifier("near")
            }
        }
        try await window.element("start").perform(.activate)
        XCTAssertEqual(visible, [10, 11, 12], "the item first")
        try await window.element("center").perform(.activate)
        XCTAssertEqual(visible, [19, 20, 21], "the item in the middle")
        try await window.element("near").perform(.activate)
        XCTAssertEqual(visible, [28, 29, 30], "the least move that shows it whole: it stands last")
        try await window.close()
    }

    /// A scroll on either axis waits for a visible viewport and resumes when the list opens.
    func testAScrollWaitsForRoomAcrossTheList() async throws {
        for horizontal in [false, true] {
            let list = Control<ItemsView<Int>>()
            let cross = State(wrappedValue: 0.0)
            var seen: [Int] = []
            var began = false, returned = false
            let layout = TestLayout(size: Size(width: 200, height: 200))
            let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
                VStack {
                    ItemsView(0..<30) { id in
                        Text("Row \(id)").width(40).height(40)
                    }.layout(horizontal ? .row(spacing: 0) : .list(spacing: 0))
                        .width(horizontal ? 100 : cross.wrappedValue).height(horizontal ? cross.wrappedValue : 100)
                        .control(list).onVisibleItemsChanged { seen = $0 }.accessibilityIdentifier("list")
                    Button("Go", policy: .ignoreWhileRunning) {
                        began = true
                        try await list.scroll(to: 19, alignment: .nearest)
                        returned = true
                    }.accessibilityIdentifier("go")
                }
            }
            try window.element("go").send(.activate)
            try await window.flush()
            let frame = try window.element("list").frame()
            XCTAssertEqual(horizontal ? frame.height : frame.width, 0)
            XCTAssertTrue(began)
            XCTAssertTrue(seen.isEmpty)
            XCTAssertFalse(returned, "scroll completed with zero cross extent, horizontal \(horizontal)")
            cross.wrappedValue = 100
            try await window.flush()
            XCTAssertTrue(seen.contains(19))
            XCTAssertTrue(returned)
            try await window.close()
        }
    }

    /// A stack gives a hidden child no place even when the child requests a size.
    func testAnUnplacedListWaitsForItsFrame() async throws {
        for horizontal in [false, true] {
            let list = Control<ItemsView<Int>>()
            let shown = State(wrappedValue: false)
            var seen: [Int] = []
            var began = false, returned = false
            let layout = TestLayout(size: Size(width: 200, height: 200))
            let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
                VStack {
                    ItemsView(0..<30) { id in
                        Text("Row \(id)").width(40).height(40).accessibilityIdentifier("item.\(id)")
                    }.layout(horizontal ? .row(spacing: 0) : .list(spacing: 0))
                        .width(100).height(100).isVisible(shown.wrappedValue)
                        .control(list).onVisibleItemsChanged { seen = $0 }.accessibilityIdentifier("list")
                    Button("Go", policy: .ignoreWhileRunning) {
                        began = true
                        try await list.scroll(to: 19, alignment: .nearest)
                        returned = true
                    }.accessibilityIdentifier("go")
                }
            }
            try window.element("go").send(.activate)
            try await window.flush()
            XCTAssertTrue(began)
            XCTAssertEqual(try window.count("list"), 1)
            XCTAssertThrowsError(try window.element("list").frame())
            XCTAssertTrue(seen.isEmpty)
            XCTAssertFalse(returned, "scroll returned without a list frame, horizontal \(horizontal)")
            shown.wrappedValue = true
            try await window.flush()
            XCTAssertTrue(returned)
            XCTAssertTrue(seen.contains(19))
            XCTAssertNoThrow(try window.element("item.19").frame())
            try await window.close()
        }
    }

    /// Losing a frame releases the cells but preserves the first row's offset for a pending nearest scroll.
    func testAnUnplacedListKeepsAPartialRowAcrossAPrepend() async throws {
        let list = Control<ItemsView<Int>>()
        let shown = State(true)
        let ids = State(Array(50..<100))
        let layout = TestLayout(size: Size(width: 200, height: 200))
        var returned = false
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            VStack {
                ItemsView(ids.wrappedValue) { id in
                    Text("Row \(id)").height(40).accessibilityIdentifier("item.\(id)")
                }.layout(.list(spacing: 0)).width(100).height(90).isVisible(shown.wrappedValue)
                    .control(list).accessibilityIdentifier("list")
                Button("End", policy: .ignoreWhileRunning) { try await list.scroll(to: 52, alignment: .end) }
                    .accessibilityIdentifier("end")
                Button("Near", policy: .ignoreWhileRunning) {
                    try await list.scroll(to: 51, alignment: .nearest)
                    returned = true
                }.accessibilityIdentifier("near")
            }
        }
        try await window.element("end").perform(.activate)
        func offset() throws -> Double {
            try window.element("item.50").frame().y - window.element("list").frame().y
        }
        XCTAssertEqual(try offset(), -30, accuracy: 0.001)
        shown.wrappedValue = false
        try await window.flush()
        try window.element("near").send(.activate)
        try await window.flush()
        ids.wrappedValue = Array(0..<100)
        try await window.flush()
        XCTAssertFalse(returned)
        shown.wrappedValue = true
        try await window.flush()
        XCTAssertTrue(returned)
        XCTAssertEqual(try offset(), -30, accuracy: 0.001)
        try await window.close()
    }

    /// A nearest scroll preserves the original first row across a prepend while folded.
    func testAnAnchorSurvivesAChangeWhileFolded() async throws {
        let list = Control<ItemsView<Int>>()
        let width = State(wrappedValue: 100.0)
        let ids = State(wrappedValue: Array(50..<100))
        var seen: [Int] = []
        var returned = false
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            VStack {
                ItemsView(ids.wrappedValue) { id in Text("Row \(id)").height(40) }
                    .layout(.list(spacing: 0)).width(width.wrappedValue).height(80)
                    .control(list).onVisibleItemsChanged { seen = $0 }.accessibilityIdentifier("list")
                Button("Go", policy: .ignoreWhileRunning) {
                    try await list.scroll(to: 50, alignment: .nearest)
                    returned = true
                }.accessibilityIdentifier("go")
            }
        }
        XCTAssertEqual(seen, [50, 51])
        width.wrappedValue = 0
        try await window.flush()
        XCTAssertEqual(try window.element("list").frame().width, 0)
        try window.element("go").send(.activate)
        try await window.flush()
        XCTAssertFalse(returned)
        ids.wrappedValue = Array(0..<100)
        try await window.flush()
        XCTAssertFalse(returned)
        width.wrappedValue = 100
        try await window.flush()
        XCTAssertTrue(returned)
        XCTAssertEqual(seen, [50, 51])
        try await window.close()
    }

    /// Removing a folded list cancels the call even when the target had a cell before it folded.
    func testAFoldedListCancelsItsPendingScrollOnRemoval() async throws {
        let list = Control<ItemsView<Int>>()
        let width = State(wrappedValue: 100.0)
        let shown = State(wrappedValue: true)
        let ended = Heard()
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            VStack {
                if shown.wrappedValue {
                    ItemsView(0..<30) { id in Text("Row \(id)").height(40) }
                        .width(width.wrappedValue).height(100).control(list)
                }
                Button("Go", policy: .ignoreWhileRunning) {
                    ended.values.append("began")
                    do {
                        try await list.scroll(to: 1)
                        ended.values.append("stood")
                    } catch is CancellationError {
                        ended.values.append("cancelled")
                    }
                }.accessibilityIdentifier("go")
            }
        }
        width.wrappedValue = 0
        try await window.flush()
        try window.element("go").send(.activate)
        try await window.flush()
        XCTAssertEqual(ended.values, ["began"])
        shown.wrappedValue = false
        try await window.flush()
        XCTAssertEqual(ended.values, ["began", "cancelled"])
        try await window.close()
    }

    /// A scroll to an item a list with no room can never show waits without holding the window up, and ends
    /// cancelled as the list leaves.
    func testAScrollThatCannotStandEndsCancelledWithItsList() async throws {
        let list = Control<ItemsView<Int>>()
        let ended = Heard()
        let window = try await TestWindow(
            configuration: .init(layout: TestLayout(size: Size(width: 200, height: 200))), motionLaw: .none
        ) {
            VStack {
                ItemsView(0..<100) { id in Text("Item \(id)").height(40) }.height(0).control(list)
                Button("Go", policy: .ignoreWhileRunning) {
                    do {
                        try await list.scroll(to: 50)
                        ended.values.append("stood")
                    } catch {
                        ended.values.append(error is CancellationError ? "cancelled" : "\(error)")
                    }
                }.accessibilityIdentifier("go")
            }
        }
        try window.element("go").send(.activate)
        try await window.flush()
        XCTAssertEqual(ended.values, [], "the item stands nowhere yet")
        try await window.close()
        for _ in 0..<50 {
            guard ended.values.isEmpty else { break }
            await Task.yield()
        }
        XCTAssertEqual(ended.values, ["cancelled"])
    }

    /// A program's scroll stands its item where its alignment says: nearest moves nothing for an item wholly in
    /// view, the end stands the item at the list's end.
    func testAScrollStandsItsItemWhereItsAlignmentSays() async throws {
        let list = Control<ItemsView<Int>>()
        var visible: [Int] = []
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            VStack {
                ItemsView(0..<100) { id in Text("Item \(id)").height(40) }
                    .height(120).control(list).onVisibleItemsChanged { visible = $0 }
                Button("Near", policy: .ignoreWhileRunning) { try await list.scroll(to: 1) }
                    .accessibilityIdentifier("near")
                Button("End", policy: .ignoreWhileRunning) { try await list.scroll(to: 40, alignment: .end) }
                    .accessibilityIdentifier("end")
            }
        }
        XCTAssertEqual(visible, [0, 1, 2])
        try await window.element("near").perform(.activate)
        XCTAssertEqual(visible, [0, 1, 2], "an item wholly in view moves nothing")
        try await window.element("end").perform(.activate)
        XCTAssertEqual(visible, [38, 39, 40], "the item at the list's end")
        try await window.close()
    }

    /// AN END STANDS WHOLE: a list whose window ends between rows stands the last row at its end, the row before it
    /// partly hidden, never the last clipped.
    func testEndStandsTheLastRowWholeWhenTheWindowEndsBetweenRows() async throws {
        let list = Control<ItemsView<Int>>()
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            VStack {
                ItemsView(0..<10) { id in
                    Text("Item \(id)").height(40).accessibilityIdentifier("item.\(id)")
                }.height(100).control(list).accessibilityIdentifier("list")
                Button("End", policy: .ignoreWhileRunning) { try await list.scroll(to: 9, alignment: .end) }
                    .accessibilityIdentifier("end")
            }
        }
        try await window.element("end").perform(.activate)
        let view = try window.element("list").frame()
        let last = try window.element("item.9").frame()
        XCTAssertEqual(view.height, 100)
        XCTAssertEqual(last.height, 40)
        XCTAssertLessThanOrEqual(last.y + last.height - view.y, view.height, "end returned with the last row clipped")
        try await window.close()
    }

    /// A GRID MEASURES AT ITS COLUMN: an item is measured at the width of its column, and the next row starts past
    /// what it measured there.
    func testAGridMeasuresEachItemAtItsColumnWidth() async throws {
        var layout = TestLayout(size: Size(width: 210, height: 200))
        for id in 0..<4 {
            layout.measure("item.\(id)") { proposal in
                let width = proposal.width ?? 0
                return TestMeasure(size: Size(width: width, height: width < 150 ? 60 : 30))
            }
        }
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            ItemsView(0..<4) { id in Text("Item \(id)").accessibilityIdentifier("item.\(id)") }
                .layout(.grid(minimumItemWidth: 100, spacing: 10))
        }
        let first = try window.element("item.0").frame()
        XCTAssertEqual(first.width, 100)
        XCTAssertEqual(first.height, 60, "the cell wraps at 100 points, not the 210-point viewport")
        XCTAssertEqual(try window.element("item.2").frame().y - first.y, 70, "the second row must clear the wrapped first row")
        try await window.close()
    }

    /// AN END STANDS ON WHAT IS MEASURED: a last item taller than the estimate stands at the window's end once measured,
    /// along either axis, aligned to its end or nearest.
    func testEndAndNearestStandOnTheMeasuredLastExtent() async throws {
        for horizontal in [false, true] {
            for alignment in [ScrollAlignment.end, .nearest] {
                for lastExtent in [40.0, 70.0] {
                    let list = Control<ItemsView<Int>>()
                    let layout = TestLayout(size: Size(width: 100, height: 200))
                    let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
                        VStack {
                            ItemsView(0..<10) { id in
                                let extent = id == 9 ? lastExtent : 40
                                Text("Item \(id)").width(horizontal ? extent : 100).height(horizontal ? 100 : extent)
                                    .accessibilityIdentifier("item.\(id)")
                            }.layout(horizontal ? .row(spacing: 0) : .list(spacing: 0))
                                .height(100).control(list).accessibilityIdentifier("list")
                            Button("Go", policy: .ignoreWhileRunning) { try await list.scroll(to: 9, alignment: alignment) }
                                .accessibilityIdentifier("go")
                        }
                    }
                    try await window.element("go").perform(.activate)
                    let view = try window.element("list").frame()
                    let last = try window.element("item.9").frame()
                    let end = horizontal ? last.x + last.width - view.x : last.y + last.height - view.y
                    XCTAssertEqual(end, 100, accuracy: 0.001, "horizontal \(horizontal), \(alignment), last extent \(lastExtent)")
                    try await window.close()
                }
            }
        }
    }

    /// THE FIRST ROW SHOWN REACHES INTO THE WINDOW: an alignment's place in the gap after a row stands the next one
    /// first, so Up selects a row the window then reveals.
    func testUpRevealsARowAboveTheGapBeforeTheFirst() async throws {
        let list = Control<ItemsView<Int>>()
        let selection = State<Int?>(wrappedValue: 8)
        var visible: [Int] = []
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            VStack {
                ItemsView(0..<10) { id in Text("Item \(id)").height(40).accessibilityIdentifier("item.\(id)") }
                    .layout(.list(spacing: 10)).height(95).selection(selection.projectedValue)
                    .control(list).onVisibleItemsChanged { visible = $0 }.accessibilityIdentifier("list")
                Button("End", policy: .ignoreWhileRunning) { try await list.scroll(to: 9, alignment: .end) }
                    .accessibilityIdentifier("end")
            }
        }
        try await window.element("end").perform(.activate)
        XCTAssertEqual(visible, [8, 9])
        try await window.element("list").perform(.focus)
        try await window.perform(KeyPress(.upArrow))
        XCTAssertEqual(selection.wrappedValue, 7)
        XCTAssertTrue(visible.contains(7), "Up selected row 7 but left it entirely above the viewport")
        try await window.close()
    }

    /// A HEADER, A FOOTER AND A LONE ITEM MEASURE AT THEIR OWN WIDTHS: the width each spans, not a column's.
    func testHeadersFootersAndALoneItemMeasureAtTheirOwnWidths() async throws {
        var layout = TestLayout(size: Size(width: 210, height: 400))
        for name in ["head", "tail", "item.0", "item.1", "item.2"] {
            layout.measure(name) { proposal in
                let width = proposal.width ?? 0
                return TestMeasure(size: Size(width: width, height: width / 5))
            }
        }
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            ItemsView(sections: [
                ItemsSection(0..<3) { id in Text("Item \(id)").accessibilityIdentifier("item.\(id)") }
                    .header { Text("Head").accessibilityIdentifier("head") }
                    .footer { Text("Tail").accessibilityIdentifier("tail") }
            ]).layout(.grid(minimumItemWidth: 100, spacing: 10))
        }
        for name in ["head", "tail", "item.0", "item.1", "item.2"] {
            let frame = try window.element(name).frame()
            XCTAssertEqual(frame.height, name.hasPrefix("item.") ? 20 : 42, name)
        }
        try await window.close()
    }

    /// A shorter or taller target reaches the far edge on either axis.
    func testAMeasuredInteriorRowAlignsFromTheOriginalViewport() async throws {
        for horizontal in [false, true] {
            for alignment in [ScrollAlignment.end, .nearest] {
                for extent in [20.0, 70.0] {
                    let list = Control<ItemsView<Int>>()
                    let layout = TestLayout(size: Size(width: 100, height: 200))
                    let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
                        VStack {
                            ItemsView(0..<20) { id in
                                let length = id == 9 ? extent : 40
                                Text("Item \(id)").width(horizontal ? length : 100).height(horizontal ? 100 : length)
                                    .accessibilityIdentifier("item.\(id)")
                            }.layout(horizontal ? .row(spacing: 0) : .list(spacing: 0))
                                .height(100).control(list).accessibilityIdentifier("list")
                            Button("Go", policy: .ignoreWhileRunning) { try await list.scroll(to: 9, alignment: alignment) }
                                .accessibilityIdentifier("go")
                        }
                    }
                    try await window.element("go").perform(.activate)
                    let view = try window.element("list").frame()
                    let target = try window.element("item.9").frame()
                    let end = horizontal ? target.x + target.width - view.x : target.y + target.height - view.y
                    XCTAssertEqual(end, 100, accuracy: 0.001, "horizontal \(horizontal), \(alignment), extent \(extent)")
                    try await window.close()
                }
            }
        }
    }

    /// A held row outside the viewport still needs revealing on either side.
    func testAKeyRevealsRowsBeyondTheTrailingGapOrClampedStart() async throws {
        for up in [true, false] {
            let list = Control<ItemsView<Int>>()
            let selection = State<Int?>(wrappedValue: up ? 8 : 1)
            var visible: [Int] = []
            let layout = TestLayout(size: Size(width: 200, height: 200))
            let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
                VStack {
                    ItemsView(0..<10) { id in Text("Item \(id)").height(40).accessibilityIdentifier("item.\(id)") }
                        .layout(.list(spacing: 10)).height(95).selection(selection.projectedValue)
                        .control(list).onVisibleItemsChanged { visible = $0 }.accessibilityIdentifier("list")
                    Button("Last", policy: .ignoreWhileRunning) { try await list.scroll(to: 9, alignment: .start) }
                        .accessibilityIdentifier("last")
                }
            }
            if up { try await window.element("last").perform(.activate) }
            XCTAssertEqual(visible, up ? [8, 9] : [0, 1])
            try await window.element("list").perform(.focus)
            try await window.perform(KeyPress(up ? .upArrow : .downArrow))
            let target = up ? 7 : 2
            XCTAssertEqual(selection.wrappedValue, target)
            XCTAssertTrue(visible.contains(target), "selected row \(target) is still outside visible rows \(visible)")
            try await window.close()
        }
    }

    /// A test window tells a list's end as a host does: the rows it stands in the list are the rows the user sees.
    func testAWindowReportsTheEndOfTheRowsItShows() async throws {
        let reached = State(wrappedValue: 0)
        let layout = TestLayout(size: Size(width: 320, height: 240))
        let window = try await TestWindow(configuration: .init(layout: layout)) {
            VStack {
                ItemsView(0..<2) { row in
                    Text("Row \(row)").height(44)
                        .accessibilityIdentifier("row.\(row)")
                }
                .height(150)
                .onEndReached { reached.wrappedValue += 1 }
            }
        }
        try await window.flush()
        XCTAssertEqual(try window.count("row.1"), 1)
        XCTAssertEqual(reached.wrappedValue, 1,
                       "the test window showed the last row without telling its end")
        try await window.flush()
        XCTAssertEqual(reached.wrappedValue, 1)
        try await window.close()
    }
}

/// What a handler saw, as a test reads it.
private final class Heard: @unchecked Sendable {
    var values: [String] = []
}
