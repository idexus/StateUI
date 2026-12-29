// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A page of an editor: words, a toolbar whose items a state takes away, words under it.
private struct EditorPage: View {
    let holds: State<Bool>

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
            .barForegroundColor(.white)
            Text("Below")
        }
        .spacing(10)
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
    }
}

/// A page whose toolbar a state hides, and one of whose items another takes away.
private struct HiddenPage: View {
    let shown: State<Bool>
    let holds: State<Bool>

    var body: some View {
        VStack {
            Toolbar {
                Button("Bold") {}.id("bold")
                if holds.wrappedValue { Button("Share") {}.id("share") }
            }
            .isVisible(shown.projectedValue)
            Text("Below")
        }
        .width(400)
    }
}

/// A toolbar read right to left, a leading action and another.
private struct RightToLeftPage: View {
    var body: some View {
        VStack {
            Toolbar {
                Button("Bold") {}.placement(at: .start)
                Button("Share") {}
            }
            .layoutDirection(.rightToLeft)
        }
        .width(400)
    }
}

/// A toolbar standing in content is the bar a page's foot stands, as a view the browser lays out: as wide as its
/// room, between its neighbors, on the ground and in the color it is given, and gone while it holds nothing.
/// Design: docs/design/platforms/web/pages.md#a-toolbar-standing-in-content
@MainActor
final class WebToolbarViewTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testANarrowToolbarStillMeasuresTheFullSetOfInlineActions() throws {
        for explicitOverflow in [false, true] {
            let width = State(wrappedValue: 760.0)
            let host = WebRuntime.running(reducesMotion: true) {
                ZStack {
                    ZStack {
                        Toolbar {
                            Button("Save this document") {}
                            Button("Open another preview") {}
                            Button("Change the settings") {}
                            if explicitOverflow { Button("Archive") {}.placement(at: .overflow) }
                        }.id("bar")
                    }.id("wrapper")
                }.width(width.wrappedValue).height(50)
            }
            defer { host.finish() }
            let wrapper = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("wrapper"))?.native as? WebElement)
            let bar = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("bar"))?.native as? WebElement)
            let native = try XCTUnwrap(bar.view as? WebBottomToolbar)
            host.settle { (try? self.box(native, "width")) == 760 }
            let wide = [bar, wrapper].map { $0.measured(width: nil, height: nil).size.width }
            XCTAssertTrue(wide.allSatisfy { $0 > 250 }, "full actions together: \(wide)")
            width.wrappedValue = 80
            host.settle { (try? self.box(native, "width")) == 80 }
            let before = try WebBrowser.evaluate("[...e.querySelectorAll('.stateui-bar-group, .stateui-bar-actions > button')].map(b => b.hidden).join(',')", on: native.node)
            XCTAssertTrue(try WebBrowser.truth("!e.hidden", on: native.more.node), "the crowded bar offers More")
            let narrow = [bar, wrapper].map { $0.measured(width: nil, height: nil).size.width }
            XCTAssertEqual(narrow, wide, "a layout measures its actions even while the bar folds them into More")
            XCTAssertEqual(try WebBrowser.evaluate("[...e.querySelectorAll('.stateui-bar-group, .stateui-bar-actions > button')].map(b => b.hidden).join(',')", on: native.node), before)
        }
    }

    /// A SEARCH IS A FIELD AMONG THE STRIP'S ACTIONS, in the room they leave; with none it folds into its magnifier,
    /// which opens it across the strip holding the keyboard until it lets it go empty; one that always collapses is its
    /// magnifier however wide the strip.
    func testASearchTakesTheRoomLeftOrFolds() throws {
        let (query, wide) = (State(wrappedValue: ""), State(wrappedValue: 600.0))
        let collapse = State(wrappedValue: SearchCollapse.automatic)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Add") {}.id("add")
                    SearchField(query.projectedValue).collapses(collapse.wrappedValue).id("search")
                    Button("Sort") {}.id("sort")
                }.id("bar")
            }.width(wide.wrappedValue)
        }
        defer { host.finish() }
        let native = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        let standing = { native.search.standing }
        host.settle { standing() == .field && (try? self.box(native, "width")) == 600 }
        XCTAssertEqual(standing(), .field)
        let order = try WebBrowser.evaluate("""
            (() => { const at = (q) => e.querySelector(q).getBoundingClientRect(), f = at('input[type=search]');
              const b = [...e.querySelectorAll('button')].filter((b) => /Add|Sort/.test(b.textContent)).map((b) => b.getBoundingClientRect());
              return [b[0].right <= f.left, f.right <= b[1].left, f.width > 300].join(); })()
            """, on: native.node)
        XCTAssertEqual(order, "true,true,true", "Add before it, Sort after it, the free room its own")

        wide.wrappedValue = 220
        host.settle { standing() == .folded }
        XCTAssertEqual(standing(), .folded)
        XCTAssertTrue(try WebBrowser.truth("e.querySelector('input[type=search]').offsetParent === null", on: native.node))

        try WebBrowser.run("e.querySelector('button[aria-label=Search]').click()", on: native.node)
        host.settle { standing() == .opened }
        XCTAssertEqual(standing(), .opened)
        XCTAssertTrue(
            try WebBrowser.truth("e.querySelector('input[type=search]').getBoundingClientRect().width > 170", on: native.node),
            "across the strip")
        XCTAssertTrue(try WebBrowser.truth("document.activeElement === e.querySelector('input[type=search]')", on: native.node))

        try WebBrowser.run("document.activeElement.blur()", on: native.node)
        host.settle { standing() == .folded }
        XCTAssertEqual(standing(), .folded, "let go empty, it folds again")

        wide.wrappedValue = 600
        host.settle { standing() == .field }
        XCTAssertEqual(standing(), .field, "room again")
        collapse.wrappedValue = .always
        host.settle { standing() == .folded }
        XCTAssertEqual(standing(), .folded, "always its magnifier")
    }

    private func box(_ view: WebDOMView, _ side: String) throws -> Double {
        try WebBrowser.number("e.getBoundingClientRect().\(side)", on: view.node) ?? 0
    }

    func testALoneTrailingActionStandsAtTheLeftWhenReadRightToLeft() throws {
        let host = WebRuntime.running {
            Toolbar { Button("Share") {} }.layoutDirection(.rightToLeft).width(400)
        }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        let button = try XCTUnwrap(bar.buttons.values.first)
        host.settle { (try? self.box(button, "width")) ?? 0 > 0 }
        let inset = try XCTUnwrap(WebBrowser.number("parseFloat(getComputedStyle(e).paddingLeft)", on: bar.node))
        XCTAssertEqual(try box(button, "left"), try box(bar, "left") + inset, accuracy: 0.5)
    }

    /// READ RIGHT TO LEFT ITS LEADING ACTION STANDS AT THE RIGHT, the reading's start.
    func testReadRightToLeftItsLeadingActionStandsAtTheRight() throws {
        let host = WebRuntime.running { RightToLeftPage() }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        // How far the leading run's middle stands right of the bar's.
        let leadingRight = """
            (() => { const r = e.querySelector('.stateui-bar-actions[data-edge="start"]').getBoundingClientRect(),
              b = e.getBoundingClientRect(); return (r.left + r.width / 2) - (b.left + b.width / 2) })()
            """
        host.settle { (try? self.box(bar, "width")).map { $0 > 0 } == true }

        XCTAssertGreaterThan(try XCTUnwrap(WebBrowser.number(leadingRight, on: bar.node)), 0, "the leading action at the right")
    }

    /// IT STANDS IN ITS LAYOUT AS WIDE AS ITS ROOM, between the words above it and below, its two items on it; it
    /// wears its ground and its color; holding nothing it takes no room, and its items given back stand again.
    func testItStandsInItsLayoutWearsItsLookAndLeavesWhileEmpty() throws {
        WebRuntime.shared?.finish()
        let holds = State(wrappedValue: true)
        let host = WebRuntime.running { EditorPage(holds: holds) }
        for _ in 0..<5 { host.step() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        let texts = host.views(WebTextView.self)

        XCTAssertEqual(try box(bar, "width"), 400, accuracy: 1, "as wide as its room")
        XCTAssertGreaterThan(try box(bar, "height"), 30)
        XCTAssertEqual(texts.count, 2)
        XCTAssertLessThanOrEqual(try box(texts[0], "bottom"), try box(bar, "top") + 0.5)
        XCTAssertGreaterThanOrEqual(try box(texts[1], "top"), try box(bar, "bottom") - 0.5)
        XCTAssertEqual(bar.buttons.count, 2)
        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(e).backgroundColor", on: bar.node), "rgb(0, 0, 128)")
        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(e).color", on: bar.node), "rgb(255, 255, 255)")

        let standing = try box(texts[1], "top")
        holds.wrappedValue = false
        for _ in 0..<5 { host.step() }
        XCTAssertFalse(bar.holdsItems)
        XCTAssertFalse(bar.isShown, "holding nothing, it stands not shown")
        XCTAssertEqual(try box(bar, "height"), 0, accuracy: 0.5, "and takes no room")
        XCTAssertLessThan(try box(texts[1], "top"), standing, "what stood under it closes up")
        // The words under it travel to their new place over the frames that follow.
        for _ in 0..<300 {
            guard abs(try box(texts[1], "top") - box(texts[0], "bottom") - 10) > 0.5 else { break }
            host.step()
        }
        XCTAssertEqual(
            try box(texts[1], "top") - box(texts[0], "bottom"), 10, accuracy: 0.5, "no room and no spacing of its own")

        holds.wrappedValue = true
        for _ in 0..<5 { host.step() }
        XCTAssertGreaterThan(try box(bar, "height"), 30)
        XCTAssertEqual(bar.buttons.count, 2)
    }

    /// A BAR'S GROUND STANDS WHILE IT IS GIVEN ONE, ITS VIEW'S OWN BACKGROUND WHERE IT IS NOT - whichever was
    /// written last.
    func testABarsGroundStandsOverItsViewsBackground() throws {
        WebRuntime.shared?.finish()
        let painted = State(wrappedValue: false)
        let host = WebRuntime.running { GroundPage(painted: painted) }
        for _ in 0..<5 { host.step() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        let ground = { try WebBrowser.evaluate("getComputedStyle(e).backgroundColor", on: bar.node) }
        XCTAssertEqual(try ground(), "rgb(255, 0, 0)", "its view's background")

        painted.wrappedValue = true
        for _ in 0..<5 { host.step() }
        XCTAssertTrue(host.views(WebBottomToolbar.self).first === bar, "the same bar")
        XCTAssertEqual(try ground(), "rgb(0, 0, 128)", "the bar's ground over it")

        painted.wrappedValue = false
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try ground(), "rgb(255, 0, 0)", "the background again")
    }

    /// HIDDEN BY ITS OWNER IT STAYS HIDDEN, whatever its items do: what it holds is not what says whether it shows.
    /// Reduced motion hides it at once, as its state turns, rather than after its fade.
    func testHiddenItStaysHiddenAsItsItemsChange() throws {
        WebRuntime.shared?.finish()
        let (shown, holds) = (State(wrappedValue: true), State(wrappedValue: true))
        let host = WebRuntime.running(reducesMotion: true) { HiddenPage(shown: shown, holds: holds) }
        for _ in 0..<5 { host.step() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        XCTAssertTrue(try WebBrowser.truth("e.checkVisibility()", on: bar.node))

        shown.wrappedValue = false
        for _ in 0..<5 { host.step() }
        XCTAssertFalse(try WebBrowser.truth("e.checkVisibility()", on: bar.node), "hidden as its owner says")

        holds.wrappedValue = false
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(bar.buttons.count, 1)
        XCTAssertFalse(try WebBrowser.truth("e.checkVisibility()", on: bar.node), "its items changing show it no more")
    }

    /// A SEARCH WITH NOTHING AFTER IT FOLDS AS ONE AMONG ACTIONS DOES: where its field would stand past the strip's end,
    /// or over an action at its start, it is its magnifier.
    func testASearchAtTheStripsEndFoldsWhereItDoesNotFit() throws {
        for start in [false, true] {
            let host = WebRuntime.running(reducesMotion: true) {
                VStack {
                    Toolbar {
                        if start { Button("Add an entry") {}.placement(at: .start) } else { Button("Add an entry") {} }
                        SearchField(State(wrappedValue: "").projectedValue)
                    }
                }.width(200)
            }
            defer { host.finish() }
            let native = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
            host.settle { (try? self.box(native, "width")) == 200 }
            for _ in 0..<5 { host.step() }
            XCTAssertEqual(native.search.standing, .folded, "no room for a field, the action at the start: \(start)")
        }
    }

    func testAFoldedSearchTakesInputOnlyWhenItsFieldDoes() throws {
        let enabled = State(wrappedValue: false)
        let query = State(wrappedValue: "")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    SearchField(query.projectedValue).collapses(.always).isEnabled(enabled.wrappedValue)
                }.width(400)
            }
        }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        host.settle { bar.search.standing == .folded }
        let button = bar.search.button.node
        for value in [false, true, false] {
            enabled.wrappedValue = value
            host.step()
            XCTAssertEqual(try WebBrowser.truth("!e.disabled", on: button), value, "the magnifier")
            if !value {
                try WebBrowser.run("e.click()", on: button)
                host.step()
                XCTAssertEqual(bar.search.standing, .folded, "a disabled search stays folded")
            }
        }
    }

    /// The program can begin and end a query while nothing else on the page changes.
    func testAFoldedSearchFollowsTheProgramsWords() throws {
        let query = State(wrappedValue: "")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Add") {}
                    SearchField(query.projectedValue).collapses(.always)
                }.width(400)
            }
        }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        host.settle { bar.search.standing == .folded }
        XCTAssertEqual(bar.search.standing, .folded)

        query.wrappedValue = "rain"
        host.settle { bar.search.standing == .opened }
        XCTAssertEqual(bar.search.standing, .opened, "the program's nonempty query is visible")
        let field = try XCTUnwrap(bar.search.field)
        XCTAssertEqual(WebRelay.value(of: field.node), "rain")

        query.wrappedValue = ""
        host.settle { bar.search.standing == .folded }
        XCTAssertEqual(bar.search.standing, .folded, "empty and without the keyboard")
    }

    func testABarPickerFallsBackToItsSelectedWords() throws {
        let selected = State(wrappedValue: "Home")
        let host = WebRuntime.running {
            Toolbar {
                Picker(["Home", "Search"], selection: selected.projectedValue) {
                    Label($0, icon: "no_such_picture.png")
                }
            }.width(500)
        }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        let button = try XCTUnwrap(bar.buttons.values.first)
        let visible = """
            [...e.querySelectorAll('span')].some(s =>
                !s.hidden && s.textContent === 'Home')
            """
        host.settle { (try? WebBrowser.truth(visible, on: button.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(visible, on: button.node),
                      "the missing picture hid the selected value")
    }

    /// A search standing open with its words is still open as the user takes the last one off, and folds as it lets the keyboard go.
    func testClearingAPrefilledSearchKeepsItsKeyboard() throws {
        let query = State(wrappedValue: "a")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Clear") { query.wrappedValue = "" }
                        .isEnabled(!query.wrappedValue.isEmpty)
                    SearchField(query.projectedValue)
                        .collapses(.always)
                        .id("search")
                }.width(400)
            }
        }
        defer { host.finish() }

        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        host.settle { bar.search.standing == .opened }
        XCTAssertEqual(bar.search.standing, .opened)

        let field = try XCTUnwrap(bar.search.field)
        let clear = try XCTUnwrap(bar.buttons.values.first)
        try WebBrowser.run("e.focus(); e.setSelectionRange(1, 1)",
                           on: field.node)
        XCTAssertTrue(WebRelay.holdsFocus(field.node))

        WebBrowser.ask([("key", .words("Backspace"))])
        host.settle {
            query.wrappedValue.isEmpty &&
            (try? WebBrowser.truth("e.disabled", on: clear.node)) == true
        }
        XCTAssertEqual(query.wrappedValue, "")
        XCTAssertTrue(try WebBrowser.truth("e.disabled", on: clear.node))
        XCTAssertEqual(bar.search.standing, .opened,
                       "clearing the query folded a search still being edited")
        XCTAssertTrue(WebRelay.holdsFocus(field.node),
                      "the field lost the keyboard at the last character")

        query.wrappedValue = "rain"
        host.settle { WebRelay.value(of: field.node) == "rain" }
        WebBrowser.ask([("key", .words("Escape"))])
        host.settle { bar.search.standing == .folded }
        XCTAssertEqual(query.wrappedValue, "")
        XCTAssertFalse(WebRelay.holdsFocus(field.node))
        XCTAssertEqual(bar.search.standing, .folded)
    }

    func testAnOpenedSearchClosesAfterFocusHasMovedElsewhere() throws {
        let query = State(wrappedValue: "rain")
        let host = WebRuntime.running(reducesMotion: true) {
            Toolbar { SearchField(query.projectedValue).collapses(.always) }.width(320)
        }
        defer { host.finish() }
        let search = try XCTUnwrap(host.views(WebBottomToolbar.self).first?.search)
        host.settle { search.standing == .opened }
        let field = try XCTUnwrap(search.field)
        try WebBrowser.run("e.focus(); document.body.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true }))",
                           on: field.node)
        XCTAssertFalse(WebRelay.holdsFocus(field.node))
        XCTAssertEqual(query.wrappedValue, "rain")
        XCTAssertEqual(search.standing, .opened)
        let closeFits = """
            (() => {
              const button = e.getBoundingClientRect();
              const field = e.parentElement.querySelector('input').getBoundingClientRect();
              const y = button.top + button.height / 2;
              const glyph = getComputedStyle(e, '::before');
              return button.height >= 24 && button.width === button.height
                && glyph.maskImage !== 'none' && glyph.maskPosition === '50% 50%'
                && glyph.width === glyph.height && getComputedStyle(e).alignItems === 'center'
                && button.top - field.top >= 5 && field.bottom - button.bottom >= 5
                && field.right - button.right >= 5
                && document.elementFromPoint(field.right - 3, y) === e;
            })()
            """
        XCTAssertTrue(try WebBrowser.truth(closeFits, on: search.close.node),
                      "Close leaves room inside the field and still takes taps near its edge")
        try WebBrowser.run("e.click()", on: search.close.node)
        host.settle { search.standing == .folded }
        XCTAssertEqual(query.wrappedValue, "")
        XCTAssertEqual(search.standing, .folded)
    }

    /// AN OPENED SEARCH STANDS WITHIN ITS TOOLBAR, however narrow: a field in a page's room asks for a least width of its own.
    func testAnOpenedSearchFitsInsideANarrowToolbar() throws {
        let query = State(wrappedValue: "a")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    SearchField(query.projectedValue).collapses(.always)
                }.width(180)
            }
        }
        defer { host.finish() }

        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        host.settle {
            bar.search.standing == .opened &&
            (try? self.box(bar, "width")) == 180
        }
        XCTAssertEqual(bar.search.standing, .opened)
        XCTAssertEqual(try box(bar, "width"), 180)

        let inside = """
            (() => {
              const b = e.getBoundingClientRect();
              const f = e.querySelector('input[type=search]').getBoundingClientRect();
              return f.width > 0 && f.left >= b.left - 0.5 &&
                f.right <= b.right + 0.5;
            })()
            """
        XCTAssertTrue(try WebBrowser.truth(inside, on: bar.node),
                      "the opened field is wider than its toolbar")
    }

    /// A BUTTON KEEPS THE KEYBOARD as an action at the toolbar's other end changes: each group keeps its end.
    func testChangingTheOtherEndKeepsTheFocusedButton() throws {
        let enabled = State(wrappedValue: false)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Edit") {}.placement(at: .start)
                    Button("Save") {}.isEnabled(enabled.wrappedValue)
                }.width(500)
            }
        }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        let edit = "e.querySelector('button[aria-label=Edit]')"
        let focused = "document.activeElement === \(edit)"
        try WebBrowser.run("\(edit).focus()", on: bar.node)
        XCTAssertTrue(try WebBrowser.truth(focused, on: bar.node))

        enabled.wrappedValue = true
        let changed = "!e.querySelector('button[aria-label=Save]').disabled"
        host.settle { (try? WebBrowser.truth(changed, on: bar.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(changed, on: bar.node))
        XCTAssertTrue(try WebBrowser.truth(focused, on: bar.node),
                      "enabling Save took the keyboard from Edit")
    }

    /// A BUTTON KEEPS THE KEYBOARD as a group comes before its own on a bar - a toolbar in content, the window's bar: each
    /// group keeps the view standing for it.
    func testAGroupComingBeforeKeepsTheFocusedButton() throws {
        for onTheWindowsBar in [false, true] {
            let more = State(wrappedValue: false)
            let host = WebRuntime.running(reducesMotion: true) {
                if onTheWindowsBar {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").pageTitle("Page").toolbar {
                            if more.wrappedValue { ToolbarGroup { Button("New") {} }.placement(at: .start).id("new") }
                            ToolbarGroup { Button("Save") {}.id("save") }.id("end")
                        }
                    } destination: { _ in Text("Next") }
                } else {
                    VStack {
                        Toolbar {
                            if more.wrappedValue { ToolbarGroup { Button("New") {} }.placement(at: .start).id("new") }
                            ToolbarGroup { Button("Save") {}.id("save") }.id("end")
                        }.width(500)
                    }
                }
            }
            defer { host.finish() }
            let save = "document.querySelector('button[aria-label=Save]')"
            host.settle { (try? WebBrowser.truth("!!\(save)", on: 0)) == true }
            try WebBrowser.run("\(save).focus()", on: 0)
            let focused = "document.activeElement === \(save)"
            XCTAssertTrue(try WebBrowser.truth(focused, on: 0))

            more.wrappedValue = true
            let came = "!!document.querySelector('button[aria-label=New]')"
            host.settle { (try? WebBrowser.truth(came, on: 0)) == true }
            XCTAssertTrue(try WebBrowser.truth(came, on: 0))
            XCTAssertTrue(try WebBrowser.truth(focused, on: 0), "a new group took the keyboard, window's bar \(onTheWindowsBar)")
        }
    }

    /// WHAT STAYS ON A BAR IS NOT TAKEN OUT as a group, or a button beside it, goes: a press on it goes on.
    func testWhatStaysOnABarIsNotTakenOutAsAnotherGoes() throws {
        for onTheWindowsBar in [false, true] {
            let full = State(wrappedValue: true)
            let host = WebRuntime.running(reducesMotion: true) {
                if onTheWindowsBar {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Page").pageTitle("Page").toolbar {
                            if full.wrappedValue { ToolbarGroup { Button("New") {} }.id("new") }
                            ToolbarGroup {
                                if full.wrappedValue { Button("Copy") {}.id("copy") }
                                Button("Save") {}.id("save")
                            }.id("end")
                        }
                    } destination: { _ in Text("Next") }
                } else {
                    VStack {
                        Toolbar {
                            if full.wrappedValue { ToolbarGroup { Button("New") {} }.id("new") }
                            ToolbarGroup {
                                if full.wrappedValue { Button("Copy") {}.id("copy") }
                                Button("Save") {}.id("save")
                            }.id("end")
                        }.width(500)
                    }
                }
            }
            defer { host.finish() }
            let there = { (name: String) in (try? WebBrowser.truth("!!document.querySelector('button[aria-label=\(name)]')", on: 0)) == true }
            host.settle { there("New") && there("Copy") && there("Save") }
            try WebBrowser.run("""
                const save = document.querySelector('button[aria-label=Save]');
                window.barMoves = 0;
                new MutationObserver((all) => all.forEach((each) => {
                  if ([...each.removedNodes].some((gone) => gone.contains(save))) window.barMoves++;
                })).observe(document.body, { childList: true, subtree: true });
                """, on: 0)
            defer { try? WebBrowser.run("delete window.barMoves", on: 0) }

            full.wrappedValue = false
            host.settle { !there("New") && !there("Copy") }
            XCTAssertFalse(there("New") || there("Copy"))
            XCTAssertEqual(try WebBrowser.number("window.barMoves", on: 0), 0, "Save was taken out, window's bar \(onTheWindowsBar)")
        }
    }

    /// WHAT STAYS ON A TOOLBAR IS NOT TAKEN OUT as the room before it goes.
    func testWhatStaysOnAToolbarIsNotTakenOutAsRoomBeforeItGoes() throws {
        let spaced = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    if spaced.wrappedValue { Spacer() }
                    ToolbarGroup { Button("Save") {}.id("save") }.id("end")
                }.width(500)
            }
        }
        defer { host.finish() }
        let room = { (try? WebBrowser.truth("!!document.querySelector('.stateui-bar-room')", on: 0)) == true }
        host.settle { room() }
        XCTAssertTrue(room())
        try WebBrowser.run("""
            const save = document.querySelector('button[aria-label=Save]');
            window.barMoves = 0;
            new MutationObserver((all) => all.forEach((each) => {
              if ([...each.removedNodes].some((gone) => gone.contains(save))) window.barMoves++;
            })).observe(document.body, { childList: true, subtree: true });
            """, on: 0)
        defer { try? WebBrowser.run("delete window.barMoves", on: 0) }

        spaced.wrappedValue = false
        host.settle { !room() }
        XCTAssertFalse(room())
        XCTAssertEqual(try WebBrowser.number("window.barMoves", on: 0), 0, "Save was taken out as the room before it went")
    }

    /// WHAT STAYS ON A TOOLBAR IS NOT TAKEN OUT as the search before it goes.
    func testSaveStaysInThePageAsTheSearchBeforeItGoes() throws {
        let searching = State(wrappedValue: true)
        let query = State(wrappedValue: "")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    if searching.wrappedValue {
                        SearchField(query.projectedValue).id("search")
                    }
                    ToolbarGroup {
                        Button("Save") {}.id("save")
                    }.id("end")
                }.width(500)
            }
        }
        defer { host.finish() }

        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        host.settle { bar.search.field != nil }
        XCTAssertNotNil(bar.search.field)
        try WebBrowser.run("""
            const save = e.querySelector('button[aria-label=Save]');
            window.saveMoves = 0;
            new MutationObserver(records => records.forEach(record => {
              if ([...record.removedNodes].some(n => n.contains(save)))
                window.saveMoves++;
            })).observe(e, {childList:true, subtree:true});
            """, on: bar.node)
        defer { try? WebBrowser.run("delete window.saveMoves") }

        searching.wrappedValue = false
        host.settle { bar.search.field == nil }
        host.step()
        XCTAssertNil(bar.search.field)
        XCTAssertEqual(try WebBrowser.number("window.saveMoves", on: 0), 0,
                       "Save was taken out as the search before it went")
    }

    /// A toolbar saying no look stands as one saying `.automatic`, and saying the room between its groups changes no look.
    func testAnUnwrittenToolbarLookIsAutomatic() throws {
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar { Button("A") {} }
                Toolbar { Button("B") {} }.barItemLook(.automatic)
                Toolbar { Button("C") {} }.barGroupSpacing(12)
            }
        }
        defer { host.finish() }

        let looks = """
            [...document.querySelectorAll('.stateui-toolbar')]
              .map(b => b.dataset.barItemLook ?? 'glass').join('|')
            """
        host.settle { host.views(WebBottomToolbar.self).count == 3 }
        XCTAssertEqual(try WebBrowser.evaluate(looks, on: 0),
                       "plain|plain|plain",
                       "spacing alone must not change the look")
    }

    /// Another room between a toolbar's groups, from a state alone, fits it again: with more, what has no room steps behind
    /// More; with less, it comes back.
    func testAnotherRoomBetweenItsGroupsFitsAToolbarAgain() throws {
        let gap = State(wrappedValue: 4.0)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    ["A", "B", "C", "D", "E", "F"].map { Button($0) {} }
                }
                .barGroupSpacing(gap.projectedValue)
                .width(340)
            }
        }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)

        host.settle { WebRelay.size(of: bar.node).width == 340 && !bar.more.isShown }
        XCTAssertFalse(bar.more.isShown, "all six fit")

        gap.wrappedValue = 40
        host.settle { bar.more.isShown }
        XCTAssertTrue(bar.more.isShown, "what has no room is behind More")
        XCTAssertFalse(WebRelay.crowded(bar.node), "nothing stands past the bar")

        gap.wrappedValue = 4
        host.settle { !bar.more.isShown }
        XCTAssertFalse(bar.more.isShown, "all six fit again")
    }


    /// A search in a toolbar in content stands as one on the window's bar does - its words the bar's, as tall as the buttons, no
    /// border of a page's field - and shows where the keyboard is.
    func testASearchInContentWearsItsBarsColorsAndKeepsItsFocusRing() throws {
        let query = State(wrappedValue: "")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    SearchField(query.projectedValue)
                }
                .barBackground(.color(.navy))
                .barForegroundColor(.white)
                .width(400)
            }
        }
        defer { host.finish() }

        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        host.settle { bar.search.standing == .field }
        let field = try XCTUnwrap(bar.search.field)

        let look = """
            (() => {
              const s = getComputedStyle(e);
              const bar = getComputedStyle(e.closest('.stateui-toolbar'));
              return [s.color === bar.color, s.minHeight,
                      s.borderTopWidth].join('|');
            })()
            """
        XCTAssertEqual(try WebBrowser.evaluate(look, on: field.node),
                       "true|42px|0px")

        try WebBrowser.run("e.style.transition = 'none'; e.focus()",
                           on: field.node)
        XCTAssertTrue(try WebBrowser.truth(
            "document.activeElement === e && e.matches(':focus-visible')",
            on: field.node))
        XCTAssertNotEqual(try WebBrowser.evaluate(
            "getComputedStyle(e).boxShadow", on: field.node), "none",
            "the focused search has no ring")
    }

    /// A press begun on a bar's item and let go beside it is over: what its style says while pressed goes.
    func testLeavingAPressedSettingRestoresItsOnBackground() throws {
        let on = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Toggle("Lock", isOn: on.projectedValue)
                        .controlState(.on) { $0.background(.green) }
                        .controlState(.pressed) { $0.background(.red) }
                }
                .width(340)
            }
        }
        defer { host.finish() }

        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        let button = try XCTUnwrap(bar.buttons.values.first)
        try WebBrowser.run("e.style.transition = 'none'", on: button.node)
        let ground = {
            try? WebBrowser.evaluate(
                "getComputedStyle(e).backgroundColor", on: button.node)
        }
        host.settle { ground() == "rgb(0, 128, 0)" }
        XCTAssertEqual(ground(), "rgb(0, 128, 0)")

        try WebBrowser.run("""
            e.dispatchEvent(new PointerEvent('pointerdown', {
              pointerId: 7, pointerType: 'mouse', isPrimary: true,
              bubbles: true, button: 0, buttons: 1
            }))
            """, on: button.node)
        host.settle { ground() == "rgb(255, 0, 0)" }
        XCTAssertEqual(ground(), "rgb(255, 0, 0)")

        try WebBrowser.run("""
            e.dispatchEvent(new PointerEvent('pointerleave', {
              pointerId: 7, pointerType: 'mouse', isPrimary: true, buttons: 1
            }));
            document.body.dispatchEvent(new PointerEvent('pointerup', {
              pointerId: 7, pointerType: 'mouse', isPrimary: true,
              bubbles: true, button: 0, buttons: 0
            }))
            """, on: button.node)
        host.settle { ground() == "rgb(0, 128, 0)" }
        XCTAssertTrue(on.wrappedValue)
        XCTAssertEqual(ground(), "rgb(0, 128, 0)",
                       "the mouse was let go away from the setting")
    }

    /// An action standing in one group with long words keeps its own words whole: the words beside it shorten alone.
    func testAnActionGroupedWithLongWordsKeepsItsOwnWhole() throws {
        let status = String(repeating: "Synchronizing documents ", count: 8)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    ToolbarGroup {
                        Text(status)
                        Button("Synchronize now") {}
                    }
                }
                .width(340)
            }
        }
        defer { host.finish() }
        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        let whole = """
            (() => {
              const button = e.querySelector('button[aria-label="Synchronize now"]');
              const label = e.querySelector('.stateui-bar-label > span');
              if (!button || !label || button.closest('[hidden]')) return 'behind More';
              const b = button.getBoundingClientRect();
              const w = [...button.querySelectorAll('span')].pop().getBoundingClientRect();
              return [w.left >= b.left - 0.5 && w.right <= b.right + 0.5,
                      label.scrollWidth > label.clientWidth].join();
            })()
            """
        host.settle { (try? WebBrowser.evaluate(whole, on: bar.node)) == "true,true" }
        XCTAssertEqual(try WebBrowser.evaluate(whole, on: bar.node), "true,true")
        XCTAssertFalse(bar.more.isShown)
    }

    /// A search stands down to its least width before it folds to its magnifier, wherever it is written among the actions.
    func testASearchStandsDownToItsLeastWidth() throws {
        for leads in [true, false] {
            let (query, width) = (State(wrappedValue: ""), State(wrappedValue: 400.0))
            let host = WebRuntime.running(reducesMotion: true) {
                VStack {
                    Toolbar {
                        if !leads { Button("Clear") {}.placement(at: .start) }
                        SearchField(query.projectedValue)
                        if leads { Button("Clear") {} }
                    }
                    .width(width.wrappedValue)
                }
            }
            defer { host.finish() }
            let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
            host.settle { bar.search.standing == .field }
            var least = Double.infinity
            while width.wrappedValue > 180 {
                width.wrappedValue -= 4
                host.settle { WebRelay.size(of: bar.node).width == width.wrappedValue }
                guard bar.search.standing == .field, let field = bar.search.field else { break }
                least = min(least, WebRelay.size(of: field.node).width)
            }
            XCTAssertLessThan(least, 166, "the field folded while it was wider than it may be, leading: \(leads)")
            XCTAssertGreaterThan(least, 155, "leading: \(leads)")
        }
    }

}
