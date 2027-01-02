// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// The keyboard in a strip of tabs and in a menu: the arrows go from one to the next, Home and End to the ends, a tab
/// chosen as the keyboard reaches it. The browser takes the keys, so the suite runs it in a browser
/// (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebKeyboardTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    private func press(_ key: String, _ host: WebRuntime) {
        WebBrowser.ask([("key", .words(key))])
        for _ in 0..<3 { host.step() }
    }

    /// THE KEYS THAT SCROLL A PAGE SCROLL IT BEFORE ANYTHING IS PRESSED, and from a button over it: the page is a scroller
    /// inside the window, which the browser scrolls only once the user is in it. A page beside it and a field keep theirs.
    func testTheScrollingKeysReachThePageAtOnce() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            ScrollView {
                VStack {
                    TextField(State(wrappedValue: "Ada").projectedValue).id("field")
                    ForEach(0..<80) { Text("Line \($0)").height(30) }
                }
            }
            .safeAreaInset(edge: .top) { Button("Menu") {}.id("menu") }
        }
        host.step()
        let page = try XCTUnwrap(host.views(WebScrollView.self).first)
        func offset() throws -> Double { try XCTUnwrap(WebBrowser.number("e.scrollTop", on: page.node)) }
        func press(_ key: String, until settled: (Double) -> Bool) throws -> Double {
            WebBrowser.ask([("key", .words(key))])
            host.settle { (try? offset()).map(settled) ?? false }
            return try offset()
        }
        let screen = try XCTUnwrap(WebBrowser.number("e.clientHeight", on: page.node))
        let reach = try XCTUnwrap(WebBrowser.number("e.scrollHeight - e.clientHeight", on: page.node))

        try WebBrowser.run("document.activeElement?.blur()")
        let paged = try press("PageDown") { screen * 0.8 < $0 }
        XCTAssertTrue(screen * 0.8 < paged && paged <= screen, "a page on: \(paged) of \(screen)")
        XCTAssertGreaterThan(try press("Space") { paged + screen * 0.8 < $0 }, paged + screen * 0.8, "the space bar a page more")
        XCTAssertEqual(try press("End") { reach - 1 <= $0 }, reach, accuracy: 1, "to the end")
        XCTAssertEqual(try press("Home") { $0 == 0 }, 0, "and back to the start")

        let menu = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("menu"))?.native as? WebElement)?.view)
        try WebBrowser.run("e.focus()", on: menu.node)
        XCTAssertGreaterThan(try press("PageDown") { screen * 0.8 < $0 }, screen * 0.8, "from a button over the page")
        host.finish()
    }

    /// An Enter that commits an input method's words submits nothing - Safari tells it as the key of number 229 -
    /// and an Enter after it submits the field.
    func testAnEnterEndingACompositionSubmitsNothing() throws {
        WebRuntime.shared?.finish()
        var submitted = 0
        let words = State(wrappedValue: "")
        let host = WebRuntime.running { TextField(words.projectedValue).onSubmitted { submitted += 1 } }
        host.step()
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)

        try WebBrowser.run("e.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', isComposing: true }))", on: field.node)
        try WebBrowser.run("e.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', keyCode: 229 }))", on: field.node)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(submitted, 0, "an input method's Enter submitted the field")

        try WebBrowser.run("e.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter' }))", on: field.node)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(submitted, 1)
        host.finish()
    }

    /// A key pressed while an input method composes the field's words is the input method's - Safari tells it as the
    /// key of number 229 - though the field names it; once the words are committed the field takes it.
    func testAKeyWhileWordsAreComposedIsTheInputMethods() throws {
        WebRuntime.shared?.finish()
        var taken: [Key] = []
        let host = WebRuntime.running { TextField("").onKeyPressed([.downArrow]) { taken.append($0.key) } }
        host.step()
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("e.querySelector('input, textarea')?.focus() ?? e.focus()", on: field.node)
        host.step()

        let input = "(e.querySelector('input, textarea') ?? e)"
        try WebBrowser.run("\(input).dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', isComposing: true, bubbles: true, cancelable: true }))", on: field.node)
        try WebBrowser.run("\(input).dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', keyCode: 229, bubbles: true, cancelable: true }))", on: field.node)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(taken, [], "the field took a key the input method composes with")

        try WebBrowser.run("\(input).dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true, cancelable: true }))", on: field.node)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(taken, [.downArrow])
        host.finish()
    }

    /// A menu that closes gives the keyboard back to what held it as the menu opened, not to the page's body.
    func testAClosedMenuGivesTheKeyboardBack() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running { Menu("Share") { Button("Mail") } }
        host.step()
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        try WebBrowser.run("e.focus(); e.click()", on: button.node)
        for _ in 0..<3 { host.step() }
        XCTAssertTrue(try WebBrowser.truth("!!document.querySelector('.stateui-menu:popover-open')", on: 0), "the menu open")

        try WebBrowser.run("document.querySelector('.stateui-menu:popover-open').hidePopover()")
        for _ in 0..<3 { host.step() }
        XCTAssertTrue(try WebBrowser.truth("document.activeElement === e", on: button.node), "the keyboard back on the button")
        host.finish()
    }

    func testADraggableButtonLeavesItsMousePressAvailableToTheBrowserAndReturnsTheEditorFocusAtRelease() throws {
        let area = LocalDrag<Int>(), words = State(wrappedValue: "editing")
        let host = WebRuntime.running {
            ZStack {
                VStack {
                    TextEditor(words.projectedValue)
                    Button("Move") {}.dragValue(1, in: area)
                }
            }
            .onLocalDropUpdated(in: area) { _ in }
        }
        defer { host.finish() }
        host.step()
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        try WebBrowser.run("document.querySelector('textarea').focus()", on: button.node)
        let took = try WebBrowser.truth("e.dispatchEvent(new MouseEvent('mousedown', { bubbles: true, cancelable: true }))", on: button.node)
        XCTAssertTrue(took, "the mouse press is available to start the browser's own drag")
        try WebBrowser.run("e.focus()", on: button.node)
        XCTAssertTrue(try WebBrowser.truth("document.activeElement === e", on: button.node),
                      "taking the focus back during the press would cancel the native drag")
        try WebBrowser.run("e.dispatchEvent(new MouseEvent('mouseup', { bubbles: true }))", on: button.node)
        XCTAssertTrue(try WebBrowser.truth("document.activeElement === document.querySelector('textarea')", on: button.node))
    }

    private func focused() throws -> String {
        try WebBrowser.evaluate("document.activeElement?.textContent ?? ''", on: 0) ?? ""
    }

    func testTheArrowsSelectTheNextTab() throws {
        let host = WebRuntime.running { TabView([0, 1, 2]) { tab in Text("Page \(tab)").pageTitle("Tab \(tab)") } }
        host.step()
        let tabs = try XCTUnwrap(host.views(WebTabView.self).first)
        let strip = ":scope > .stateui-tab-strip > [role=tab]"
        try WebBrowser.run("e.querySelector('\(strip)').focus()", on: tabs.node)

        press("ArrowRight", host)
        XCTAssertEqual(try focused(), "Tab 1")
        XCTAssertEqual(try WebBrowser.evaluate("e.querySelectorAll('\(strip)')[1].ariaSelected", on: tabs.node), "true")
        press("End", host)
        XCTAssertEqual(try focused(), "Tab 2")
        press("Home", host)
        XCTAssertEqual(try focused(), "Tab 0")
        XCTAssertEqual(
            try WebBrowser.evaluate("[...e.querySelectorAll('\(strip)')].map((t) => t.tabIndex).join(' ')", on: tabs.node),
            "0 -1 -1", "the keyboard comes to the selected tab alone")
    }

    func testTheArrowsGoThroughAMenu() throws {
        let host = WebRuntime.running {
            VStack {
                Text("Row").contextMenu {
                    Button("Copy")
                    Button("Cut").isEnabled(false)
                    Button("Paste")
                    MenuToggle("Ruler", isOn: true)
                }
            }
        }
        host.step()
        let row = try XCTUnwrap(host.views(WebTextView.self).first)
        try WebBrowser.run("e.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true }))", on: row.node)
        host.step()

        press("ArrowDown", host)
        XCTAssertEqual(try focused(), "Copy")
        press("ArrowDown", host)
        XCTAssertEqual(try focused(), "Paste", "past the one that cannot be chosen")
        press("ArrowDown", host)
        XCTAssertEqual(try focused(), "Ruler", "a checked one among the others")
        press("ArrowDown", host)
        XCTAssertEqual(try focused(), "Copy", "round to the first")
        press("End", host)
        XCTAssertEqual(try focused(), "Ruler")
    }

    /// The arrows go through a section a heading starts and the picker's rows standing in it as through the menu's
    /// own items - the heading's words passed, as nobody chooses them.
    func testTheArrowsGoThroughAHeadedSectionAndAPickersRows() throws {
        let size = State(wrappedValue: "M")
        let host = WebRuntime.running {
            VStack {
                Text("Row").contextMenu {
                    Button("Copy")
                    Text("Size")
                    Picker(["S", "M"], selection: size.projectedValue)
                    Button("Fit")
                }
            }
        }
        host.step()
        let row = try XCTUnwrap(host.views(WebTextView.self).first)
        try WebBrowser.run("e.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true }))", on: row.node)
        host.step()

        var reached: [String] = []
        for _ in 0..<5 {
            press("ArrowDown", host)
            reached.append(try focused())
        }
        XCTAssertEqual(reached, ["Copy", "S", "M", "Fit", "Copy"], "the heading passed, the rows and the rest reached")
    }

    /// An open menu holds the keyboard though the field it opened from takes the arrows, Enter and Escape itself: the
    /// field's keys are the field's while it holds the keyboard, not a menu's standing over it.
    func testAMenuKeepsItsKeysFromAFieldTakingThem() throws {
        WebRuntime.shared?.finish()
        var taken: [Key] = []
        let host = WebRuntime.running {
            VStack {
                TextField("").onKeyPressed([.downArrow, .upArrow, .return, .escape]) { taken.append($0.key) }
                Text("Row").contextMenu {
                    Button("Copy")
                    Button("Paste")
                }
            }
        }
        host.step()
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("e.querySelector('input, textarea')?.focus() ?? e.focus()", on: field.node)
        host.step()
        let row = try XCTUnwrap(host.views(WebTextView.self).first)
        try WebBrowser.run("e.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true }))", on: row.node)
        host.step()

        press("ArrowDown", host)
        XCTAssertEqual(try focused(), "Copy")
        press("ArrowDown", host)
        XCTAssertEqual(try focused(), "Paste")
        XCTAssertEqual(taken, [], "the page took the menu's keys")
        host.finish()
    }

    /// Return presses the button holding the focus, never the page's main action over it.
    func testReturnPressesTheFocusedButtonBeforeTheMainAction() throws {
        var heard: [String] = []
        let host = WebRuntime.running {
            VStack {
                Button("Cancel") { heard.append("cancel") }.role(.cancel)
                Button("Save") { heard.append("save") }.role(.primary)
            }
        }
        defer { host.finish() }
        let cancel = try XCTUnwrap(host.views(WebButtonView.self).first)
        try WebBrowser.run("e.focus()", on: cancel.node)
        XCTAssertTrue(try WebBrowser.truth(
            "document.activeElement === e", on: cancel.node))

        press("Enter", host)

        XCTAssertEqual(heard, ["cancel"], "Return pressed the wrong button")
    }

    /// An open menu's Return chooses its entry; the page behind hears nothing of it.
    func testReturnChoosesTheMenuEntryBeforeThePagesMainAction() throws {
        var heard: [String] = []
        let host = WebRuntime.running {
            VStack {
                Menu("Export") {
                    Button("PDF") { heard.append("pdf") }
                }
                Button("Save") { heard.append("save") }.role(.primary)
            }
        }
        defer { host.finish() }
        let menu = try XCTUnwrap(host.views(WebButtonView.self).first)
        try WebBrowser.run("e.click()", on: menu.node)
        press("ArrowDown", host)
        XCTAssertEqual(try focused(), "PDF")

        press("Enter", host)

        XCTAssertEqual(heard, ["pdf"], "the page took the menu's Return")
    }

    /// Escape closes the menu standing open; the page's cancel, pressed by it too, waits for the next.
    func testEscapeClosesTheMenuBeforeItCancelsThePage() throws {
        var cancelled = 0
        let host = WebRuntime.running {
            VStack {
                Menu("Export") { Button("PDF") {} }
                Button("Discard") { cancelled += 1 }.role(.cancel)
            }
        }
        defer { host.finish() }
        let menu = try XCTUnwrap(host.views(WebButtonView.self).first)
        try WebBrowser.run("e.click()", on: menu.node)
        host.settle { (try? WebBrowser.truth("!!document.querySelector('.stateui-menu:popover-open')", on: 0)) == true }

        press("Escape", host)
        XCTAssertEqual(cancelled, 0, "the page took the menu's Escape")
        host.settle { (try? WebBrowser.truth("!document.querySelector('.stateui-menu:popover-open')", on: 0)) == true }

        press("Escape", host)
        XCTAssertEqual(cancelled, 1, "with no menu open, Escape is the page's")
    }

    /// A question's Escape answers the question, wherever the focus stands; the page's cancel stays unpressed.
    func testEscapeInAQuestionDoesNotCancelThePage() throws {
        for focus in ["document.querySelector('.stateui-question button').focus()", "document.activeElement.blur()"] {
            var cancelled = 0
            var answered = false
            let host = WebRuntime.running {
                Button("Discard") { cancelled += 1 }.role(.cancel)
            }
            defer { host.finish() }
            let call = HostActCall(
                act: .confirm,
                arguments: [.string(""), .string(""), .string("Continue?"), .string(""), .string("Yes"), .string("No")],
                completion: nil)
            let question = WebQuestion(try XCTUnwrap(HostQuestion(call))) { _ in answered = true }
            question.show()
            defer { if !answered { question.withdraw() } }
            try WebBrowser.run(focus)

            press("Escape", host)

            XCTAssertEqual(cancelled, 0, "the page took the question's Escape: \(focus)")
            XCTAssertTrue(answered, focus)
        }
    }

    /// A sheet of columns in no stack shows no top bar, so an action there takes no shortcut.
    func testAStacklessSheetWithColumnsOffersNoHiddenTopAction() throws {
        var heard = 0
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Under").sheet(
                isPresented: State(wrappedValue: true).projectedValue
            ) {
                SidebarView {
                    Text("Folders")
                } detail: {
                    Text("Draft").toolbar {
                        Button("Save") { heard += 1 }.keyboardShortcut("s")
                    }
                }
            }
        }
        defer { host.finish() }
        host.step()
        let window = try XCTUnwrap(host.runtime.tree.root?.first(type: .window))
        XCTAssertTrue(try WebBrowser.truth(
            "document.querySelector('dialog.stateui-sheet[open] > header').hidden",
            on: 0))
        XCTAssertNil(KeyboardShortcuts.target(
            of: KeyboardShortcut("s"), under: window),
            "the sheet's invisible Save took its shortcut")
    }

    /// A stack in a sheet whose page hides its bar leaves its items out as it does in a window: no word tells the author to add a stack.
    func testAStackHidingItsBarInASheetIsNotToldToAddAStack() throws {
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Under").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Draft").toolbar { Button("Save") {} }.showsNavigationBar(false)
                } destination: { _ in
                    Text("Next")
                }
            }
        }
        defer { host.finish() }
        host.step()
        let window = try XCTUnwrap(host.runtime.tree.root?.first(type: .window))
        let sheet = try XCTUnwrap(host.runtime.tree.presentedSheets(in: window).first)
        XCTAssertFalse(sheet.losesItsItemsInASheet, "the sheet holds a stack already")
    }

    /// Escape closes the context menu open over a sheet; the sheet waits for the next.
    func testEscapeFromAContextMenuKeepsItsSheet() throws {
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Under").sheet(isPresented: shown.projectedValue) {
                Text("Draft").contextMenu {
                    Button("Copy") {}
                }
            }
        }
        defer { host.finish() }

        try WebBrowser.run("""
            document.querySelector('dialog[open] [data-holds-menu]')
              .dispatchEvent(new MouseEvent('contextmenu', {
                bubbles: true, cancelable: true
              }))
            """)
        let menu = ".stateui-menu[popover=manual]:popover-open"
        host.settle {
            (try? WebBrowser.truth(
                "!!document.querySelector('\(menu)')", on: 0)) == true
        }
        XCTAssertTrue(try WebBrowser.truth(
            "!!document.querySelector('\(menu)')", on: 0))

        press("Escape", host)

        XCTAssertTrue(shown.wrappedValue,
                      "one Escape dismissed the menu and the draft sheet")
        XCTAssertFalse(try WebBrowser.truth(
            "!!document.querySelector('\(menu)')", on: 0))

        press("Escape", host)
        XCTAssertFalse(shown.wrappedValue)
    }

    /// An open menu keeps the keys pressed alone, wherever the focus stands, and lets a shortcut held with Shift go on.
    func testAnOpenMenuKeepsBareKeysAndAllowsShiftShortcuts() throws {
        var heard: [String] = []
        let host = WebRuntime.running {
            VStack {
                Menu("Format") { Button("PDF") {} }
                Button("Special") { heard.append("shift") }
                    .keyboardShortcut("s", modifiers: .shift)
                Button("Save") { heard.append("save") }.role(.primary)
            }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        try WebBrowser.run("e.click()", on: button.node)
        try WebBrowser.run("""
            document.activeElement.dispatchEvent(new KeyboardEvent(
              'keydown', { key: 'S', code: 'KeyS', shiftKey: true,
                           bubbles: true, cancelable: true }))
            """)
        host.step()
        XCTAssertEqual(heard, ["shift"], "the menu swallowed Shift+S")

        heard = []
        try WebBrowser.run("document.activeElement.blur()")
        XCTAssertTrue(try WebBrowser.truth(
            "!!document.querySelector('.stateui-menu:popover-open')", on: 0))
        press("Enter", host)
        XCTAssertEqual(heard, [], "the page took Return from the open menu")
    }

    /// An arrow in a row of tabs moves among them alone.
    func testAnArrowOnTheTabStripDoesNotRunAPageCommand() throws {
        let selected = State(wrappedValue: 0)
        var advanced = 0
        let host = WebRuntime.running {
            TabView([0, 1]) { tab in
                Button("Next record") { advanced += 1 }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                    .pageTitle("Tab \(tab)")
            }
            .selection(selected.projectedValue)
        }
        defer { host.finish() }
        let tabs = try XCTUnwrap(host.views(WebTabView.self).first)
        try WebBrowser.run(
            "e.querySelector('[role=tab][aria-selected=true]').focus()",
            on: tabs.node)

        press("ArrowRight", host)
        XCTAssertEqual(selected.wrappedValue, 1)
        XCTAssertEqual(advanced, 0, "the tab arrow also advanced a record")
    }

    /// Escape closes an open popover before a field behind it hears the key.
    func testEscapeClosesThePopoverBeforeTheFieldBehindIt() throws {
        let open = State(wrappedValue: false)
        var discarded = 0
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                TextField("")
                    .onKeyPressed([.escape]) { _ in discarded += 1 }
                Button("Options") { open.wrappedValue = true }
                    .popover(isPresented: open.projectedValue) {
                        Text("Options")
                    }
            }
        }
        defer { host.finish() }

        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("e.focus()", on: field.node)
        open.wrappedValue = true
        let panel = "!!document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth(panel, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(panel, on: 0))
        XCTAssertTrue(try WebBrowser.truth(
            "document.activeElement === e", on: field.node))

        press("Escape", host)
        XCTAssertEqual(discarded, 0,
                       "Escape discarded the edit behind the popover")
        host.settle { !open.wrappedValue }
        XCTAssertFalse(open.wrappedValue)
    }

    /// Escape closes the popover in front before a field in the one under it hears the key.
    func testEscapeClosesTheInnerPopoverBeforeAFieldInTheOuter() throws {
        let hint = State(wrappedValue: false)
        var discarded = 0
        let host = WebRuntime.running(reducesMotion: true) {
            Button("Filters") {}
                .popover(isPresented: State(wrappedValue: true).projectedValue) {
                    TextField("").onKeyPressed([.escape]) { _ in discarded += 1 }
                        .popover(isPresented: hint.projectedValue) { Text("By name") }
                }
        }
        defer { host.finish() }
        let open = "document.querySelectorAll('.stateui-popover:popover-open').length"
        host.settle { (try? WebBrowser.number(open, on: 0)) == 1 }
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        hint.wrappedValue = true
        host.settle { (try? WebBrowser.number(open, on: 0)) == 2 }
        try WebBrowser.run("e.focus()", on: field.node)
        XCTAssertEqual(try WebBrowser.number(open, on: 0), 2)

        press("Escape", host)
        host.settle { !hint.wrappedValue }
        XCTAssertEqual(discarded, 0, "the field under the hint took its Escape")
        XCTAssertFalse(hint.wrappedValue)
    }

    /// Of a view's context menu and one of what holds it, the nearest opens alone.
    func testOnlyTheNearestContextMenuOpens() throws {
        var heard: [String] = []
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Text("Photo").contextMenu {
                    Button("Delete photo") { heard.append("photo") }
                }
                Text("Other photo")
            }
            .contextMenu {
                Button("Delete album") { heard.append("album") }
            }
        }
        defer { host.finish() }

        try WebBrowser.run("""
            document.querySelector('[data-holds-menu] [data-holds-menu]')
              .dispatchEvent(new MouseEvent('contextmenu', {
                bubbles: true, cancelable: true, clientX: 80, clientY: 80
              }))
            """)
        for _ in 0..<3 { host.step() }

        let menus = "document.querySelectorAll('.stateui-menu:popover-open')"
        XCTAssertEqual(try WebBrowser.number("\(menus).length", on: 0), 1,
                       "one press opened the photo's and the album's menus")
        XCTAssertEqual(try WebBrowser.evaluate(
            "document.activeElement.textContent.trim()", on: 0),
            "Delete photo", "the album took the photo's menu")

        press("Escape", host)
        XCTAssertEqual(try WebBrowser.number("\(menus).length", on: 0), 0)
        XCTAssertEqual(heard, [])
    }

    /// A view whose menu holds nothing leaves the asking to the view around it, and takes it again as the menu fills - the
    /// mouse's asking and a finger's.
    func testAnEmptyContextMenuLeavesTheAskingToTheViewAround() throws {
        let own = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Text("Photo").id("photo").contextMenu { if own.wrappedValue { Button("Delete photo") {} } }
            }
            .contextMenu { Button("Delete album") {} }
        }
        defer { host.finish() }
        let photo = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("photo"))?.native as? WebElement)?.view)
        let said = "[...document.querySelectorAll('.stateui-menu:popover-open')].map((m) => m.textContent.trim()).join('|')"
        let touch = "bubbles: true, cancelable: true, pointerType: 'touch', pointerId: 7"
        for (holds, asking) in [
            (true, "e.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true }))"),
            (false, "e.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true }))"),
            (true, "e.dispatchEvent(new PointerEvent('pointerdown', { \(touch) }))"),
            (false, "e.dispatchEvent(new PointerEvent('pointerdown', { \(touch) }))"),
        ] {
            own.wrappedValue = holds
            for _ in 0..<3 { host.step() }
            try WebBrowser.run(asking, on: photo.node)
            host.settle { (try? WebBrowser.evaluate(said, on: 0))?.isEmpty == false }
            // A press both views hear asks twice at once: whatever opened stands by now.
            for _ in 0..<3 { host.step() }
            XCTAssertEqual(try WebBrowser.evaluate(said, on: 0), holds ? "Delete photo" : "Delete album")
            try WebBrowser.run("e.dispatchEvent(new PointerEvent('pointerup', { \(touch) }))", on: photo.node)
            press("Escape", host)
        }
    }

    /// A bare key pressed while a menu stands open reaches no field and no button behind it.
    func testAnOpenMenuKeepsReturnFromAFieldThatRegainedFocus() throws {
        var submitted = 0
        let host = WebRuntime.running {
            VStack {
                Menu("Format") { Button("PDF") {} }
                TextField("").onSubmitted { submitted += 1 }
            }
        }
        defer { host.finish() }

        let menu = try XCTUnwrap(host.views(WebButtonView.self).first)
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("e.click()", on: menu.node)
        try WebBrowser.run("e.focus()", on: field.node)
        XCTAssertTrue(try WebBrowser.truth(
            "!!document.querySelector('.stateui-menu:popover-open')", on: 0))

        press("Enter", host)
        XCTAssertEqual(submitted, 0,
                       "Return submitted a field behind the open menu")
    }

    /// A sheet coming over an open context menu takes it down, and has its own Escape.
    func testAMenuBehindANewSheetDoesNotTakeItsEscape() throws {
        let editing = State(wrappedValue: false)
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Photo")
                .contextMenu { Button("Copy") {} }
                .sheet(isPresented: editing.projectedValue) {
                    Text("Edit photo")
                }
        }
        defer { host.finish() }

        try WebBrowser.run("""
            document.querySelector('[data-holds-menu]')
              .dispatchEvent(new MouseEvent('contextmenu', {
                bubbles: true, cancelable: true
              }))
            """)
        let menu = "!!document.querySelector('.stateui-menu:popover-open')"
        host.settle { (try? WebBrowser.truth(menu, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(menu, on: 0))

        editing.wrappedValue = true
        let sheet = "!!document.querySelector('dialog.stateui-sheet[open]')"
        host.settle { (try? WebBrowser.truth(sheet, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(sheet, on: 0))

        press("Escape", host)
        XCTAssertFalse(editing.wrappedValue,
                       "a menu behind the sheet spent its Escape")
    }

    /// Tab out of an open menu closes it: the field it reaches has every key.
    func testTabOutOfAMenuReturnsTheKeyboardToThePage() throws {
        let words = State(wrappedValue: "abc")
        var submitted = 0
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Text("Record").contextMenu { Button("Copy") {} }
                TextField(words.projectedValue)
                    .onSubmitted { submitted += 1 }
            }
        }
        defer { host.finish() }

        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("""
            document.querySelector('[data-holds-menu]')
              .dispatchEvent(new MouseEvent('contextmenu', {
                bubbles: true, cancelable: true, button: 2
              }))
            """)
        press("ArrowDown", host)
        XCTAssertEqual(try focused(), "Copy")

        for _ in 0..<4 {
            press("Tab", host)
            if try WebBrowser.truth("document.activeElement === e",
                                    on: field.node) { break }
        }
        XCTAssertTrue(try WebBrowser.truth(
            "document.activeElement === e", on: field.node))

        try WebBrowser.run("e.setSelectionRange(3, 3)", on: field.node)
        press("Backspace", host)
        press("Enter", host)

        XCTAssertEqual(words.wrappedValue, "ab",
                       "the menu kept Backspace after Tab left it")
        XCTAssertEqual(submitted, 1,
                       "the menu kept Return after Tab left it")
        XCTAssertFalse(try WebBrowser.truth(
            "!!document.querySelector('.stateui-menu:popover-open')",
            on: 0))
    }

    /// A menu goes with the page a shortcut covers, and keeps no key from the page that came.
    func testAKeyboardCommandLeavesNoMenuOnTheCoveredPage() throws {
        let path = State(wrappedValue: [Int]())
        var submitted = 0
        let host = WebRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                VStack {
                    Text("Record").contextMenu { Button("Delete") {} }
                    Button("Edit") { path.wrappedValue = [1] }
                        .keyboardShortcut("e", modifiers: .shift)
                }
            } destination: { _ in
                TextField("").onSubmitted { submitted += 1 }
            }
        }
        defer { host.finish() }

        let open = "!!document.querySelector('.stateui-menu:popover-open')"
        try WebBrowser.run("""
            document.querySelector('[data-holds-menu]')
              .dispatchEvent(new MouseEvent('contextmenu', {
                bubbles: true, cancelable: true
              }))
            """)
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(open, on: 0))

        try WebBrowser.run("""
            document.activeElement.dispatchEvent(new KeyboardEvent(
              'keydown', { key: 'E', code: 'KeyE', shiftKey: true,
                           bubbles: true, cancelable: true }))
            """)
        host.settle { !host.views(WebTextInputView.self).isEmpty }
        XCTAssertEqual(path.wrappedValue, [1])
        XCTAssertFalse(try WebBrowser.truth(open, on: 0),
                       "Delete followed the record onto its editor")

        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("e.focus()", on: field.node)
        press("Enter", host)
        XCTAssertEqual(submitted, 1, "the covered page kept Return")
    }

    /// A menu stays open though its button hides meanwhile: the focus or the pointer it was shown for went to the menu.
    func testAMenuStaysAsItsButtonHides() throws {
        let editing = State(wrappedValue: true)
        var chosen = 0
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Text("Draft")
                Menu("Format") { Button("Bold") { chosen += 1 } }
                    .isVisible(editing.projectedValue)
            }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        try WebBrowser.run("e.click()", on: button.node)
        let row = "document.querySelector('.stateui-menu:popover-open [role=menuitem]')"
        host.settle { (try? WebBrowser.truth("!!\(row)", on: 0)) == true }

        editing.wrappedValue = false
        host.settle { !button.isShown }
        for _ in 0..<5 { host.step() }
        guard try WebBrowser.truth("!!\(row)", on: 0) else { return XCTFail("the menu went with the button it was opened by") }
        try WebBrowser.run("\(row).click()")
        host.settle { chosen == 1 }
        XCTAssertEqual(chosen, 1)
    }

    /// A finger held on a button opens its context menu, and the click the browser sends as it lifts is the menu's too; the
    /// next press is the button's again.
    func testAHeldFingersClickPressesNoButton() throws {
        var pressed = 0
        let host = WebRuntime.running(reducesMotion: true) {
            Button("Open") { pressed += 1 }.contextMenu { Button("Archive") {} }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        let touch = "bubbles: true, cancelable: true, pointerType: 'touch', pointerId: 7, isPrimary: true"
        let click = "e.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, detail: 1 }))"
        let open = "!!document.querySelector('.stateui-menu:popover-open')"
        try WebBrowser.run("e.dispatchEvent(new PointerEvent('pointerdown', { \(touch) }))", on: button.node)
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(open, on: 0))
        try WebBrowser.run("e.dispatchEvent(new PointerEvent('pointerup', { \(touch) })); \(click)", on: button.node)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(pressed, 0, "the finger that asked for the menu pressed the button")

        press("Escape", host)
        try WebBrowser.run(
            "for (const kind of ['pointerdown', 'pointerup']) e.dispatchEvent(new PointerEvent(kind, { \(touch) })); \(click)",
            on: button.node)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(pressed, 1, "the next tap is the button's")
    }

    /// A key pressed after Tab before that one is up is the field's it reached, not the menu's it left.
    func testAKeyPressedBeforeTabIsUpIsTheFields() throws {
        let words = State(wrappedValue: "abc")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Menu("Format") { Button("PDF") {} }
                TextField(words.projectedValue)
            }
        }
        defer { host.finish() }
        let menu = try XCTUnwrap(host.views(WebButtonView.self).first)
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("e.click()", on: menu.node)
        XCTAssertTrue(try WebBrowser.truth("!!document.querySelector('.stateui-menu:popover-open')", on: 0))
        // Tab going down and the focus it moves; its key is not up yet.
        try WebBrowser.run("""
            document.activeElement.dispatchEvent(new KeyboardEvent('keydown', { key: 'Tab', bubbles: true, cancelable: true }));
            e.focus();
            e.setSelectionRange(3, 3);
            """, on: field.node)
        press("Backspace", host)
        XCTAssertEqual(words.wrappedValue, "ab", "the menu took the key after Tab")
        XCTAssertFalse(try WebBrowser.truth("!!document.querySelector('.stateui-menu:popover-open')", on: 0))
    }

    /// One held finger opens one menu, and its lift taps nothing.
    func testOneHeldFingerAsksOnceAndTapsNothing() throws {
        var taps = 0
        let host = WebRuntime.running(reducesMotion: true) {
            ZStack { Text("Record") }
                .width(200).height(44)
                .onTapped { taps += 1 }
                .contextMenu { Button("Archive") {} }
                .id("record")
        }
        defer {
            try? WebBrowser.run("""
                document.querySelectorAll('.stateui-menu:popover-open')
                  .forEach(m => m.hidePopover())
                """)
            host.finish()
        }

        let row = try XCTUnwrap(
            (host.runtime.tree.root?.first(id: .named("record"))?
                .native as? WebElement)?.view)
        let pointer = """
            const r = e.getBoundingClientRect();
            const p = { pointerType: 'touch', pointerId: 7, isPrimary: true,
              clientX: r.left + 30, clientY: r.top + 20,
              bubbles: true, cancelable: true };
            """
        try WebBrowser.run(pointer + """
            e.dispatchEvent(new PointerEvent('pointerdown', p))
            """, on: row.node)

        let count = "document.querySelectorAll('.stateui-menu:popover-open').length"
        host.settle { (try? WebBrowser.number(count, on: 0)) == 1 }
        XCTAssertEqual(try WebBrowser.number(count, on: 0), 1)

        try WebBrowser.run(pointer + """
            e.dispatchEvent(new PointerEvent('contextmenu', p));
            e.dispatchEvent(new PointerEvent('pointerup', p))
            """, on: row.node)
        for _ in 0..<3 { host.step() }

        XCTAssertEqual(try WebBrowser.number(count, on: 0), 1,
                       "the browser asked again for the same press")
        XCTAssertEqual(taps, 0, "the menu's release opened the record")
    }

    /// An open menu takes no key of an input method, told as Safari tells one.
    func testTheMenuLeavesSafarisCompositionKeyToTheInputMethod() throws {
        let host = WebRuntime.running {
            VStack {
                Menu("Format") { Button("PDF") {} }
                TextField("")
            }
        }
        defer { host.finish() }
        let menu = try XCTUnwrap(host.views(WebButtonView.self).first)
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("e.click()", on: menu.node)
        try WebBrowser.run("e.focus()", on: field.node)
        XCTAssertTrue(try WebBrowser.truth(
            "!!document.querySelector('.stateui-menu:popover-open')", on: 0))

        XCTAssertTrue(try WebBrowser.truth("""
            e.dispatchEvent(new KeyboardEvent('keydown', {
              key: 'Process', keyCode: 229,
              bubbles: true, cancelable: true
            }))
            """, on: field.node), "the menu cancelled the input method's key")
    }

    /// A menu of the sidebar's bar goes with the sidebar's page, not with the detail's.
    func testTheSidebarsMoreGoesWithItsOwnTab() throws {
        let tab = State(wrappedValue: 0)
        let host = WebRuntime.running(reducesMotion: true) {
            SidebarView {
                TabView([0, 1]) { number in
                    Text("Folder \(number)")
                        .pageTitle("Folder \(number)")
                        .toolbar {
                            Button("Archive \(number)") {}
                                .placement(at: .overflow)
                        }
                }
                .selection(tab.projectedValue)
            } detail: {
                Text("Draft")
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { host.finish() }

        let more = "document.querySelector('.stateui-bar-side button[aria-label=More]')"
        let open = "document.querySelector('.stateui-menu:popover-open')"
        host.settle {
            (try? WebBrowser.truth("!!\(more) && !\(more).hidden", on: 0)) == true
        }
        try WebBrowser.run("\(more).click()")
        XCTAssertEqual(try WebBrowser.evaluate(
            "\(open)?.textContent.trim()", on: 0), "Archive 0")

        tab.wrappedValue = 1
        let name = "document.querySelector('.stateui-bar-name').textContent"
        host.settle {
            (try? WebBrowser.evaluate(name, on: 0)) == "Folder 1"
        }
        XCTAssertEqual(try WebBrowser.evaluate(name, on: 0), "Folder 1")
        XCTAssertFalse(try WebBrowser.truth("!!\(open)", on: 0),
                       "the detail kept the old folder's menu open")
    }

    /// A menu of a bar's More goes as the last tab does, though the tabs themselves declare what it holds.
    func testTheLastTabTakesDownTheTabsOwnOverflow() throws {
        let documents = State(wrappedValue: [1])
        let host = WebRuntime.running(reducesMotion: true) {
            TabView(documents.wrappedValue) { _ in
                Text("Draft")
            }
            .toolbar {
                Button("Archive") {}.id("archive").placement(at: .overflow)
            }
        }
        defer { host.finish() }

        let tabs = try XCTUnwrap(host.runtime.tree.root?.first(type: .tabView))
        let more = "document.querySelector('.stateui-bar > .stateui-bar-actions > button[aria-label=More]')"
        let open = "!!document.querySelector('.stateui-menu:popover-open')"
        try WebBrowser.run("\(more).click()")
        XCTAssertTrue(try WebBrowser.truth(open, on: 0))

        documents.wrappedValue = []
        host.settle { tabs.arrangedChildren.isEmpty }
        XCTAssertTrue(tabs.arrangedChildren.isEmpty)
        XCTAssertTrue(try WebBrowser.truth("\(more).hidden", on: 0))
        XCTAssertFalse(try WebBrowser.truth(open, on: 0),
                       "Archive stayed open after the last document went")
    }

    /// A browser asking again after the finger lifted opens no second menu.
    func testAContextRequestAfterTheLiftDoesNotOpenTheMenuTwice() throws {
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Draft").contextMenu { Button("Archive") {} }
        }
        defer {
            try? WebBrowser.run("""
                document.querySelectorAll('.stateui-menu:popover-open')
                  .forEach(m => m.hidePopover())
                """)
            host.finish()
        }

        let row = try XCTUnwrap(host.views(WebTextView.self).first)
        let p = """
            const p = { pointerType: 'touch', pointerId: 7,
                        isPrimary: true, bubbles: true, cancelable: true };
            """
        let count = "document.querySelectorAll('.stateui-menu:popover-open').length"
        try WebBrowser.run(p + """
            e.dispatchEvent(new PointerEvent('pointerdown', p))
            """, on: row.node)
        host.settle { (try? WebBrowser.number(count, on: 0)) == 1 }
        XCTAssertEqual(try WebBrowser.number(count, on: 0), 1)

        try WebBrowser.run(p + """
            e.dispatchEvent(new PointerEvent('pointerup', p));
            e.dispatchEvent(new PointerEvent('contextmenu', p))
            """, on: row.node)
        XCTAssertEqual(try WebBrowser.number(count, on: 0), 1,
                       "the released finger opened two menus")
    }

    /// An open context menu leaves Escape to an input method composing words.
    func testAContextMenuLeavesCompositionEscapeToTheField() throws {
        let host = WebRuntime.running {
            VStack {
                Text("Record").contextMenu { Button("Copy") {} }
                TextField("")
            }
        }
        defer { host.finish() }
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)

        try WebBrowser.run("""
            document.querySelector('[data-holds-menu]')
              .dispatchEvent(new MouseEvent('contextmenu', {
                bubbles: true, cancelable: true
              }));
            e.focus()
            """, on: field.node)
        let open = "!!document.querySelector('.stateui-menu[popover=manual]:popover-open')"
        XCTAssertTrue(try WebBrowser.truth(open, on: 0))

        XCTAssertTrue(try WebBrowser.truth("""
            e.dispatchEvent(new KeyboardEvent('keydown', {
              key: 'Escape', keyCode: 229,
              bubbles: true, cancelable: true
            }))
            """, on: field.node), "the manual menu took composition Escape")
        XCTAssertTrue(try WebBrowser.truth(open, on: 0))
    }

    /// A FIELD HEARING TAPS KEEPS ITS SPACE: the keys that activate are a tap of what has none of its own, and end with the handler.
    func testATapListenerLeavesSpaceToTheField() throws {
        let words = State(wrappedValue: "")
        let listening = State(wrappedValue: true)
        var taps = 0
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                let field = TextField(words.projectedValue)
                if listening.wrappedValue {
                    field.onTapped { taps += 1 }.id("field")
                } else {
                    field.id("field")
                }
            }
        }
        defer { host.finish() }
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("e.focus()", on: field.node)
        let space = """
            e.dispatchEvent(new KeyboardEvent('keydown', {
              key: ' ', code: 'Space', bubbles: true, cancelable: true
            }))
            """
        XCTAssertTrue(try WebBrowser.truth(space, on: field.node),
                      "a tap listener took the field's Space")
        XCTAssertEqual(taps, 0)
        listening.wrappedValue = false
        host.settle {
            host.runtime.tree.root?.first(id: .named("field"))?
                .hearing.contains(.taps) == false
        }
        XCTAssertTrue(try WebBrowser.truth(space, on: field.node),
                      "a removed tap listener still took Space")
    }

    /// THE KEYBOARD STAYS ON THE STRIP as the tab holding it goes: it comes to the tab shown.
    func testClosingTheFocusedTabLeavesTheKeyboardOnTheTabShown() throws {
        let offered = State(wrappedValue: ["A", "B", "C"])
        let host = WebRuntime.running(reducesMotion: true) {
            TabView(offered.wrappedValue) { Text($0).pageTitle($0) }
        }
        defer { host.finish() }

        let tabs = try XCTUnwrap(host.views(WebTabView.self).first)
        try WebBrowser.run("e.children[0].focus()", on: tabs.strip.node)
        press("ArrowRight", host)
        XCTAssertEqual(try focused(), "B")

        offered.wrappedValue = ["A", "C"]
        let selected = "e.querySelector('[aria-selected=true]')"
        host.settle {
            (try? WebBrowser.evaluate(
                "\(selected)?.textContent.trim()", on: tabs.strip.node)) == "C"
        }
        XCTAssertEqual(try WebBrowser.evaluate(
            "\(selected)?.textContent.trim()", on: tabs.strip.node), "C")
        XCTAssertTrue(try WebBrowser.truth(
            "document.activeElement === \(selected)", on: tabs.strip.node),
            "the keyboard left the strip with the tab")

        press("ArrowLeft", host)
        XCTAssertEqual(try focused(), "A")
    }
}
