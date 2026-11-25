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

    /// Every element shown and taken away twice leaves the host holding as many views as the first time.
    func testEveryElementsViewIsLetGoOfEachTimeItLeaves() throws {
        XCTAssertEqual(try Leaving.outlived(on: WebDriver()), [])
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
        WebRenderer.shared?.finish()
        let before = WebRelay.listenerCount
        let gradient = Brush.linearGradient([GradientStop(.red, 0), GradientStop(.blue, 1)])
        let host = WebRenderer.running {
            VStack {
                Rectangle()
                    .fill(.red)
                    .background(gradient)
                    .height(20)
                Rectangle()
                    .fill(gradient)
                    .height(20)
                    .onFrameChanged { _ in }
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
        WebRenderer.shared?.finish()
        let host = WebRenderer.running { VStack { Text("Section") }.accessibilityHeading(.h2).id("heading") }
        host.step()
        let heading = try XCTUnwrap((host.runtime.tree.root?.first(id: .manual("heading"))?.native as? WebElement)?.view)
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
        WebRenderer.shared?.finish()
        let before = (WebDOMView.liveCount, WebRelay.listenerCount)
        let host = WebRenderer.running { Button("Save").onClicked {}.menu(.split) { MenuItem("Save as") } }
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

    /// A VIEW KEPT AS IT LEAVES STANDS WHERE IT WAS DRAWN, OUT OF ITS STACK'S FLOW, until its exit lands: the view
    /// under it is laid out in its place at once, the leaving one fades deaf to input and met by no assistive
    /// technology - and with its exit landed it is on the page no more, and its view is let go of.
    /// Design: docs/design/platforms/web/layout.md#a-view-kept-as-it-leaves
    func testAViewKeptAsItLeavesStandsWhereItWasDrawn() throws {
        WebRenderer.shared?.finish()
        let (shown, clock) = (State(wrappedValue: true), TestClock())
        let quick = MotionLaw.eased(.milliseconds(200), curve: .linear)
        let host = WebRenderer.running(clock: clock) {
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
            try XCTUnwrap((host.runtime.tree.root?.first(id: .manual(name))?.native as? WebElement)?.view?.node, name)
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
        WebRenderer.shared?.finish()
        let first = State(wrappedValue: true)
        let second = State(wrappedValue: false)
        let host = WebRenderer.running {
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
            WebRenderer.shared?.finish()
            let (field, holder) = (State(wrappedValue: true), State(wrappedValue: true))
            let (first, second) = (State(wrappedValue: ""), State(wrappedValue: ""))
            let host = WebRenderer.running {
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
            WebRenderer.shared?.finish()
            let (item, path) = (State(wrappedValue: true), State(wrappedValue: [1]))
            let host = WebRenderer.running {
                NavigationStack(path.projectedValue) {
                    Text("Root")
                } destination: { _ in
                    Text("Bars").toolbar {
                        if item.wrappedValue {
                            ToolbarButton("Sort").menu { MenuItem("A to Z").onClicked {} }
                        }
                        if opens == "More" { ToolbarButton("Clear").onClicked {}.placement(at: .overflow) }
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
            WebRenderer.shared?.finish()
            let path = State(wrappedValue: [1])
            let host = WebRenderer.running {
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
        WebRenderer.shared?.finish()
        let host = WebRenderer.running { WindowPhaseText() }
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
        WebRenderer.shared?.finish()
        let document = State(wrappedValue: "<p>One</p>")
        let host = WebRenderer.running { WebView(html: document.wrappedValue) }
        host.step()
        let frame = try XCTUnwrap(host.views(WebFrameView.self).first?.named.node)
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

    /// A host that leaves takes off the page - its window, its document, its body, the appearance it follows -
    /// every handler it hung there: another host after it hears each key once.
    func testAHostThatLeavesTakesItsHandlersOffThePage() throws {
        WebRenderer.shared?.finish()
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
        let host = WebRenderer.running { Text("Shown") }
        host.step()
        XCTAssertGreaterThan(try XCTUnwrap(WebBrowser.number("__hung", on: 0)), 0, "the host hears the page")

        host.finish()

        XCTAssertEqual(try WebBrowser.number("__hung", on: 0), 0, "a handler outlived its host on the page")
    }

    /// A list lets go of the cells of the entries it no longer shows in their order, the same every run.
    func testAListLetsGoOfItsCellsInTheirOrder() throws {
        WebRenderer.shared?.finish()
        let items = State(wrappedValue: (0..<12).map { "Item \($0)" })
        let host = WebRenderer.running { ItemsView(items.wrappedValue) { Text($0) }.height(600) }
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
    /// stack again and again, leaves the host holding as many views each time.
    func testAPageWithAFullBarLeavesNothingAsItGoes() async throws {
        WebRenderer.shared?.finish()
        let path = State(wrappedValue: [Int]())
        let host = WebRenderer.running { FullBarStack(path: path) }
        func settle() async { for _ in 0..<6 { host.step(); await Task.yield() } }
        await settle()

        var counts: [Int] = []
        var kinds: [[String: Int]] = []
        for _ in 0..<3 {
            path.wrappedValue = [1]
            await settle()
            path.wrappedValue = []
            await settle()
            counts.append(WebDOMView.liveCount)
            kinds.append(WebDriver().liveViewKinds ?? [:])
        }

        let grown = (kinds.last ?? [:]).filter { $0.value > (kinds.first?[$0.key] ?? 0) }
        XCTAssertEqual(Set(counts).count, 1, "views left behind each visit: \(counts), grown: \(grown)")
        host.finish()
    }

    /// A page the bar stands over again, a page pushed over it taken off, is listened to as before: the bar follows
    /// its scroller once however often it returns.
    func testAPageShownAgainUnderTheBarIsListenedToOnce() async throws {
        WebRenderer.shared?.finish()
        let path = State(wrappedValue: [Int]())
        let host = WebRenderer.running {
            NavigationStack(path.projectedValue) {
                ScrollView { Text("Root") }
            } destination: { _ in
                ScrollView { Text("Pushed") }
            }
        }
        func settle() async { for _ in 0..<6 { host.step(); await Task.yield() } }
        await settle()

        var counts: [Int] = []
        for _ in 0..<3 {
            path.wrappedValue = [1]
            await settle()
            path.wrappedValue = []
            await settle()
            counts.append(WebRelay.listenerCount)
        }

        XCTAssertEqual(Set(counts).count, 1, "listeners after each visit: \(counts)")
        host.finish()
    }

    /// A page's scroller that stops being its page's - a view beside it come - and is again, as the view goes, is
    /// listened to as before by the bars over and under it, each told the page changed.
    func testAScrollerThatIsThePagesAgainIsListenedToOnce() async throws {
        WebRenderer.shared?.finish()
        let beside = State(wrappedValue: false)
        let host = WebRenderer.running {
            VStack {
                ScrollView { Text("Rows") }
                if beside.wrappedValue { Text("Beside") }
            }
            .toolbar(.bottom) { ToolbarButton(beside.wrappedValue ? "Save all" : "Save").onClicked {} }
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
        WebRenderer.shared?.finish()
        let before = WebDOMView.liveCount
        let host = WebRenderer.running { Text("Shown") }
        XCTAssertGreaterThan(WebDOMView.liveCount, before, "the window shows its page")

        host.finish()

        XCTAssertEqual(WebDOMView.liveCount, before, "a view of the closed window outlived it")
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
                        ToolbarButton("Save").onClicked {}.menu(.split) { MenuItem("Save as").onClicked {} }
                        ToolbarButton("Add").onClicked {}
                    }
                    ToolbarButton("Sort").menu {
                        MenuItem("A to Z").onClicked {}
                        MenuItem("Z to A").onClicked {}
                    }
                    ToolbarToggle("Favorite", isOn: false)
                    ToolbarButton("Clear").onClicked {}.placement(at: .overflow)
                }
                .toolbar(.bottom) {
                    ToolbarLabel("No recent files").placement(at: .start)
                    ToolbarButton("Save").onClicked {}
                }
                .menuBar {
                    Menu("File") { MenuItem("Save").onClicked {} }
                }
        }
    }
}

/// The phase of the window it stands in, in words.
private struct WindowPhaseText: View {
    @Environment(\.window) private var window

    var body: some View { Text("\(window.phase)") }
}
