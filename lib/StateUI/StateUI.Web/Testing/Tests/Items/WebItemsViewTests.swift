// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// What the library said, as a test hears it.
private final class Said: @unchecked Sendable {
    var complaints: [Complaint] = []
    var emptyViewports: [String] { complaints.filter { $0.code == .emptyViewport }.map(\.message) }
}

/// A list as assistive technology meets it: a list of items, or a list box of options where the user selects.
@MainActor
final class WebItemsViewTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A list with entries that the browser lays out with no room says so once the host rests: one whose column was given none. A list given its
    /// height says nothing.
    func testAListLaidOutWithNoRoomIsSaidOnce() throws {
        WebRuntime.shared?.finish()
        let said = Said()
        Complaints.route(to: { said.complaints.append($0) })
        defer { Complaints.route(to: nil) }
        let host = WebRuntime.running {
            VStack {
                Text("Above")
                VStack { ItemsView(0..<3) { Text("Folded \($0)") } }.height(0)
                ItemsView(0..<4) { Text("Kept \($0)") }.height(160)
            }
            .width(306)
        }
        host.settle { !said.emptyViewports.isEmpty }
        XCTAssertEqual(said.emptyViewports.count, 1, "\(said.emptyViewports)")
        XCTAssertTrue(said.emptyViewports.contains { $0.contains("3 entries") }, "the list its column gave nought")
        XCTAssertFalse(said.emptyViewports.contains { $0.contains("4 entries") }, "the list given its height")
        host.finish()
    }

    /// A list the user selects in is a list box of options from its first frame, a list of items once it lets nobody
    /// select, and a list box again as it lets them.
    func testAListsItemsAreOptionsWhereTheUserSelects() throws {
        WebRuntime.shared?.finish()
        let selected = State<Int?>(wrappedValue: nil)
        let selecting = State(wrappedValue: true)
        let host = WebRuntime.running {
            let list = ItemsView(0..<20) { Text("Item \($0)") }
            (selecting.wrappedValue ? list.selection(selected.projectedValue) : list).width(300).height(200)
        }
        let first = "document.querySelector('.stateui-item')"
        host.settle { (try? WebBrowser.truth("!!\(first)?.firstChild", on: 0)) == true }
        let roles = {
            try WebBrowser.evaluate("\(first).closest('.stateui-items').getAttribute('role') + '|' + "
                + "\(first).getAttribute('role')", on: 0)
        }
        XCTAssertEqual(try roles(), "listbox|option")

        selecting.wrappedValue = false
        host.settle { (try? roles()) == "list|listitem" }

        XCTAssertEqual(try roles(), "list|listitem")

        selecting.wrappedValue = true
        host.settle { (try? roles()) == "listbox|option" }

        XCTAssertEqual(try roles(), "listbox|option", "the same items, selectable again")
        host.finish()
    }

    func testKeyboardFocusFollowsTheSelectedOption() throws {
        WebRuntime.shared?.finish()
        let selected = State<Int?>(wrappedValue: nil)
        let host = WebRuntime.running {
            ItemsView(0..<5) { Text("Item \($0)") }.selection(selected.projectedValue).width(300).height(200)
        }
        defer { host.finish() }
        let list = "document.querySelector('.stateui-items')"
        host.settle { (try? WebBrowser.truth("!!\(list)?.querySelector('.stateui-item')", on: 0)) == true }
        try WebBrowser.run("\(list).focus()", on: 0)
        XCTAssertTrue(try WebBrowser.truth("\(list).matches(':focus-visible') && getComputedStyle(\(list)).outlineStyle !== 'none'", on: 0))
        for index in 0...1 {
            try WebBrowser.run("\(list).dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true, cancelable: true }))", on: 0)
            host.settle { selected.wrappedValue == index }
            XCTAssertEqual(selected.wrappedValue, index)
            let active = WebBrowser.ask([("accessible", .words(".stateui-items")), ("activeDescendant", .truth(true))])
            let option = try XCTUnwrap(WebBrowser.evaluate("\(list).querySelector('[aria-selected=true]').id", on: 0))
            XCTAssertFalse(option.isEmpty)
            XCTAssertEqual(active, option)
            XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(\(list)).outlineStyle", on: 0), "none")
            XCTAssertTrue(try WebBrowser.truth("getComputedStyle(\(list).querySelector('[aria-selected=true]')).outlineStyle !== 'none'", on: 0))
        }
    }

    func testTheActiveOptionBelongsToOneListAndSurvivesAReorderOnlyWhileSelected() throws {
        WebRuntime.shared?.finish()
        let rows = State(wrappedValue: ["a b", "b"])
        let selected = State<String?>(wrappedValue: "a b")
        let host = WebRuntime.running {
            VStack {
                ItemsView(rows.wrappedValue, id: \.self) { Text($0) }.selection(selected.projectedValue).height(100)
                ItemsView(rows.wrappedValue, id: \.self) { Text($0) }.selection(selected.projectedValue).height(100)
            }.width(320)
        }
        defer { host.finish() }
        let lists = "document.querySelectorAll('.stateui-items')"
        host.settle { (try? WebBrowser.truth("\(lists).length === 2", on: 0)) == true }
        func active() throws -> String {
            try XCTUnwrap(WebBrowser.evaluate("[...\(lists)].map(l => l.getAttribute('aria-activedescendant') || '').join('|')", on: 0))
        }
        let first = try active()
        XCTAssertTrue(try WebBrowser.truth("""
            [...\(lists)].every(l => document.getElementById(l.getAttribute('aria-activedescendant')) ===
              l.querySelector('[aria-selected=true]') && !!l.querySelector('[aria-selected=true]'))
            """, on: 0))
        rows.wrappedValue.reverse()
        for _ in 0..<4 { host.step() }
        XCTAssertEqual(try active(), first)
        rows.wrappedValue = ["b"]
        for _ in 0..<4 { host.step() }
        XCTAssertEqual(try active(), "|")
        rows.wrappedValue = ["b", "a b"]
        selected.wrappedValue = "b"
        for _ in 0..<4 { host.step() }
        XCTAssertNotEqual(try active(), "|")
        selected.wrappedValue = nil
        for _ in 0..<4 { host.step() }
        XCTAssertEqual(try active(), "|")
    }

    /// Return on a list holding the keyboard is the list's whole: it opens the selected item, and the window's main
    /// action beside it, whose key Return is, stays unpressed.
    func testReturnOnAListReachesNoMainActionBesideIt() throws {
        WebRuntime.shared?.finish()
        let selected = State<Int?>(wrappedValue: 1)
        let opened = State<Int?>(wrappedValue: nil)
        let saved = State(wrappedValue: 0)
        let host = WebRuntime.running {
            VStack {
                ItemsView(0..<5) { Text("Item \($0)") }
                    .selection(selected.projectedValue)
                    .onItemActivated { opened.wrappedValue = $0 }
                    .width(300).height(200)
                Button("Save") { saved.wrappedValue += 1 }.role(.primary)
            }
        }
        let list = "document.querySelector('.stateui-items')"
        host.settle { (try? WebBrowser.truth("!!\(list)?.querySelector('.stateui-item')", on: 0)) == true }
        try WebBrowser.run(
            "\(list).focus(); \(list).dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true, cancelable: true }))",
            on: 0)
        host.settle { opened.wrappedValue != nil }
        host.runtime.pump.turn()
        XCTAssertEqual(opened.wrappedValue, 1, "the selected item opened")
        XCTAssertEqual(saved.wrappedValue, 0, "the main action beside the list heard no Return")
        host.finish()
    }

    /// A sheet an item opened gives the keyboard back to the list as it closes: the browser's own modal dialog returns
    /// it to what held it before, and the list takes the keyboard.
    func testASheetAnItemOpenedGivesTheKeyboardBackToTheList() throws {
        WebRuntime.shared?.finish()
        let selected = State<Int?>(wrappedValue: 1)
        let shown = State(wrappedValue: false)
        let host = WebRuntime.running {
            ItemsView(0..<5) { Text("Item \($0)") }
                .selection(selected.projectedValue)
                .onItemActivated { _ in shown.wrappedValue = true }
                .sheet(isPresented: shown.projectedValue) { Text("Account") }
                .width(300).height(200)
        }
        let list = "document.querySelector('.stateui-items')"
        host.settle { (try? WebBrowser.truth("!!\(list)?.querySelector('.stateui-item')", on: 0)) == true }
        try WebBrowser.run(
            "\(list).focus(); \(list).dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }))", on: 0)
        host.settle { (try? WebBrowser.truth("!!document.querySelector('dialog[open]')", on: 0)) == true }
        XCTAssertTrue(shown.wrappedValue, "Return opened the selected item")

        shown.wrappedValue = false
        host.settle { (try? WebBrowser.truth("!document.querySelector('dialog[open]')", on: 0)) == true }
        XCTAssertEqual(
            try WebBrowser.evaluate("document.activeElement === \(list) ? 'the list' : document.activeElement.tagName", on: 0),
            "the list")
        host.finish()
    }

    /// A scroll to an item whose cell shows it already, no cell waiting, lets it go as it is asked: no cell comes to
    /// say it stands, and the caller would wait for a pass that never comes.
    func testAScrollToAnItemShownAlreadyLetsItGoAtOnce() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running { ItemsView(0..<40) { Text("Item \($0)") }.width(300).height(300) }
        let list = try XCTUnwrap(host.views(WebItemsView.self).first)
        let second = try XCTUnwrap(list.holders.entries.sections.first?.items.dropFirst().first)
        host.settle { list.holders.holder(of: second)?.shown != nil }

        list.scroll(to: second, alignment: .nearest, answering: nil)
        XCTAssertNil(list.holders.scrollTarget, "let go as it was asked")
        host.finish()
    }

    /// An item the program scrolled to stands clear of a bar come up at the page's foot, in the very frame the bar comes.
    func testAnItemTheProgramStoodStandsClearOfAFootBarComeUp() throws {
        WebRuntime.shared?.finish()
        let barred = State(wrappedValue: false)
        let host = WebRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                ItemsView(0..<60) { Text("Row \($0)").height(80) }
                    .ignoresSafeArea(.bottom)
                    .toolbar(.bottom) { if barred.wrappedValue { Button("Done") {} } }
                    .pageTitle("Rows")
            } destination: { _ in Text("") }
        }
        defer { host.finish() }
        let list = try XCTUnwrap(host.views(WebItemsView.self).first)
        let row = try XCTUnwrap(list.holders.entries.sections.first?.items[30])
        list.scroll(to: row, alignment: .end, answering: nil)
        host.settle { list.holders.holder(of: row)?.shown != nil && list.holders.scrollTarget == nil }

        barred.wrappedValue = true
        let top = "document.querySelector('.stateui-foot-bar:not([hidden])')?.getBoundingClientRect().top ?? 0"
        host.settle { ((try? WebBrowser.number(top, on: 0)) ?? nil).map { $0 > 0 } ?? false }
        let cell = try XCTUnwrap(list.holders.holder(of: row) as? WebItemCell)
        let foot = try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().bottom", on: cell.node))
        XCTAssertLessThanOrEqual(foot, try XCTUnwrap(WebBrowser.number(top, on: 0)) + 1, "clear of the bar")
    }

    /// The end is told each time the user comes back to it, also where the scroll brings no cell and takes none away.
    func testReturningToTheEndWithTheSameCellsAsksAgain() throws {
        let ends = State(wrappedValue: 0)
        let visible = State<[Int]>(wrappedValue: [])
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                ItemsView(0..<3) { Text("Row \($0)").height(50) }
                    .onEndReached { ends.wrappedValue += 1 }
                    .onVisibleItemsChanged { visible.wrappedValue = $0 }
                    .width(300).height(100)
            }
        }
        defer { host.finish() }
        let list = try XCTUnwrap(host.views(WebItemsView.self).first)
        host.settle { visible.wrappedValue == [0, 1] }
        XCTAssertEqual(visible.wrappedValue, [0, 1])

        func scroll(_ y: Int, seeing rows: [Int]) throws {
            try WebBrowser.run("e.scrollTop = \(y)", on: list.node)
            host.settle { visible.wrappedValue == rows }
            XCTAssertEqual(visible.wrappedValue, rows)
            for _ in 0..<4 { host.step() }
        }

        try scroll(50, seeing: [1, 2])
        XCTAssertEqual(ends.wrappedValue, 1)
        try scroll(0, seeing: [0, 1])
        try scroll(50, seeing: [1, 2])
        XCTAssertEqual(ends.wrappedValue, 2,
                       "the same nearby cells hid the second arrival")
    }

    /// A KEY OR A PRESS THAT SCROLLS NOTHING LEAVES THE ROW BEING READ: records coming before it leave it where it stands.
    func testAKeyThatScrollsNothingKeepsTheRowBeingRead() throws {
        let records = State(wrappedValue: Array(50..<130))
        var visible: [Int] = []
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                ItemsView(records.wrappedValue) {
                    Text("Record \($0)").height(40)
                }
                .width(300).height(120)
                .onVisibleItemsChanged { visible = $0 }
                .preservesScrollPosition(true)
                Button("Earlier") {}
            }
        }
        defer { host.finish() }

        let list = try XCTUnwrap(host.views(WebItemsView.self).first)
        host.settle { visible == [50, 51, 52] }
        XCTAssertEqual(visible, [50, 51, 52])
        try WebBrowser.run("e.focus({preventScroll:true})", on: list.node)
        for _ in 0..<5 { host.step() }

        try WebBrowser.run("""
            e.dispatchEvent(new PointerEvent('pointerdown', { pointerId: 7, pointerType: 'mouse', isPrimary: true, bubbles: true }));
            e.dispatchEvent(new PointerEvent('pointerup', { pointerId: 7, pointerType: 'mouse', isPrimary: true, bubbles: true }));
            e.dispatchEvent(new KeyboardEvent('keydown', { key: 'Tab', code: 'Tab', bubbles: true, cancelable: true }));
            """, on: list.node)
        XCTAssertEqual(try WebBrowser.number("e.scrollTop", on: list.node), 0)

        records.wrappedValue = Array(0..<130)
        let changed = "e.querySelectorAll('.stateui-item').length === 130"
        host.settle {
            (try? WebBrowser.truth(changed, on: list.node)) == true
        }
        XCTAssertTrue(try WebBrowser.truth(changed, on: list.node))
        for _ in 0..<20 { host.step() }

        XCTAssertEqual(visible, [50, 51, 52],
                       "a key that scrolled nothing lost the kept row")
    }

    /// A ROW DRAWN AT ANOTHER SIZE STANDS WHERE IT IS LAID OUT: the page's own layout says its place in the list.
    func testARowDrawnSmallerStandsWhereItIsLaidOut() throws {
        let size = State(wrappedValue: 1.0)
        let host = WebRuntime.running(reducesMotion: true) {
            ItemsView(0..<20) { _ in Rectangle().width(120).height(60).scale(size.projectedValue) }.width(200).height(300)
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }
        let row = try XCTUnwrap(host.runtime.tree.root?.first(type: .itemsView)?.children.dropFirst(2).first?.native)
        let before = try XCTUnwrap(row.frameNumbers())
        size.wrappedValue = 0.5
        let drawn = Point(x: before[4] + 30, y: before[5] + 15)
        host.settle { row.cornerAsDrawn == drawn }
        XCTAssertEqual(row.cornerAsDrawn, drawn, "the browser drew it at its own size")
        XCTAssertEqual(row.frameNumbers(), before)
    }
}
