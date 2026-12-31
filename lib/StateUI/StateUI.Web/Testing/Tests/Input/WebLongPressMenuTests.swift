// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// A view's menu a held finger opens, as a phone's browser holds one: the long press is the menu's - none of the view's
/// words chosen by it - and the finger lifting is no touch beside the menu, which stays until one comes.
@MainActor
final class WebLongPressMenuTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testAMenuAHeldFingerOpensStaysAsTheFingerLifts() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            VStack {
                Text("Weekly notes").padding(20).contextMenu { Button("Archive") }
            }
        }
        host.step()
        let words = "[...document.querySelectorAll('*')].find((e) => e.children.length === 0 "
            + "&& e.textContent === 'Weekly notes')"
        let middle = try XCTUnwrap(place(of: words), "the view with the menu")

        touch("touchStart", [middle])
        settle(host) { self.menuShows }
        XCTAssertTrue(menuShows, "the long press opened the menu")
        touch("touchEnd", [])
        for _ in 0..<10 {
            host.step()
            WebBrowser.pause()
        }

        XCTAssertTrue(menuShows, "the menu stays as the finger that opened it lifts")
        XCTAssertEqual(
            try WebBrowser.evaluate("getComputedStyle(\(words)).userSelect", on: 0), "none",
            "the long press chooses none of the view's words")
        touch("touchStart", [Point(x: 4, y: 4)])
        touch("touchEnd", [])
        settle(host) { !self.menuShows }
        XCTAssertFalse(menuShows, "a touch beside it closes it")
        host.finish()
    }

    /// A MENU A RIGHT CLICK OPENS STANDS AS THE BUTTON LETS GO: a Mac's browser asks for the menu as the button goes
    /// down, and its release lands beside the menu - which WebKit's light dismiss took for a click beside it,
    /// closing the menu at once. The menu stands past the press that opened it, as past a held finger, until a press
    /// beside it comes.
    func testAMenuARightClickOpensStandsAsTheButtonLetsGo() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            VStack {
                Text("Weekly notes").padding(20).contextMenu { Button("Archive") }
            }
        }
        host.step()
        let words = "[...document.querySelectorAll('*')].find((e) => e.children.length === 0 "
            + "&& e.textContent === 'Weekly notes')"
        let middle = try XCTUnwrap(place(of: words), "the view with the menu")
        let mouse = { (type: String, at: Point, button: String) in
            _ = WebBrowser.ask([("mouse", .words(type)), ("x", .number(at.x)), ("y", .number(at.y)), ("button", .words(button))])
        }

        mouse("mousePressed", middle, "right")
        settle(host) { self.menuShows }
        XCTAssertTrue(menuShows, "the right click opened the menu")
        XCTAssertEqual(try WebBrowser.evaluate("document.querySelector('.stateui-menu:popover-open')?.popover", on: 0),
                       "manual", "it stands past the press that opened it, which is no click beside it")
        mouse("mouseReleased", middle, "right")
        for _ in 0..<10 {
            host.step()
            WebBrowser.pause()
        }
        XCTAssertTrue(menuShows, "the menu stays as the button lets go")

        mouse("mousePressed", Point(x: 4, y: 4), "left")
        mouse("mouseReleased", Point(x: 4, y: 4), "left")
        settle(host) { !self.menuShows }
        XCTAssertFalse(menuShows, "a click beside it closes it")
        host.finish()
    }

    /// A view let go of while the menu its held finger opened stands takes off what the menu hung on the page: the
    /// touch beside it and the Escape that would close it.
    func testAViewLetGoOfUnderItsLongPressMenuLeavesNothingOnThePage() throws {
        WebRuntime.shared?.finish()
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running {
            VStack {
                if shown.wrappedValue { Text("Weekly notes").padding(20).contextMenu { Button("Archive") } }
            }
        }
        host.step()
        let words = "[...document.querySelectorAll('*')].find((e) => e.children.length === 0 "
            + "&& e.textContent === 'Weekly notes')"
        let middle = try XCTUnwrap(place(of: words), "the view with the menu")
        // What the page hears a press or a key by, ahead of its elements, counted as it is hung and taken off.
        try WebBrowser.run("""
            const [add, remove] = [document.addEventListener, document.removeEventListener];
            const counts = (type, options) => (type === 'pointerdown' || type === 'keydown') && options === true;
            window.stateuiCounted = { add, remove, hung: 0 };
            document.addEventListener = function (type, handler, options) {
              if (counts(type, options)) stateuiCounted.hung += 1;
              return add.call(this, type, handler, options);
            };
            document.removeEventListener = function (type, handler, options) {
              if (counts(type, options)) stateuiCounted.hung -= 1;
              return remove.call(this, type, handler, options);
            };
            """)
        defer {
            try? WebBrowser.run("""
                document.addEventListener = stateuiCounted.add;
                document.removeEventListener = stateuiCounted.remove;
                """)
        }

        touch("touchStart", [middle])
        settle(host) { self.menuShows }
        touch("touchEnd", [])
        for _ in 0..<5 {
            host.step()
            WebBrowser.pause()
        }
        XCTAssertTrue(menuShows, "the long press opened the menu")
        XCTAssertEqual(try WebBrowser.number("stateuiCounted.hung", on: 0), 2, "a touch beside it and Escape")

        shown.wrappedValue = false
        for _ in 0..<5 {
            host.step()
            WebBrowser.pause()
        }

        XCTAssertFalse(menuShows, "the menu went with its view")
        XCTAssertEqual(try WebBrowser.number("stateuiCounted.hung", on: 0), 0, "nothing hears the page for it")
        host.finish()
    }

    func testAMenuOpensOnlyItsOwnEntries() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            VStack {
                Menu("Share") { Button("Mail") {} }.contextMenu { Button("Copy") {} }
            }
        }
        defer { host.finish() }
        host.step()
        let button = "document.querySelector('[data-menu=\"opens\"]')"
        try WebBrowser.run("\(button).click()", on: 0)
        settle(host) { self.menuShows }
        let shown = "document.querySelector('.stateui-menu:popover-open')?.textContent.trim() ?? ''"
        XCTAssertEqual(try WebBrowser.evaluate(shown, on: 0), "Mail")
    }

    /// Whether a menu stands over the page.
    private var menuShows: Bool {
        (try? WebBrowser.truth("document.querySelector('.stateui-menu:popover-open') !== null", on: 0)) ?? false
    }

    /// The middle of what `found` finds, in the window.
    private func place(of found: String) throws -> Point? {
        let middle = try WebBrowser.evaluate(
            "((t) => { if (!t) return ''; const r = t.getBoundingClientRect(); "
                + "return [r.x + r.width / 2, r.y + r.height / 2].join(','); })(\(found))", on: 0) ?? ""
        let point = middle.split(separator: ",").compactMap { Double($0) }
        return point.count == 2 ? Point(x: point[0], y: point[1]) : nil
    }

    /// The browser's touch of `type`, its fingers at `points`.
    private func touch(_ type: String, _ points: [Point]) {
        WebBrowser.ask([("touch", .words(type)), ("points", .points(points))])
    }

    /// Steps the page until `done`, a few seconds at most.
    private func settle(_ host: WebRuntime, until done: () -> Bool) {
        for _ in 0..<100 {
            guard !done() else { break }
            host.step()
            WebBrowser.pause()
        }
    }

    /// A list scrolled under a finger takes the press from the row's menu, as iOS's WebKit tells the page no cancel of it.
    func testAScrollUnderAFingerOpensNoMenu() throws {
        let host = WebRuntime.running(reducesMotion: true) {
            ScrollView {
                VStack {
                    Text("Row").width(200).height(40)
                        .contextMenu { Button("Archive") {} }
                    Spacer().height(2000)
                }
            }
        }
        defer { host.finish() }
        host.step()
        try WebBrowser.run("""
            const row = document.querySelector('[data-holds-menu]'), box = row.getBoundingClientRect();
            row.dispatchEvent(new PointerEvent('pointerdown', { pointerId: 8, pointerType: 'touch', isPrimary: true,
              button: 0, clientX: box.left + 20, clientY: box.top + 20, bubbles: true }));
            let scroller = row.parentElement;
            while (scroller && !(scroller.scrollHeight > scroller.clientHeight)) scroller = scroller.parentElement;
            scroller.scrollTop = 50;
            scroller.dispatchEvent(new Event('scroll'));
            """)
        settle(host) { menuShows }
        XCTAssertFalse(menuShows, "the list scrolled under the finger, and the row's menu opened")
    }

    /// A button held by a finger, whose lift the browser follows with no click, hears the next click no pointer made.
    func testAButtonHeldHearsTheKeyboardsClickAfter() throws {
        var (pressed, held) = (0, 0)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack { Button("Open") { pressed += 1 }.onLongPressed { held += 1 } }
        }
        defer { host.finish() }
        host.step()
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        func finger(_ named: String) throws {
            try WebBrowser.run("""
                const box = e.getBoundingClientRect();
                e.dispatchEvent(new PointerEvent('\(named)', { pointerId: 8, pointerType: 'touch', isPrimary: true,
                  button: 0, clientX: box.left + 5, clientY: box.top + 5, bubbles: true }));
                """, on: button.node)
        }
        try finger("pointerdown")
        settle(host) { held > 0 }
        try finger("pointerup")
        XCTAssertEqual(held, 1)
        XCTAssertEqual(pressed, 0)

        try WebBrowser.run("e.click()", on: button.node)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(pressed, 1, "the long press took a click no pointer made")
    }

    /// A row whose words hear a long press: a tap opens the row and is no long press after, and a finger held is heard once and
    /// opens nothing as it lifts, though the cell took it.
    func testARowsWordsHearALongPressAndItsTapIsNone() throws {
        var (opened, held) = (0, 0)
        let host = WebRuntime.running(reducesMotion: true) {
            ItemsView(["Draft"]) { Text($0).height(44).onLongPressed { held += 1 } }
                .onItemActivated { _ in opened += 1 }
                .height(200)
        }
        defer { host.finish() }
        let row = "document.querySelector('.stateui-item [data-holds]')"
        host.settle { (try? WebBrowser.truth("!!\(row)?.getClientRects().length", on: 0)) == true }
        let point = try XCTUnwrap(place(of: row))

        touch("touchStart", [point])
        touch("touchEnd", [])
        settle(host) { held > 0 }
        XCTAssertEqual(held, 0, "a short tap was heard as a long press")
        XCTAssertEqual(opened, 1)

        touch("touchStart", [point])
        settle(host) { held > 0 }
        touch("touchEnd", [])
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(held, 1)
        XCTAssertEqual(opened, 1, "the lift of a long press opened the row")
    }

    /// A row tapped opens what it opens and no menu after: its cell takes the finger, whose lift the row's own menu hears too.
    func testATappedRowsMenuDoesNotTakeTheEditorsKeyboard() throws {
        let editing = State(wrappedValue: false)
        let words = State(wrappedValue: "abc")
        let host = WebRuntime.running(reducesMotion: true) {
            ItemsView(["Draft"]) { message in
                Text(message).height(44)
                    .contextMenu { Button("Archive") {} }
            }
            .onItemActivated { _ in editing.wrappedValue = true }
            .height(200)
            .sheet(isPresented: editing.projectedValue) {
                TextField(words.projectedValue)
            }
        }
        defer { host.finish() }

        let row = "document.querySelector('.stateui-item [data-holds-menu]')"
        host.settle {
            (try? WebBrowser.truth("!!\(row)?.getClientRects().length",
                                   on: 0)) == true
        }
        let point = try XCTUnwrap(place(of: row))

        try WebBrowser.run("""
            const set = window.setTimeout, clear = window.clearTimeout;
            const h = window.rowHold = {
              started: false, fire: null, cellUp: false
            };
            const cell = \(row).closest('.stateui-item');
            cell.addEventListener('pointerup', event => {
              h.cellUp = event.target === cell;
            }, { once: true });
            window.setTimeout = (run, ms, ...args) => {
              if (ms !== \(HandReading.longPress) || h.started)
                return set(run, ms, ...args);
              h.started = true;
              h.fire = () => run(...args);
              return h;
            };
            window.clearTimeout = id => {
              if (id === h) h.fire = null;
              else clear(id);
            };
            h.restore = () => {
              window.setTimeout = set;
              window.clearTimeout = clear;
              delete window.rowHold;
            };
            """)
        defer { try? WebBrowser.run("rowHold.restore()") }

        touch("touchStart", [point])
        touch("touchEnd", [])
        host.settle {
            (try? WebBrowser.truth(
                "!!document.querySelector('dialog[open] input')",
                on: 0)) == true
        }
        XCTAssertTrue(editing.wrappedValue)
        XCTAssertTrue(try WebBrowser.truth(
            "rowHold.started && rowHold.cellUp", on: 0))

        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("e.focus(); rowHold.fire?.()", on: field.node)

        XCTAssertTrue(try WebBrowser.truth("""
            e.dispatchEvent(new KeyboardEvent('keydown', {
              key: 'Backspace', bubbles: true, cancelable: true
            }))
            """, on: field.node), "the row's late menu took Backspace")
        XCTAssertFalse(menuShows, "a short tap opened the row's menu")
        XCTAssertTrue(try WebBrowser.truth("rowHold.fire === null", on: 0),
                      "the cell's release left the child's timer alive")
    }

    /// A view that hears no long press any longer has its tap, however long the finger stays.
    func testARemovedLongPressLeavesTheTapAlone() throws {
        let listens = State(wrappedValue: true)
        var taps = 0
        var holds = 0
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                let row = Text("Draft").width(200).height(44)
                    .onTapped { taps += 1 }
                if listens.wrappedValue {
                    row.onLongPressed { holds += 1 }.id("draft")
                } else {
                    row.id("draft")
                }
            }
        }
        defer {
            try? WebBrowser.run("delete window.waitedForHold")
            host.finish()
        }

        let item = try XCTUnwrap(
            host.runtime.tree.root?.first(id: .named("draft")))
        let view = try XCTUnwrap((item.native as? WebElement)?.view)
        XCTAssertTrue(item.hearing.contains(.longPresses))

        listens.wrappedValue = false
        host.settle { !item.hearing.contains(.longPresses) }
        XCTAssertTrue(host.runtime.tree.root?.first(id: .named("draft")) === item)
        XCTAssertFalse(item.hearing.contains(.longPresses))

        let pointer = """
            const r = e.getBoundingClientRect();
            const p = { pointerId: 7, pointerType: 'touch',
              clientX: r.left + 10, clientY: r.top + 10,
              isPrimary: true, button: 0, bubbles: true };
            """
        try WebBrowser.run(pointer + """
            window.waitedForHold = false;
            e.dispatchEvent(new PointerEvent('pointerdown', p));
            setTimeout(() => window.waitedForHold = true,
                       \(HandReading.longPress));
            """, on: view.node)
        host.settle {
            (try? WebBrowser.truth("window.waitedForHold", on: 0)) == true
        }
        XCTAssertTrue(try WebBrowser.truth("window.waitedForHold", on: 0))
        try WebBrowser.run(pointer + """
            e.dispatchEvent(new PointerEvent('pointerup', p));
            """, on: view.node)
        for _ in 0..<3 { host.step() }

        XCTAssertEqual(holds, 0)
        XCTAssertEqual(taps, 1, "a removed long press took the tap")
    }

    /// A toolbar standing in a row has its own taps: its button's, More's and its magnifier's open no row.
    func testARowLeavesItsToolbarsButtonsTheirTaps() throws {
        for name in ["Pin", "More", "Search"] {
            var opened = 0
            var pinned = 0
            let query = State(wrappedValue: "")
            let host = WebRuntime.running(reducesMotion: true) {
                ItemsView(["Draft"]) { _ in
                    Toolbar {
                        Button("Pin") { pinned += 1 }
                        SearchField(query.projectedValue).collapses(.always)
                        Button("Archive") {}.placement(at: .overflow)
                    }
                    .height(56)
                }
                .onItemActivated { _ in opened += 1 }
                .height(200)
            }
            defer { host.finish() }

            let button = """
                document.querySelector('.stateui-item .stateui-toolbar \
                button[aria-label="\(name)"]')
                """
            host.settle {
                (try? WebBrowser.truth(
                    "!!\(button)?.getClientRects().length", on: 0)) == true
            }
            let point = try XCTUnwrap(place(of: button), name)
            touch("touchStart", [point])
            touch("touchEnd", [])
            for _ in 0..<5 { host.step() }

            XCTAssertEqual(opened, 0, "\(name) opened its toolbar's row")
            switch name {
            case "Pin":
                XCTAssertEqual(pinned, 1)
            case "More":
                XCTAssertTrue(menuShows)
            default:
                XCTAssertTrue(try WebBrowser.truth(
                    "document.activeElement?.type === 'search'", on: 0))
            }
        }
    }

    /// The view that last took the pointer leaves nothing on the page as it goes.
    func testTheLastCapturedTargetCanLeaveThePage() throws {
        let shown = State(wrappedValue: true)
        var taps = 0
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                if shown.wrappedValue {
                    Text("Draft").width(200).height(44)
                        .onTapped { taps += 1 }
                        .contextMenu { Button("Archive") {} }
                        .id("draft")
                }
                Text("Stays")
            }
        }
        defer {
            try? WebBrowser.run("delete window.capturedDraft")
            host.finish()
        }

        let row = "document.querySelector('[data-taps]')"
        host.settle {
            (try? WebBrowser.truth("!!\(row)?.getClientRects().length",
                                   on: 0)) == true
        }
        let point = try XCTUnwrap(place(of: row))
        try WebBrowser.run("window.capturedDraft = new WeakRef(\(row))")

        for event in ["mousePressed", "mouseReleased"] {
            WebBrowser.ask([
                ("mouse", .words(event)),
                ("x", .number(point.x)), ("y", .number(point.y))
            ])
        }
        host.settle { taps == 1 }
        XCTAssertEqual(taps, 1)

        shown.wrappedValue = false
        host.settle { host.runtime.tree.root?.first(id: .named("draft")) == nil }
        WebBrowser.ask([
            ("mouse", .words("mouseMoved")),
            ("x", .number(-10)), ("y", .number(-10))
        ])
        for _ in 0..<3 { host.step() }
        WebBrowser.ask([("collect", .truth(true))])

        XCTAssertTrue(try WebBrowser.truth(
            "capturedDraft.deref() === undefined", on: 0),
            "the relay retained a released capture target")
    }

    /// A PRESS WAITING UNDER A VIEW THAT HIDES ENDS: it is no long press, and opens no menu.
    func testAWaitingPressEndsWhenItsViewHides() throws {
        for asksForMenu in [false, true] {
            let visible = State(wrappedValue: true)
            var holds = 0
            let host = WebRuntime.running(reducesMotion: true) {
                VStack {
                    let row = Text("Draft").height(44)
                        .isVisible(visible.projectedValue)
                    if asksForMenu {
                        row.contextMenu { Button("Archive") {} }.id("draft")
                    } else {
                        row.onLongPressed { holds += 1 }.id("draft")
                    }
                    Text("Stays")
                }
            }
            defer {
                try? WebBrowser.run("""
                    delete window.holdEnded;
                    document.querySelectorAll('.stateui-menu:popover-open')
                      .forEach(m => m.hidePopover())
                    """)
                host.finish()
            }

            let item = try XCTUnwrap(
                host.runtime.tree.root?.first(id: .named("draft")))
            let view = try XCTUnwrap((item.native as? WebElement)?.view)
            try WebBrowser.run("""
                window.holdEnded = false;
                e.dispatchEvent(new PointerEvent('pointerdown', {
                  pointerId: 7, pointerType: 'touch', isPrimary: true,
                  button: 0, bubbles: true, clientX: 10, clientY: 10
                }));
                setTimeout(() => window.holdEnded = true,
                           \(HandReading.longPress));
                """, on: view.node)

            visible.wrappedValue = false
            host.settle { !view.isShown }
            XCTAssertTrue(item.lifecycle == .active)
            XCTAssertFalse(item.standsInSight)
            host.settle {
                (try? WebBrowser.truth("window.holdEnded", on: 0)) == true
            }
            XCTAssertTrue(try WebBrowser.truth("window.holdEnded", on: 0))
            XCTAssertEqual(holds, 0, "a hidden view heard a long press")
            XCTAssertFalse(menuShows, "a hidden view opened its menu")
        }
    }

    /// A PRESS WAITING IN A CARD THAT FADES OUT OPENS NO MENU: what holds the row takes no input, though the row says nothing of it.
    func testAWaitingPressEndsAsWhatHoldsItsViewFades() throws {
        let visible = State(wrappedValue: true)
        let host = WebRuntime.running {
            VStack {
                VStack { Text("Draft").height(44).contextMenu { Button("Archive") {} }.id("draft") }
                    .isVisible(visible.wrappedValue).motionLaw(.eased(.milliseconds(3000))).id("card")
                Text("Stays")
            }
        }
        defer {
            try? WebBrowser.run("delete window.holdEnded; document.querySelectorAll('.stateui-menu:popover-open').forEach(m => m.hidePopover())")
            host.finish()
        }
        let row = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("draft")))
        let view = try XCTUnwrap((row.native as? WebElement)?.view)
        try WebBrowser.run("""
            window.holdEnded = false;
            e.dispatchEvent(new PointerEvent('pointerdown', {
              pointerId: 7, pointerType: 'touch', isPrimary: true, button: 0, bubbles: true, clientX: 10, clientY: 10
            }));
            setTimeout(() => window.holdEnded = true, \(HandReading.longPress) + 100);
            """, on: view.node)
        visible.wrappedValue = false
        host.settle { (try? WebBrowser.truth("window.holdEnded", on: 0)) == true }
        XCTAssertTrue(row.standsInSight, "the card still fades")
        XCTAssertFalse(menuShows, "a row of a card fading out opened its menu")
    }

    /// A CONTEXT MENU TAKEN AWAY LEAVES THE BROWSER ITS OWN, and the words to be selected.
    func testARemovedContextMenuLeavesTheBrowserItsAsking() throws {
        let offered = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                let text = Text("Draft")
                if offered.wrappedValue {
                    text.contextMenu { Button("Archive") {} }.id("draft")
                } else {
                    text.id("draft")
                }
            }
        }
        defer { host.finish() }
        let item = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("draft")))
        let view = try XCTUnwrap((item.native as? WebElement)?.view)
        XCTAssertTrue(try WebBrowser.truth(
            "e.hasAttribute('data-holds-menu')", on: view.node))

        offered.wrappedValue = false
        host.settle { !item.children.contains { $0.type == .contextMenu } }

        XCTAssertFalse(try WebBrowser.truth(
            "e.hasAttribute('data-holds-menu')", on: view.node),
            "a removed menu still forbids selecting the words")
        XCTAssertTrue(try WebBrowser.truth("""
            e.dispatchEvent(new MouseEvent('contextmenu', {
              button: 2, bubbles: true, cancelable: true
            }))
            """, on: view.node), "a removed menu took the browser's right click")
    }
}
