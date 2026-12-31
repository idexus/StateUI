// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

/// A page of an editor: words, a toolbar whose items one state takes away and another hides, words under it.
private struct EditorPage: View {
    let holds: State<Bool>
    let shown: State<Bool>

    var body: some View {
        VStack {
            Text("Above")
            Toolbar {
                if holds.wrappedValue {
                    Button("Bold") {}.id("bold").placement(at: .start)
                    Button("Share") {}.id("share")
                }
            }
            .barBackground(.color(.navy))
            // No color a theme gives its words by itself: light words on navy are the dark theme's own.
            .barForegroundColor(Color(red: 255, green: 230, blue: 0))
            .isVisible(shown.projectedValue)
            Text("Below")
        }
        .spacing(10)
        .width(400)
        .alignment(horizontal: .start)
    }
}

/// The editor's toolbar read right to left.
private struct RightToLeftPage: View {
    var body: some View {
        VStack {
            Toolbar {
                Button("Bold") {}.id("bold").placement(at: .start)
                Button("Share") {}.id("share")
            }
            .layoutDirection(.rightToLeft)
        }
        .width(400)
        .alignment(horizontal: .start)
    }
}

/// A toolbar on a red background of its view's own, given a bar's navy ground on demand.
private struct GroundPage: View {
    let painted: State<Bool>

    var body: some View {
        VStack {
            if painted.wrappedValue {
                Toolbar { Button("Bold") {} }.id("bar").background(Color(hex: 0xFF0000)).barBackground(.color(.navy))
            } else {
                Toolbar { Button("Bold") {} }.id("bar").background(Color(hex: 0xFF0000))
            }
        }
        .width(400)
        .alignment(horizontal: .start)
    }
}

