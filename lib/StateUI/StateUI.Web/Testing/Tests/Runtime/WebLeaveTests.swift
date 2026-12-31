// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
@testable import StateUIWeb
import XCTest

/// An element that leaves the tree lets go of its views, each of which lets go of its DOM element. A host runs
/// here, so the suite runs it in a browser (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebLeaveTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A child leaving its layout moves none of the children after it: each stays the DOM element it was, where it
    /// was - an element moved is taken out and put back, which reloads a frame and drops what was selected in it.
    func testAChildLeavingMovesNoneOfTheChildrenAfterIt() throws {
        WebRuntime.shared?.finish()
        let shows = State(wrappedValue: true)
        let host = WebRuntime.running {
            VStack {
                if shows.wrappedValue { Text("leaving").id("leaving") }
                Text("staying").id("staying")
                Text("last").id("last")
            }
        }
        defer { host.finish() }
        host.step()
        let staying = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("staying"))?.native as? WebElement)?.view)
        try WebBrowser.run("""
            window.stateuiMoves = 0; const watched = e;
            new MutationObserver((records) => { for (const record of records) for (const gone of record.removedNodes)
              if (gone === watched || gone.contains(watched)) window.stateuiMoves += 1; })
              .observe(watched.parentNode, { childList: true });
            """, on: staying.node)
        shows.wrappedValue = false
        for _ in 0..<5 { host.step() }
        XCTAssertNil(host.runtime.tree.root?.first(id: .named("leaving")), "the child left")
        XCTAssertEqual(try WebBrowser.number("window.stateuiMoves", on: staying.node), 0, "the child after it never moved")
    }

    /// Every element shown and taken away twice leaves the host holding as many views as the first time.
    func testEveryElementsViewIsLetGoOfEachTimeItLeaves() throws {
        XCTAssertEqual(try LeavingWalk.outlived(on: WebDriver()), [])
    }

    /// A view alive is counted by its kind - its class, its element's tag and its classes - which names a view that
    /// outlived its element; let go of, it is counted no more.
    func testAViewAliveIsCountedByItsKind() {
        let kind = "WebDOMView <span>.kind-probe"
        let view = WebDOMView(tag: "span")
        view.attribute("class", "kind-probe")
        XCTAssertEqual(WebDriver().liveViewKinds?[kind], 1)

        view.release()
        XCTAssertNil(WebDriver().liveViewKinds?[kind])
    }

    /// A window closed lets go of every listener its views hung on the page - a box's size followed, a shape's and a
    /// canvas's, a frame read, a list's cells watched for nearness.
    func testAClosedWindowLetsGoOfEveryListenerItsViewsHung() throws {
        WebRuntime.shared?.finish()
        let before = WebRelay.listenerCount
        let gradient = Brush.linearGradient([GradientStop(.red, 0), GradientStop(.blue, 1)])
        let host = WebRuntime.running {
            VStack {
                Rectangle()
                    .fill(.red)
                    .background(gradient)
                    .height(20)
                Rectangle()
                    .fill(gradient)
                    .height(20)
                    .samples(\.layoutFrame) { _ in }
                Canvas {}.height(20)
                ItemsView(["one", "two", "three"]) { Text($0) }.height(80)
            }
        }
        host.step()
        XCTAssertGreaterThan(WebRelay.listenerCount, before, "the views hang listeners")

        host.finish()

        XCTAssertEqual(WebRelay.listenerCount, before, "a listener outlived the window that hung it")
    }

    /// A heading keeps its role whether the user taps it or not: one writer says the role, from everything the view
    /// is - a heading, a container tapped, one assistive technology skips.
    func testAHeadingKeepsItsRoleTappedOrNot() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running { VStack { Text("Section") }.accessibilityHeading(.h2).id("heading") }
        host.step()
        let heading = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("heading"))?.native as? WebElement)?.view)
        let role = { try WebBrowser.evaluate("e.getAttribute('role') ?? ''", on: heading.node) ?? "" }
        XCTAssertEqual(try role(), "heading")

        heading.isTapped = true
        XCTAssertEqual(try role(), "heading", "a tap took the heading's role")
        heading.isTapped = false
        XCTAssertEqual(try role(), "heading", "the tap gone took the role with it")
        host.finish()
    }

    /// A split button lets go of its arrow with itself, and a menu of no entries - never shown - of its popover.
    func testASplitButtonsArrowAndAnEmptyMenuLeaveNothing() throws {
        WebRuntime.shared?.finish()
        let before = (WebDOMView.liveCount, WebRelay.listenerCount)
        let host = WebRuntime.running { Button("Save") {}.menu { Button("Save as") } }
        host.step()
        host.finish()
        XCTAssertEqual(WebDOMView.liveCount, before.0, "a split button's arrow outlived it")

        do {
            let menu = WebMenu([])
            menu.show()
        }
        XCTAssertEqual(WebDOMView.liveCount, before.0, "an empty menu's popover outlived it")
        XCTAssertEqual(WebRelay.listenerCount, before.1, "and its listener")
    }

    /// A control holding content - a button, a toggle's button, a link - lets go of the layout its content stands in
    /// with itself.
    func testAControlsContentLeavesWithIt() throws {
        WebRuntime.shared?.finish()
        let before = WebDOMView.liveCount
        let host = WebRuntime.running {
            VStack {
                Button("Account") {} content: { Text("Account") }
                Toggle("Ruler", isOn: false) { Text("Ruler") }
                Toggle("Grid", isOn: false) { Text("Grid") }.kind(.button)
                Link("Docs", address: "https://example.com") { Text("Docs") }
            }
        }
        host.step()
        host.finish()
        XCTAssertEqual(WebDOMView.liveCount, before, "a control's content layout outlived it")
    }

    /// A VIEW KEPT AS IT LEAVES STANDS WHERE IT WAS DRAWN, OUT OF ITS STACK'S FLOW, until its exit lands: the view
    /// under it is laid out in its place at once, the leaving one fades deaf to input and met by no assistive
    /// technology - and with its exit landed it is on the page no more, and its view is let go of.
    /// Design: docs/design/platforms/web/layout.md#a-view-kept-as-it-leaves
    func testAViewKeptAsItLeavesStandsWhereItWasDrawn() throws {
        WebRuntime.shared?.finish()
        let (shown, clock) = (State(wrappedValue: true), DriverClock())
        let quick = MotionLaw.eased(.milliseconds(200), curve: .linear)
        let host = WebRuntime.running(clock: clock) {
            VStack {
                Text("above").height(40).id("above")
                if shown.wrappedValue {
                    Text("leaving").height(60).motionLaw(quick)
                        .transition(Transition(enter: .identity, exit: .opacity)).id("leaving")
                }
                Text("below").height(40).id("below")
            }
            .padding(horizontal: 30, vertical: 20)
        }
        func node(_ name: String) throws -> Int32 {
            try XCTUnwrap((host.runtime.tree.root?.first(id: .named(name))?.native as? WebElement)?.view?.node, name)
        }
        host.settle { (try? node("below")) != nil }
        for _ in 0..<3 { host.step() }
        let (leaving, below) = (try node("leaving"), try node("below"))
        let box = "(({ left, top, width, height }) => [left, top, width, height].map(Math.round).join(' '))"
            + "(e.getBoundingClientRect())"
        let stood = try WebBrowser.evaluate(box, on: leaving)
        let slot = try XCTUnwrap(WebBrowser.number("e.offsetTop", on: below))
        try WebBrowser.run("globalThis.kept = e", on: leaving)
        let alive = WebDOMView.liveCount

        shown.wrappedValue = false
        host.step()
        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(e).position", on: leaving), "absolute")
        XCTAssertEqual(try WebBrowser.evaluate(box, on: leaving), stood, "drawn where it stood, as large")
        XCTAssertEqual(
            try WebBrowser.evaluate("[getComputedStyle(e).pointerEvents, e.getAttribute('aria-hidden'), e.inert].join(' ')", on: leaving),
            "none true true", "deaf, and met no more")
        XCTAssertEqual(try XCTUnwrap(WebBrowser.number("e.offsetTop", on: below)), slot - 60, accuracy: 0.5,
                       "the view under it is laid out where the leaving one stood")

        clock.now += 100
        host.frame()
        XCTAssertEqual(try XCTUnwrap(WebBrowser.number("getComputedStyle(e).opacity", on: leaving)), 0.5, accuracy: 0.05)
        XCTAssertEqual(try WebBrowser.evaluate(box, on: leaving), stood, "and stands there on its way out")

        clock.now += 150
        host.frame()
        for _ in 0..<2 { host.step() }
        XCTAssertEqual(try WebBrowser.evaluate("kept.isConnected", on: 0), "false", "its exit landed: off the page")
        XCTAssertEqual(WebDOMView.liveCount, alive - 1, "and its view is let go of")
        try WebBrowser.run("delete globalThis.kept")
        host.finish()
    }

    /// A DOM element's number, let go of, is no other element's: what reaches a view that went - an act that waited -
    /// reaches nothing, not the element made after it.
    func testAReleasedElementsNumberIsNoOneElses() throws {
        WebRuntime.shared?.finish()
        let first = State(wrappedValue: true)
        let second = State(wrappedValue: false)
        let host = WebRuntime.running {
            VStack {
                if first.wrappedValue { Text("Gone") }
                if second.wrappedValue { Text("Come") }
            }
        }
        host.step()
        let gone = try XCTUnwrap(host.views(WebTextView.self).first?.node)

        first.wrappedValue = false
        for _ in 0..<3 { host.step() }
        second.wrappedValue = true
        for _ in 0..<3 { host.step() }
        let come = try XCTUnwrap(host.views(WebTextView.self).first?.node)

        XCTAssertNotEqual(come, gone, "the number of the element that went was made again")
        host.finish()
    }

    /// A field the user typed into, taken away, is let go of though no other field took the keyboard after it - its
    /// own leaving, or a view holding it leaving - as one another field took the keyboard from is.
    func testAFieldTypedIntoIsLetGoOfAsItLeaves() throws {
        for (leaves, focusesAnother) in [("field", false), ("holder", false), ("field", true)] {
            WebRuntime.shared?.finish()
            let (field, holder) = (State(wrappedValue: true), State(wrappedValue: true))
            let (first, second) = (State(wrappedValue: ""), State(wrappedValue: ""))
            let host = WebRuntime.running {
                VStack {
                    if holder.wrappedValue {
                        VStack { if field.wrappedValue { TextField(first.projectedValue) } }
                    }
                    TextField(second.projectedValue)
                }
            }
            host.step()
            let fields = host.views(WebTextInputView.self)
            let input = "(e.matches('input, textarea') ? e : e.querySelector('input, textarea'))"
            _ = try WebBrowser.evaluate("(\(input).focus(), globalThis.left = new WeakRef(\(input)), '')", on: fields[0].node)
            XCTAssertEqual(try WebBrowser.evaluate("document.activeElement === left.deref()", on: 0), "true")

            if focusesAnother { _ = try WebBrowser.evaluate("(\(input).focus(), '')", on: fields[1].node) }
            (leaves == "field" ? field : holder).wrappedValue = false
            for _ in 0..<3 { host.step() }
            WebBrowser.ask([("collect", .truth(true))])

            XCTAssertEqual(try WebBrowser.evaluate("left.deref() === undefined", on: 0), "true",
                           "the \(leaves) left\(focusesAnother ? " after another took the keyboard" : "")")
            host.finish()
        }
    }

    /// A menu open under the bar goes with what it opened under: the item leaving, or the whole page - its bar's
    /// More and an item's own menu alike - leaves no popover on the page.
    func testAMenuOpenOnTheBarGoesWithWhatOpenedIt() throws {
        for (opens, leaves) in [("Sort", "item"), ("Sort", "page"), ("More", "page")] {
            WebRuntime.shared?.finish()
            let (item, path) = (State(wrappedValue: true), State(wrappedValue: [1]))
            let host = WebRuntime.running {
                NavigationStack(path.projectedValue) {
                    Text("Root")
                } destination: { _ in
                    Text("Bars").toolbar {
                        if item.wrappedValue {
                            Menu("Sort") { Button("A to Z") {} }
                        }
                        if opens == "More" { Button("Clear") {}.placement(at: .overflow) }
                    }
                }
            }
            for _ in 0..<5 {
                host.step()
                WebBrowser.pause()
            }
            let button = opens == "More" ? "button[aria-label=\"More\"]" : "button[aria-label=\"\(opens)\"]"
            let shown = "[...document.querySelectorAll('.stateui-bar \(button)')].find((b) => getComputedStyle(b).display !== 'none')"
            _ = try WebBrowser.evaluate("(\(shown).click(), '')", on: 0)
            for _ in 0..<3 {
                host.step()
                WebBrowser.pause()
            }
            let open = "document.querySelectorAll('.stateui-menu').length"
            XCTAssertEqual(try WebBrowser.evaluate(open, on: 0), "1", "\(opens) open")

            if leaves == "item" { item.wrappedValue = false } else { path.wrappedValue = [] }
            for _ in 0..<5 {
                host.step()
                WebBrowser.pause()
            }

            XCTAssertEqual(try WebBrowser.evaluate(open, on: 0), "0", "\(opens)'s menu as the \(leaves) left")
            host.finish()
        }
    }

    /// The bar's More listing only the system's Edit menu a page joins - entries no element stands for - goes with the
    /// page all the same, its Edit submenu open or not.
    func testAMoreOfTheSystemsEditAloneGoesWithItsPage() throws {
        for opensEdit in [false, true] {
            WebRuntime.shared?.finish()
            let path = State(wrappedValue: [1])
            let host = WebRuntime.running {
                NavigationStack(path.projectedValue) {
                    Text("Root")
                } destination: { _ in
                    Text("Editing").menuBar { Menu("Edit") {}.joins(.edit) }
                }
            }
            for _ in 0..<5 {
                host.step()
                WebBrowser.pause()
            }
            let more = "[...document.querySelectorAll('.stateui-bar button[aria-label=\"More\"]')]"
                + ".find((b) => getComputedStyle(b).display !== 'none')"
            _ = try WebBrowser.evaluate("(\(more).click(), '')", on: 0)
            for _ in 0..<3 {
                host.step()
                WebBrowser.pause()
            }
            let open = "document.querySelectorAll('.stateui-menu').length"
            XCTAssertNotEqual(try WebBrowser.evaluate(open, on: 0), "0", "More open")
            if opensEdit {
                let edit = "[...document.querySelectorAll('.stateui-menu button')].find((b) => b.textContent === 'Edit')"
                _ = try WebBrowser.evaluate("(\(edit).click(), '')", on: 0)
                for _ in 0..<3 {
                    host.step()
                    WebBrowser.pause()
                }
                let shown = "String([...document.querySelectorAll('.stateui-menu')].filter((m) => m.matches(':popover-open')).length)"
                XCTAssertEqual(try WebBrowser.evaluate(shown, on: 0), "2", "More and its Edit open")
            }

            path.wrappedValue = []
            for _ in 0..<5 {
                host.step()
                WebBrowser.pause()
            }

            XCTAssertEqual(try WebBrowser.evaluate(open, on: 0), "0", "More\(opensEdit ? " and Edit" : "") as the page left")
            host.finish()
        }
    }

    /// A page the browser keeps to come back to - its back-forward cache - is hidden, not gone: its window stands out of
    /// sight, and stands again as the browser shows the page - a window going away would not.
    func testAPageTheBrowserKeepsIsHiddenNotGone() async throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running { WindowPhaseText() }
        host.step()
        let phase = { (try? WebBrowser.evaluate("e.textContent", on: host.views(WebTextView.self).first?.node ?? 0)) ?? "" }

        // A browser hides the page before it tells `pagehide`, and shows it before `pageshow`. What the page tells
        // settles in a task of the UI thread's, which each step leaves its turn.
        try WebBrowser.run("""
            Object.defineProperty(document, 'visibilityState', { value: 'hidden', configurable: true });
            dispatchEvent(new PageTransitionEvent('pagehide', { persisted: true }))
            """)
        for _ in 0..<5 { host.step(); await Task.yield() }
        XCTAssertEqual(phase(), "background", "a page kept for coming back is out of sight")

        try WebBrowser.run("""
            delete document.visibilityState;
            dispatchEvent(new PageTransitionEvent('pageshow', { persisted: true }))
            """)
        for _ in 0..<5 { host.step(); await Task.yield() }
        XCTAssertNotEqual(phase(), "background", "and stands again, as one gone would not")
        host.finish()
    }

    /// A web view lets go, as it leaves, of the address of every document it was written - each its history could
    /// lead back to while it stood.
    func testAWebViewLetsGoOfItsDocumentsAddresses() throws {
        WebRuntime.shared?.finish()
        let document = State(wrappedValue: "<p>One</p>")
        let host = WebRuntime.running { WebView(html: document.wrappedValue) }
        host.step()
        let frame = try XCTUnwrap(host.views(WebIFrameView.self).first?.named.node)
        let address = { try XCTUnwrap(WebBrowser.evaluate("e.src", on: frame)) }
        let first = try address()
        document.wrappedValue = "<p>Two</p>"
        for _ in 0..<3 { host.step() }
        let second = try address()
        XCTAssertNotEqual(first, second)
        let reads = { (address: String) in
            try WebBrowser.truth(
                "(() => { const r = new XMLHttpRequest(); try { r.open('GET', \(WebBrowser.quoted(address)), false); "
                    + "r.send(); return r.status === 200; } catch { return false; } })()", on: 0)
        }
        XCTAssertTrue(try reads(first), "a document its history leads back to")

        host.finish()

        XCTAssertFalse(try reads(first), "a document's address outlived its web view")
        XCTAssertFalse(try reads(second), "a document's address outlived its web view")
    }

    /// A listener forgotten is taken out of a web view's own document and off the frame's loads, the web view
    /// standing; one hung after it hears the document.
    func testAForgottenListenerLeavesAWebViewsDocument() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running { WebView(html: "<p>One</p>") }
        host.step()
        let view = try XCTUnwrap(host.views(WebIFrameView.self).first)
        let frame = view.named.node
        let loaded = { (try? WebBrowser.truth("e.contentDocument?.body?.textContent === 'One'", on: frame)) == true }
        for _ in 0..<100 {
            guard !loaded() else { break }
            host.step()
            WebBrowser.pause()
        }
        XCTAssertTrue(loaded(), "the web view shows its document")
        // What the frame and its document hear, counted as it is hung and taken off.
        try WebBrowser.run("""
            const counted = (target, name) => {
              const [add, remove] = [target.addEventListener, target.removeEventListener];
              globalThis[name] = 0;
              target.addEventListener = function (...a) { globalThis[name] += 1; return add.apply(this, a); };
              target.removeEventListener = function (...a) { globalThis[name] -= 1; return remove.apply(this, a); };
            };
            counted(e, '__frameHung');
            counted(e.contentDocument, '__documentHung');
            """, on: frame)
        var heard = 0
        let first = WebRelay.listener { heard += 1 }
        WebRelay.listen(view.node, "pointerdown", first)
        XCTAssertEqual(try WebBrowser.number("__frameHung", on: 0), 1, "the frame's loads")
        XCTAssertEqual(try WebBrowser.number("__documentHung", on: 0), 1, "its document")

        WebRelay.forget(first)

        XCTAssertEqual(try WebBrowser.number("__frameHung", on: 0), 0, "a frame's load outlived its listener")
        XCTAssertEqual(try WebBrowser.number("__documentHung", on: 0), 0, "a document's handler outlived its listener")
        let second = WebRelay.listener { heard += 1 }
        WebRelay.listen(view.node, "pointerdown", second)
        try WebBrowser.run(
            "e.contentDocument.body.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true }))", on: frame)
        XCTAssertEqual(heard, 1, "a listener hung again hears the document")
        WebRelay.forget(second)
        host.finish()
    }

    /// A web view's frame gone to a document the page cannot reach lets go of the one it heard before, its listener
    /// still standing.
    func testAFrameGoneWhereThePageCannotReachLetsGoOfItsDocument() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running { WebView(html: "<p>One</p>") }
        host.step()
        let view = try XCTUnwrap(host.views(WebIFrameView.self).first)
        let frame = view.named.node
        let loaded = { (try? WebBrowser.truth("e.contentDocument?.body?.textContent === 'One'", on: frame)) == true }
        for _ in 0..<100 {
            guard !loaded() else { break }
            host.step()
            WebBrowser.pause()
        }
        try WebBrowser.run("""
            const [add, remove] = [e.contentDocument.addEventListener, e.contentDocument.removeEventListener];
            globalThis.__documentHung = 0;
            e.contentDocument.addEventListener = function (...a) { __documentHung += 1; return add.apply(this, a); };
            e.contentDocument.removeEventListener = function (...a) { __documentHung -= 1; return remove.apply(this, a); };
            """, on: frame)
        let listener = WebRelay.listener {}
        WebRelay.listen(view.node, "pointerdown", listener)
        XCTAssertEqual(try WebBrowser.number("__documentHung", on: 0), 1, "the frame's document hears the listener")

        try WebBrowser.run("e.src = 'data:text/html,<p>Elsewhere</p>'", on: frame)
        for _ in 0..<100 {
            guard try WebBrowser.number("__documentHung", on: 0) != 0 else { break }
            host.step()
            WebBrowser.pause()
        }

        XCTAssertEqual(try WebBrowser.number("__documentHung", on: 0), 0, "the document left behind is still heard")
        WebRelay.forget(listener)
        host.finish()
    }

    /// A long press, and a finger held for a menu, still waiting as its listener is forgotten waits no more.
    func testAWaitingLongPressGoesWithItsListener() throws {
        let view = WebDOMView(tag: "div")
        defer { view.release() }
        // Each wait the page sets, standing until it runs or is cleared.
        try WebBrowser.run("""
            const [set, clear] = [setTimeout, clearTimeout];
            globalThis.__waiting = new Set();
            globalThis.__restoreTimers = () => { globalThis.setTimeout = set; globalThis.clearTimeout = clear; };
            globalThis.setTimeout = (run, time, ...rest) => {
              const id = set(() => { __waiting.delete(id); run(); }, time, ...rest);
              __waiting.add(id);
              return id;
            };
            globalThis.clearTimeout = (id) => { __waiting.delete(id); clear(id); };
            """)
        defer { try? WebBrowser.run("__restoreTimers()") }
        let longPress = WebRelay.listener {}
        WebRelay.listenForLongPress(view.node, 60_000, longPress)
        let menu = WebRelay.listener {}
        WebRelay.listenForMenu(view.node, menu)
        try WebBrowser.run("""
            __waiting.clear();
            e.dispatchEvent(new PointerEvent('pointerdown', { pointerType: 'touch', pointerId: 1 }));
            globalThis.__pressed = [...__waiting];
            """, on: view.node)
        XCTAssertEqual(try WebBrowser.number("__pressed.length", on: 0), 2, "the long press and the menu wait")

        WebRelay.forget(longPress)
        WebRelay.forget(menu)

        XCTAssertEqual(
            try WebBrowser.number("__pressed.filter((id) => __waiting.has(id)).length", on: 0), 0,
            "a wait outlived its listener")
    }

    /// A drag offered by a view goes with its listener: the view's handlers are taken off as the listener is let go
    /// of, so a node still standing takes no drop for it.
    func testADragOfferedGoesWithItsListener() throws {
        let view = WebDOMView(tag: "div")
        defer { view.release() }
        let drag = WebRelay.listener {}
        WebRelay.offerDrag(view.node, DragAndDropOffer(words: "note", takesWords: true), part: false, drag)
        let over = """
            const over = new DragEvent('dragover', { cancelable: true, dataTransfer: new DataTransfer() });
            over.dataTransfer.setData('text/plain', 'x');
            e.dispatchEvent(over);
            globalThis.__taken = over.defaultPrevented ? 1 : 0;
            """
        try WebBrowser.run(over, on: view.node)
        XCTAssertEqual(try WebBrowser.number("__taken", on: 0), 1, "the view takes the drop")

        WebRelay.forget(drag)
        try WebBrowser.run(over, on: view.node)
        XCTAssertEqual(try WebBrowser.number("__taken", on: 0), 0, "a drop handler outlived its listener")
    }

    /// A host that leaves takes off the page - its window, its document, its body, the appearance it follows -
    /// every handler it hung there: another host after it hears each key once.
    func testAHostThatLeavesTakesItsHandlersOffThePage() throws {
        WebRuntime.shared?.finish()
        try WebBrowser.run("""
            const add = EventTarget.prototype.addEventListener, remove = EventTarget.prototype.removeEventListener;
            const page = (t) => t === window || t === document || t === document.body || t instanceof MediaQueryList;
            globalThis.__hung = 0;
            globalThis.__restore = () => {
              EventTarget.prototype.addEventListener = add;
              EventTarget.prototype.removeEventListener = remove;
            };
            EventTarget.prototype.addEventListener = function (...a) { if (page(this)) __hung++; return add.apply(this, a); };
            EventTarget.prototype.removeEventListener = function (...a) { if (page(this)) __hung--; return remove.apply(this, a); };
            """)
        defer { try? WebBrowser.run("__restore()") }
        let host = WebRuntime.running { Text("Shown") }
        host.step()
        XCTAssertGreaterThan(try XCTUnwrap(WebBrowser.number("__hung", on: 0)), 0, "the host hears the page")

        host.finish()

        XCTAssertEqual(try WebBrowser.number("__hung", on: 0), 0, "a handler outlived its host on the page")
    }

    /// A list lets go of the cells of the entries it no longer shows in their order, the same every run.
    func testAListLetsGoOfItsCellsInTheirOrder() throws {
        WebRuntime.shared?.finish()
        let items = State(wrappedValue: (0..<12).map { "Item \($0)" })
        let host = WebRuntime.running { ItemsView(items.wrappedValue) { Text($0) }.height(600) }
        for _ in 0..<4 { host.step() }
        try WebBrowser.run("""
            globalThis.__names = new Map([...document.querySelectorAll('.stateui-item')].map((c) => [c, c.textContent]));
            globalThis.__left = [];
            globalThis.__remove = Element.prototype.remove;
            Element.prototype.remove = function () {
              if (__names.has(this)) __left.push(__names.get(this));
              return __remove.call(this);
            };
            """)
        defer { try? WebBrowser.run("Element.prototype.remove = __remove") }

        items.wrappedValue = ["Item 0"]
        for _ in 0..<3 { host.step() }

        let left = try WebBrowser.evaluate("__left.join('|')", on: 0) ?? ""
        XCTAssertEqual(left, (1..<12).map { "Item \($0)" }.joined(separator: "|"))
        host.finish()
    }

    /// A page whose bars hold groups, menus, a setting, an overflow and a bar at its foot, pushed and taken off a
    /// stack again and again, leaves the host holding what it held before it, each time its way out has ended.
    func testAPageWithAFullBarLeavesNothingAsItGoes() async throws {
        WebRuntime.shared?.finish()
        let path = State(wrappedValue: [Int]())
        let host = WebRuntime.running { FullBarStack(path: path) }
        func settle(until done: () -> Bool = { false }, steps: Int = 6) async {
            for _ in 0..<steps {
                if done() { break }
                host.step()
                await Task.yield()
            }
        }
        await settle()

        let (before, held) = (WebDOMView.liveCount, WebDriver().liveViewKinds ?? [:])
        for visit in 1...3 {
            path.wrappedValue = [1]
            await settle()
            XCTAssertGreaterThan(WebDOMView.liveCount, before, "visit \(visit) shows the page")
            path.wrappedValue = []
            // The page stands until its way out has ended, however busy the machine is.
            await settle(until: { WebDOMView.liveCount <= before }, steps: 400)

            let grown = (WebDriver().liveViewKinds ?? [:]).filter { $0.value > (held[$0.key] ?? 0) }
            XCTAssertEqual(WebDOMView.liveCount, before, "views left behind by visit \(visit): \(grown)")
        }
        host.finish()
    }

    /// A page the bar stands over again, a page pushed over it taken off, is listened to as before: the bar follows
    /// its scroller once however often it returns.
    func testAPageShownAgainUnderTheBarIsListenedToOnce() async throws {
        WebRuntime.shared?.finish()
        let path = State(wrappedValue: [Int]())
        let host = WebRuntime.running {
            NavigationStack(path.projectedValue) {
                ScrollView { Text("Root") }
            } destination: { _ in
                ScrollView { Text("Pushed") }
            }
        }
        func settle() async { for _ in 0..<6 { host.step(); await Task.yield() } }
        await settle()

        // The pushed page is heard till it has left: each visit is over as the count comes back to what it was.
        let stood = WebRelay.listenerCount
        for visit in 1...3 {
            path.wrappedValue = [1]
            await settle()
            path.wrappedValue = []
            await settle()
            for _ in 0..<200 {
                guard WebRelay.listenerCount != stood else { break }
                host.step()
                await Task.yield()
            }
            XCTAssertEqual(WebRelay.listenerCount, stood, "listeners after visit \(visit)")
        }
        host.finish()
    }

    /// A page's scroller that stops being its page's - a view beside it come - and is again, as the view goes, is
    /// listened to as before by the bars over and under it, each told the page changed.
    func testAScrollerThatIsThePagesAgainIsListenedToOnce() async throws {
        WebRuntime.shared?.finish()
        let beside = State(wrappedValue: false)
        let host = WebRuntime.running {
            VStack {
                ScrollView { Text("Rows") }
                if beside.wrappedValue { Text("Beside") }
            }
            .toolbar(.bottom) { Button(beside.wrappedValue ? "Save all" : "Save") {} }
        }
        func settle() async { for _ in 0..<6 { host.step(); await Task.yield() } }
        await settle()

        var counts: [Int] = []
        for _ in 0..<3 {
            beside.wrappedValue = true
            await settle()
            beside.wrappedValue = false
            await settle()
            counts.append(WebRelay.listenerCount)
        }

        XCTAssertEqual(Set(counts).count, 1, "listeners after each return: \(counts)")
        host.finish()
    }

    /// A window closed lets go of every view it made, its bar's with the page's.
    func testAClosedWindowLetsGoOfEveryViewItMade() throws {
        WebRuntime.shared?.finish()
        let before = WebDOMView.liveCount
        let host = WebRuntime.running { Text("Shown") }
        XCTAssertGreaterThan(WebDOMView.liveCount, before, "the window shows its page")

        host.finish()

        XCTAssertEqual(WebDOMView.liveCount, before, "a view of the closed window outlived it")
    }

    /// A search kept under a pushed page has one listener when it comes back.
    func testAReturningSearchIsListenedToOnce() async throws {
        WebRuntime.shared?.finish()
        let path = State(wrappedValue: [Int]())
        let query = State(wrappedValue: "")
        let host = WebRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Root").pageTitle("Root")
                    .toolbar { SearchField(query.projectedValue).id("search") }
            } destination: { _ in Text("Next").pageTitle("Next") }
        }
        defer { host.finish() }
        func settle() async {
            for _ in 0..<6 { host.step(); await Task.yield() }
        }
        await settle()
        let field = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("search")))
        var counts: [Int] = []
        for _ in 0..<4 {
            path.wrappedValue = [1]
            await settle()
            path.wrappedValue = []
            await settle()
            XCTAssertTrue(host.runtime.tree.root?.first(id: .named("search")) === field)
            counts.append(WebRelay.listenerCount)
        }
        XCTAssertEqual(Set(counts).count, 1, "listeners after each return: \(counts)")
    }

    /// A view with a context menu keeps nothing of a press that is over, nor of the child it was on.
    func testAMenuHolderLetsGoOfTheLastOrdinaryPressTarget() throws {
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                if shown.wrappedValue { Text("Gone").id("gone") }
                Text("Stays")
            }
            .contextMenu { Button("Copy") {} }
        }
        defer {
            try? WebBrowser.run("delete globalThis.lastTarget")
            host.finish()
        }

        let child = try XCTUnwrap(
            (host.runtime.tree.root?.first(id: .named("gone"))?
                .native as? WebElement)?.view)
        try WebBrowser.run("""
            globalThis.lastTarget = new WeakRef(e);
            const p = { pointerType: 'mouse', pointerId: 7,
                        button: 0, bubbles: true };
            e.dispatchEvent(new PointerEvent('pointerdown', p));
            e.dispatchEvent(new PointerEvent('pointerup', p));
            e.dispatchEvent(new MouseEvent('click', { bubbles: true, detail: 1 }));
            """, on: child.node)

        shown.wrappedValue = false
        host.settle { host.runtime.tree.root?.first(id: .named("gone")) == nil }
        for _ in 0..<3 { host.step() }
        WebBrowser.ask([("collect", .truth(true))])
        XCTAssertTrue(try WebBrowser.truth(
            "lastTarget.deref() === undefined", on: 0),
            "the menu holder retained the last ordinary press target")
    }

    /// A view on its way out opens no menu for the finger that was held on it.
    func testAWaitingMenuCannotOpenDuringItsViewsExit() throws {
        let shown = State(wrappedValue: true)
        let clock = DriverClock()
        let host = WebRuntime.running(clock: clock) {
            VStack {
                if shown.wrappedValue {
                    Text("Draft").height(60)
                        .contextMenu { Button("Archive") {} }
                        .motionLaw(.eased(.milliseconds(900), curve: .linear))
                        .transition(Transition(enter: .identity, exit: .opacity))
                        .id("leaving")
                }
                Text("Stays")
            }
        }
        defer {
            try? WebBrowser.run("""
                delete window.menuWaitEnded;
                document.querySelectorAll('.stateui-menu:popover-open')
                  .forEach(m => m.hidePopover())
                """)
            host.finish()
        }

        let item = try XCTUnwrap(
            host.runtime.tree.root?.first(id: .named("leaving")))
        let view = try XCTUnwrap((item.native as? WebElement)?.view)
        try WebBrowser.run("""
            window.menuWaitEnded = false;
            e.dispatchEvent(new PointerEvent('pointerdown', {
              pointerType: 'touch', pointerId: 17, isPrimary: true,
              bubbles: true, clientX: 20, clientY: 20
            }));
            setTimeout(() => window.menuWaitEnded = true,
                       \(HandReading.longPress));
            """, on: view.node)

        shown.wrappedValue = false
        host.step()
        XCTAssertTrue(item.lifecycle == .exiting)

        host.settle {
            (try? WebBrowser.truth("window.menuWaitEnded", on: 0)) == true
        }
        XCTAssertTrue(try WebBrowser.truth("window.menuWaitEnded", on: 0))
        XCTAssertTrue(item.lifecycle == .exiting)
        XCTAssertFalse(try WebBrowser.truth(
            "!!document.querySelector('.stateui-menu:popover-open')", on: 0),
            "a view already leaving opened its menu")
    }
}

/// A stack whose pushed page holds a full bar: groups, a split button's menu, a menu its click opens, a setting, an
/// item in the overflow, a bar at the foot and a menu bar.
private struct FullBarStack: View {
    let path: State<[Int]>

    var body: some View {
        NavigationStack(path.projectedValue) {
            Text("Root")
        } destination: { _ in
            Text("Bars")
                .toolbar {
                    ToolbarGroup {
                        Button("Save") {}.menu { Button("Save as") {} }
                        Button("Add") {}
                    }
                    Menu("Sort") {
                        Button("A to Z") {}
                        Button("Z to A") {}
                    }
                    ToolbarToggle("Favorite", isOn: false)
                    Button("Clear") {}.placement(at: .overflow)
                }
                .toolbar(.bottom) {
                    Text("No recent files").placement(at: .start)
                    Button("Save") {}
                }
                .menuBar {
                    Menu("File") { Button("Save") {} }
                }
        }
    }
}

/// The phase of the window it stands in, in words.
private struct WindowPhaseText: View {
    @Environment(\.window) private var window

    var body: some View { Text("\(window.phase)") }
}