/// A toolbar standing in content is the row of command bars a page's foot stands, as a view WinUI's layout places:
/// as wide as its room, between its neighbors, on the ground and in the color it is given, and gone while it holds
/// nothing.
/// Design: docs/design/platforms/winui/pages.md#a-toolbar-standing-in-content
final class WinUIToolbarViewTests: XCTestCase {
    func testAnOpenLockFitsTheBarsIconHeight() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Toolbar {
                        Button(label: { Label("Unlock", icon: .unlock) }).shows(.iconOnly)
                    }
                    .barBackground(.color(.navy))
                    .barForegroundColor(Color(red: 255, green: 230, blue: 0))
                }
                .width(400)
                .alignment(horizontal: .start)
            }
            let toolbar = try XCTUnwrap(host.views(WinUIToolbarView.self).first)
            let bar = toolbar.bar
            host.settle { toolbar.placedFrame.height > 30 && Self.stands(bar, on: 0xFF00_0080) }
            var points: [(Double, Double)] = []
            for y in 0..<Int(bar.frame.height) {
                for x in 0..<Int(bar.frame.width) { points.append((Double(x), Double(y))) }
            }
            let ink = zip(points, bar.pixels(at: points)).filter { ($0.1 >> 16) & 255 > 100 }
            let xs = ink.map { $0.0.0 }
            let ys = ink.map { $0.0.1 }
            let width = try XCTUnwrap(xs.max()) - XCTUnwrap(xs.min()) + 1
            let height = try XCTUnwrap(ys.max()) - XCTUnwrap(ys.min()) + 1
            XCTAssertEqual(width, 16, accuracy: 1)
            XCTAssertEqual(height, width, accuracy: 1, "The bottom of the lock must fit too")
        }
    }

    @MainActor
    private static func said(_ view: WinUIView, _ what: String) -> String {
        WinUIStrings.read { stateui_winui_read(view.handle, what, $0, $1) }
    }

    /// Whether WinUI draws `bar` in `argb` at a point no action stands on, within a step of each channel.
    @MainActor
    private static func stands(_ bar: WinUIView, on argb: UInt32) -> Bool {
        guard let drawn = bar.pixels(at: [(200, 4)]).first else { return false }
        return (0..<4).allSatisfy { abs(Int((drawn >> ($0 * 8)) & 0xFF) - Int((argb >> ($0 * 8)) & 0xFF)) <= 2 }
    }

    /// IT STANDS IN ITS LAYOUT AS WIDE AS ITS ROOM, between the words above it and below, its two actions on it;
    /// it wears its ground, and its actions' words the color written; holding nothing it stands not shown, the
    /// words under it one spacing from the words above; its actions given back stand again in that color.
    func testItStandsInItsLayoutWearsItsLookAndLeavesWhileEmpty() throws {
        try onUIThread {
            let (holds, shown) = (State(wrappedValue: true), State(wrappedValue: true))
            let host = WinUIRuntime.running { EditorPage(holds: holds, shown: shown) }
            let toolbar = try XCTUnwrap(host.views(WinUIToolbarView.self).first)
            let bar = toolbar.bar
            host.settle { toolbar.placedFrame.height > 30 && Self.stands(bar, on: 0xFF00_0080) }
            let texts = host.views(WinUITextView.self)
            let bottom: @MainActor (WinUIView) -> Double = { $0.placedFrame.y + $0.placedFrame.height }

            XCTAssertEqual(toolbar.placedFrame.width, 400, accuracy: 1, "as wide as its room")
            XCTAssertGreaterThan(toolbar.placedFrame.height, 30)
            XCTAssertEqual(bar.frame.width, 400, accuracy: 1, "its row across the whole of it")
            XCTAssertEqual(texts.count, 2)
            XCTAssertLessThanOrEqual(bottom(texts[0]), toolbar.placedFrame.y + 0.5)
            XCTAssertGreaterThanOrEqual(texts[1].placedFrame.y, bottom(toolbar) - 0.5)
            XCTAssertEqual(bar.drawn.count, 2)
            XCTAssertEqual(bar.drawnBehindMore, [false, false])
            XCTAssertTrue(Self.stands(bar, on: 0xFF00_0080), "its ground: \(bar.pixels(at: [(200, 4)]))")
            XCTAssertEqual(Self.said(bar, "actionWords"), "#FFFFE600;#FFFFE600", "its actions' words in its color")

            let standing = texts[1].placedFrame.y
            holds.wrappedValue = false
            host.settle { !toolbar.isShown && abs(texts[1].placedFrame.y - bottom(texts[0]) - 10) < 0.5 }
            XCTAssertTrue(bar.drawn.isEmpty)
            XCTAssertFalse(toolbar.isShown, "holding nothing, it stands not shown")
            XCTAssertLessThan(texts[1].placedFrame.y, standing, "what stood under it closes up")
            XCTAssertEqual(
                texts[1].placedFrame.y - bottom(texts[0]), 10, accuracy: 0.5, "no room and no spacing of its own")

            holds.wrappedValue = true
            host.settle { toolbar.isShown && bar.drawn.count == 2 && texts[1].placedFrame.y >= standing }
            XCTAssertTrue(toolbar.isShown)
            XCTAssertGreaterThan(toolbar.placedFrame.height, 30)
            XCTAssertEqual(bar.drawn.count, 2)
            XCTAssertEqual(
                Self.said(bar, "actionWords"), "#FFFFE600;#FFFFE600", "actions drawn anew take its color")
        }
    }

    /// ITS LEADING ACTION STANDS AT THE BAR'S START AND THE REST AT ITS END, as a page's foot stands them: a command
    /// bar draws its commands from its far end, so the leading one hugs the start of its room.
    func testItsLeadingActionStandsAtItsStart() throws {
        try onUIThread {
            let (holds, shown) = (State(wrappedValue: true), State(wrappedValue: true))
            let host = WinUIRuntime.running { EditorPage(holds: holds, shown: shown) }
            let toolbar = try XCTUnwrap(host.views(WinUIToolbarView.self).first)
            // "room <width> L:<an item's far edge> T:<...>": where each edge's item ends in the bar's room.
            let ends: @MainActor (String) -> Double = { edge in
                Self.said(toolbar.bar, "fit").split(separator: " ").first { $0.hasPrefix(edge + ":") }
                    .flatMap { Double($0.dropFirst(2)) } ?? -1
            }
            host.settle { toolbar.placedFrame.height > 30 && ends("L") > 0 && ends("T") > 0 }

            XCTAssertEqual(toolbar.placedFrame.width, 400, accuracy: 1)
            XCTAssertLessThan(ends("L"), 200, "the leading action at the start: \(Self.said(toolbar.bar, "fit"))")
            XCTAssertGreaterThan(ends("T"), 300, "the rest at the end: \(Self.said(toolbar.bar, "fit"))")
        }
    }

    /// READ RIGHT TO LEFT ITS LEADING ACTION STANDS AT THE RIGHT, the reading's start, and the rest at the left: the
    /// row of command bars takes the toolbar's direction, where the panel holding it stands left to right.
    func testReadRightToLeftItsLeadingActionStandsAtTheRight() throws {
        try onUIThread {
            let host = WinUIRuntime.running { RightToLeftPage() }
            let toolbar = try XCTUnwrap(host.views(WinUIToolbarView.self).first)
            // An item's far edge in its reading is its left one here, told in the left-to-right panel's room.
            let ends: @MainActor (String) -> Double = { edge in
                Self.said(toolbar.bar, "fit").split(separator: " ").first { $0.hasPrefix(edge + ":") }
                    .flatMap { Double($0.dropFirst(2)) } ?? -1
            }
            host.settle { toolbar.placedFrame.height > 30 && ends("L") >= 0 && ends("T") >= 0 }

            XCTAssertEqual(toolbar.placedFrame.width, 400, accuracy: 1)
            XCTAssertGreaterThan(ends("L"), 200, "the leading action at the right: \(Self.said(toolbar.bar, "fit"))")
            XCTAssertLessThan(ends("T"), 100, "the rest at the left: \(Self.said(toolbar.bar, "fit"))")
        }
    }

    /// A BAR'S GROUND STANDS OVER ITS VIEW'S OWN BACKGROUND, which shows while the bar is given none - whichever
    /// was written last, and after its actions are drawn anew.
    func testABarsGroundStandsOverItsViewsBackground() throws {
        try onUIThread {
            let painted = State(wrappedValue: false)
            let host = WinUIRuntime.running { GroundPage(painted: painted) }
            let toolbar = try XCTUnwrap(host.views(WinUIToolbarView.self).first)
            host.settle { toolbar.placedFrame.height > 30 && Self.stands(toolbar, on: 0xFFFF_0000) }
            XCTAssertTrue(
                Self.stands(toolbar, on: 0xFFFF_0000), "its view's background: \(toolbar.pixels(at: [(200, 4)]))")

            painted.wrappedValue = true
            host.settle { Self.stands(toolbar, on: 0xFF00_0080) }
            XCTAssertTrue(host.views(WinUIToolbarView.self).first === toolbar, "the same view")
            XCTAssertTrue(
                Self.stands(toolbar, on: 0xFF00_0080), "the bar's ground over it: \(toolbar.pixels(at: [(200, 4)]))")

            painted.wrappedValue = false
            host.settle { Self.stands(toolbar, on: 0xFFFF_0000) }
            XCTAssertTrue(
                Self.stands(toolbar, on: 0xFFFF_0000), "the background again: \(toolbar.pixels(at: [(200, 4)]))")
        }
    }

    /// HIDDEN BY ITS OWNER IT STAYS HIDDEN, whatever its actions do: holding something is no say that it shows.
    func testHiddenItStaysHiddenAsItsItemsChange() throws {
        try onUIThread {
            let (holds, shown) = (State(wrappedValue: true), State(wrappedValue: true))
            let host = WinUIRuntime.running { EditorPage(holds: holds, shown: shown) }
            let toolbar = try XCTUnwrap(host.views(WinUIToolbarView.self).first)
            host.settle { toolbar.placedFrame.height > 30 }
            XCTAssertTrue(toolbar.isShown)

            shown.wrappedValue = false
            host.settle { !toolbar.isShown }
            XCTAssertFalse(toolbar.isShown, "hidden as its owner says")

            holds.wrappedValue = false
            host.settle { toolbar.bar.drawn.isEmpty }
            holds.wrappedValue = true
            host.settle { toolbar.bar.drawn.count == 2 }
            XCTAssertEqual(toolbar.bar.drawn.count, 2)
            XCTAssertFalse(toolbar.isShown, "its actions changing show it no more")
        }
    }

    /// A SEARCH IS A BOX BETWEEN THE ROW'S COMMAND BARS, the actions written before it before it and those after it
    /// after; with no room it folds into its magnifier among the actions, which opens it across the row until it lets
    /// the keyboard go empty; one that always collapses is its magnifier however wide the row.
    func testASearchTakesTheRoomLeftOrFolds() throws {
        try onUIThread {
            let (query, wide) = (State(wrappedValue: ""), State(wrappedValue: 600.0))
            let collapse = State(wrappedValue: SearchCollapse.automatic)
            let host = WinUIRuntime.running {
                VStack {
                    Toolbar {
                        Button("Add") {}.id("add")
                        SearchField(query.projectedValue).collapses(collapse.wrappedValue).id("search")
                        Button("Sort") {}.id("sort")
                    }.id("bar")
                }
                .width(wide.wrappedValue)
                .alignment(horizontal: .start)
            }
            let bar = try XCTUnwrap(host.views(WinUIToolbarView.self).first).bar
            host.settle { bar.standing == .field && bar.search != nil }
            let titles = { bar.drawn.map(\.title) }
            XCTAssertEqual(bar.standing, .field)
            XCTAssertEqual(titles(), ["Add", "Sort"], "around the box")

            wide.wrappedValue = 220
            host.settle { bar.standing == .folded }
            let search = CoreLink().chromeWords.search
            XCTAssertEqual(titles(), ["Add", search, "Sort"], "its magnifier where it was written")

            bar.chose(1)
            host.settle { bar.standing == .opened }
            XCTAssertEqual(bar.standing, .opened)
            XCTAssertEqual(titles(), [], "across the row")

            query.wrappedValue = "rain"
            host.runtime.pump.turn()
            bar.search?.focusChanged(true)
            bar.search?.focusChanged(false)
            XCTAssertEqual(bar.standing, .opened, "words nobody sees narrow no page")
            query.wrappedValue = ""
            host.runtime.pump.turn()
            XCTAssertEqual(bar.standing, .opened, "emptied under the keyboard it holds")
            bar.search?.focusChanged(true)
            bar.search?.focusChanged(false)
            XCTAssertEqual(bar.standing, .folded, "let go empty")

            wide.wrappedValue = 600
            host.settle { bar.standing == .field }
            XCTAssertEqual(bar.standing, .field, "room again")
            collapse.wrappedValue = .always
            host.settle { bar.standing == .folded }
            XCTAssertEqual(titles(), ["Add", search, "Sort"], "always its magnifier")
        }
    }

    /// ON THE TITLE BAR a search that always collapses is a magnifier after the actions until it is opened, then the
    /// box in the bar's middle.
    func testOnTheTitleBarACollapsedSearchIsAMagnifier() throws {
        try onUIThread {
            let query = State(wrappedValue: "")
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").pageTitle("Notes").toolbar {
                        Button("Add") {}
                        SearchField(query.projectedValue).collapses(.always).id("search")
                    }
                } destination: { _ in Text("Note") }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            let search = CoreLink().chromeWords.search
            host.settle { bar.drawn.map(\.title) == ["Add", search] }
            XCTAssertEqual(bar.drawn.map(\.title), ["Add", search])
            XCTAssertTrue(stateui_winui_title_bar_middle_holds(bar.handle, nil))

            bar.chose(1)
            host.settle { bar.drawn.map(\.title) == ["Add"] }
            XCTAssertEqual(bar.drawn.map(\.title), ["Add"])
            XCTAssertFalse(stateui_winui_title_bar_middle_holds(bar.handle, nil), "the box in the middle")
        }
    }

    /// A SEARCH THAT GOES LEAVES THE TITLE BAR: its page declaring it no more, the bar's middle is empty.
    func testASearchThatGoesLeavesTheTitleBar() throws {
        try onUIThread {
            let (query, searches) = (State(wrappedValue: ""), State(wrappedValue: true))
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").pageTitle("Notes").toolbar {
                        Button("Add") {}
                        if searches.wrappedValue { SearchField(query.projectedValue).id("search") }
                    }
                } destination: { _ in Text("Note") }
            }
            let bar = try XCTUnwrap(host.window).titleBar
            host.settle { !stateui_winui_title_bar_middle_holds(bar.handle, nil) }
            XCTAssertFalse(stateui_winui_title_bar_middle_holds(bar.handle, nil), "its box in the middle")

            searches.wrappedValue = false
            host.settle { stateui_winui_title_bar_middle_holds(bar.handle, nil) }
            XCTAssertTrue(stateui_winui_title_bar_middle_holds(bar.handle, nil), "gone with its search")
        }
    }

    /// A SEARCH KEEPS THE KEYBOARD AS ITS BAR'S ACTIONS TURN: typed into, a button beside it coming to be enabled.
    func testASearchKeepsTheKeyboardAsItsBarsActionsTurn() throws {
        try onUIThread {
            let query = State(wrappedValue: "")
            let host = WinUIRuntime.running {
                VStack {
                    Toolbar {
                        SearchField(query.projectedValue).id("search")
                        Button("Clear") { query.wrappedValue = "" }.isEnabled(!query.wrappedValue.isEmpty)
                    }
                }
                .width(500)
                .alignment(horizontal: .start)
            }
            let bar = try XCTUnwrap(host.views(WinUIToolbarView.self).first).bar
            host.settle { bar.standing == .field && bar.drawn.count == 1 }
            let search = try XCTUnwrap(bar.search)
            host.settle { stateui_winui_focus(search.handle, true) }
            XCTAssertTrue(stateui_winui_focused(search.handle), "the keyboard in the search")

            query.wrappedValue = "r"
            host.settle { bar.drawn.first?.isEnabled == true }
            XCTAssertEqual(bar.drawn.first?.isEnabled, true, "the button turned")
            XCTAssertTrue(stateui_winui_focused(search.handle), "and the search keeps the keyboard")
        }
    }

    /// A SEARCH WRITTEN ANEW FOLDS STILL as it lets the keyboard go empty: its placeholder changed while it was folded.
    func testASearchWrittenAnewFoldsStill() throws {
        try onUIThread {
            let (query, words) = (State(wrappedValue: ""), State(wrappedValue: "Search"))
            let host = WinUIRuntime.running {
                VStack {
                    Toolbar {
                        SearchField(query.projectedValue).placeholder(words.wrappedValue).collapses(.always).id("search")
                        Button("Sort") {}
                    }
                }
                .width(500)
                .alignment(horizontal: .start)
            }
            let bar = try XCTUnwrap(host.views(WinUIToolbarView.self).first).bar
            host.settle { bar.standing == .folded && bar.drawn.count == 2 }
            words.wrappedValue = "Search 12 notes"
            host.runtime.pump.turn()

            bar.chose(0)
            host.settle { bar.standing == .opened }
            XCTAssertEqual(bar.standing, .opened)
            bar.search?.focusChanged(true)
            bar.search?.focusChanged(false)
            XCTAssertEqual(bar.standing, .folded, "let go empty")
        }
    }

    /// A MAGNIFIER OPENS ITS SEARCH WITH THE KEYBOARD IN IT, on the title bar and on a toolbar in content, though the box
    /// never stood there before.
    func testAMagnifierOpensItsSearchWithTheKeyboard() throws {
        try onUIThread {
            let query = State(wrappedValue: "")
            let onTop = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").toolbar { SearchField(query.projectedValue).collapses(.always).id("search") }
                } destination: { _ in Text("Note") }
            }
            let title = try XCTUnwrap(onTop.window).titleBar
            onTop.settle { title.drawn.count == 1 }
            title.chose(0)
            let top = try XCTUnwrap(onTop.view(id: .named("search")))
            onTop.settle { stateui_winui_focused(top.handle) }
            XCTAssertTrue(stateui_winui_focused(top.handle), "in the title bar")
            let driver = WinUIDriver()
            XCTAssertEqual(try driver.read(top, "barSearchFocus"), "1")
            query.wrappedValue = "rain"
            onTop.settle { (top as? WinUISearchFieldView)?.text == "rain" }
            XCTAssertTrue(title.takesKey(key: 27, modifiers: 0))
            onTop.settle { !stateui_winui_focused(top.handle) }
            XCTAssertFalse(stateui_winui_focused(top.handle))
            XCTAssertEqual(query.wrappedValue, "")

            let inContent = WinUIRuntime.running {
                VStack { Toolbar { SearchField(query.projectedValue).collapses(.always).id("search") } }.width(500)
            }
            let bar = try XCTUnwrap(inContent.views(WinUIToolbarView.self).first).bar
            inContent.settle { bar.drawn.count == 1 }
            bar.chose(0)
            let box = try XCTUnwrap(bar.search)
            inContent.settle { stateui_winui_focused(box.handle) }
            XCTAssertTrue(stateui_winui_focused(box.handle), "in a toolbar in content")
            XCTAssertEqual(try driver.read(box, "barSearchFocus"), "1")
        }
    }

    /// AN OPENING IS FORGOTTEN AS THE SEARCH STOPS COLLAPSING: asked to collapse again, empty, it is a magnifier again.
    func testTheHeadForgetsAnOpeningInAutomaticMode() throws {
        try onUIThread {
            let query = State(wrappedValue: "")
            let mode = State(wrappedValue: SearchCollapse.always)
            let otherHeard = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TextField("").isFocused(into: otherHeard.projectedValue).id("other").toolbar {
                        SearchField(query.projectedValue)
                            .collapses(mode.wrappedValue).id("search")
                    }
                } destination: { _ in Text("Next") }
            }
            defer { host.finish() }
            let bar = try XCTUnwrap(host.window).titleBar
            let box = try XCTUnwrap(host.view(id: .named("search")))
            let other = try XCTUnwrap(host.view(id: .named("other")))
            host.settle { bar.drawn.count == 1 }
            bar.chose(0)
            host.settle { stateui_winui_focused(box.handle) }
            XCTAssertTrue(stateui_winui_focused(box.handle))

            mode.wrappedValue = .automatic
            host.runtime.pump.turn()
            _ = stateui_winui_focus(other.handle, true)
            // WinUI tells a focus moved after it moved: the box lets the keyboard go before the other field hears it has it.
            host.settle { otherHeard.wrappedValue }
            XCTAssertTrue(otherHeard.wrappedValue)
            XCTAssertFalse(stateui_winui_focused(box.handle))

            mode.wrappedValue = .always
            host.runtime.pump.turn()
            host.settle { bar.drawn.count == 1 }
            XCTAssertEqual(bar.drawn.map(\.title), [CoreLink().chromeWords.search],
                           "an opening before automatic mode survived")
        }
    }
}
