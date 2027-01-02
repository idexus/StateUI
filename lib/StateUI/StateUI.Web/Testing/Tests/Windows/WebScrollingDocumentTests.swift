// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The document scrolling in the place of a page's one scroller, which shrinks a phone's browser bar as it goes. The
/// tests mark the page as the relay marks it in such a browser. The browser scrolls, so the suite runs it in a browser
/// (the stateui tool's `WebSuite.inBrowser`).
/// Design: docs/design/platforms/web/pages.md#the-document-scrolls
@MainActor
final class WebScrollingDocumentTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
        try WebBrowser.run("""
            document.documentElement.dataset.covered = '';
            document.documentElement.dataset.shrinks = '';
            document.documentElement.style.setProperty('--stateui-covered', '100px')
            """)
    }

    override func tearDown() async throws {
        WebRuntime.shared?.finish()
        WebBrowser.ask([("density", .number(1))])
        try WebBrowser.run("""
            delete document.documentElement.dataset.covered;
            delete document.documentElement.dataset.shrinks;
            document.documentElement.style.removeProperty('--stateui-covered')
            """)
    }

    private var documentScrolls: Bool {
        (try? WebBrowser.truth("document.documentElement.dataset.document !== undefined", on: 0)) == true
    }

    private func node(_ id: String, in host: WebRuntime) throws -> Int32 {
        try XCTUnwrap((host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node, id)
    }

    private func top(_ id: String, in host: WebRuntime) throws -> Double {
        try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().top", on: node(id, in: host)))
    }

    private func bottom(_ id: String, in host: WebRuntime) throws -> Double {
        try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().bottom", on: node(id, in: host)))
    }

    private func scrolled() throws -> Double { try XCTUnwrap(WebBrowser.number("scrollY", on: 0)) }
    private func visible() throws -> Double { try XCTUnwrap(WebBrowser.number("innerHeight", on: 0)) }

    /// Forty rows of 50, each named, in the page's one scroller.
    private func rows(_ offset: State<Point>) -> some View {
        ScrollView {
            VStack { ForEach(0..<40) { Text("Row \($0)").height(50).id("row \($0)") } }.spacing(0)
        }
        .scrollOffset(offset.projectedValue)
        .ignoresSafeArea(.vertical)
    }

    /// THE DOCUMENT IS THE PAGE'S SCROLLER: it reaches as far as the rows do, the last stopping clear of the foot; the
    /// user's scroll of it is the scroller's offset, and an offset the program writes scrolls it.
    func testTheDocumentScrollsInThePlaceOfThePagesScroller() throws {
        let offset = State(wrappedValue: Point.zero)
        let host = WebRuntime.running {
            self.rows(offset).safeAreaInset(edge: .top) { Text("Top").height(60).id("top") }
        }
        host.settle { self.documentScrolls }
        XCTAssertTrue(documentScrolls, "the page's one scroller stayed inside the window")
        XCTAssertEqual(try XCTUnwrap(WebBrowser.number("document.documentElement.scrollHeight", on: 0)), 2060, accuracy: 1)
        XCTAssertEqual(try top("row 0", in: host), 60, accuracy: 0.5, "the first row clear of what stands over it")

        try WebBrowser.run("scrollTo(0, 500)")
        host.settle { offset.wrappedValue.y == 500 }
        XCTAssertEqual(offset.wrappedValue.y, 500, "the user's scroll is the scroller's offset")
        XCTAssertEqual(try top("row 10", in: host), 60, accuracy: 0.5)

        offset.wrappedValue = Point(x: 0, y: 900)
        host.settle { (try? self.scrolled()) == 900 }
        XCTAssertEqual(try scrolled(), 900, "the program's offset scrolls the document")

        try WebBrowser.run("scrollTo(0, 99999)")
        host.settle { (try? self.bottom("row 39", in: host)).map { abs($0 - 800) < 1 } == true }
        XCTAssertEqual(try bottom("row 39", in: host), try visible(), accuracy: 1, "the last row stops at the foot")
    }

    /// WHAT STANDS OVER THE PAGE STAYS AS THE ROWS GO: the window's bar, an inset along the top and the foot.
    func testWhatStandsOverThePageStaysAsItScrolls() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                self.rows(State(wrappedValue: .zero))
                    .safeAreaInset(edge: .bottom) { Text("Foot").height(40).id("foot") }
                    .safeAreaInset(edge: .top) { Text("Head").height(30).id("head") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        host.settle { self.documentScrolls }
        XCTAssertTrue(documentScrolls)
        let bar = { try XCTUnwrap(WebBrowser.number("document.querySelector('.stateui-window > .stateui-bar').getBoundingClientRect().top", on: 0)) }
        let (head, foot) = (try top("head", in: host), try bottom("foot", in: host))
        XCTAssertEqual(foot, try visible(), accuracy: 0.5)

        try WebBrowser.run("scrollTo(0, 400)")
        for _ in 0..<4 { host.step() }
        XCTAssertEqual(try bar(), 0, accuracy: 0.5, "the window's bar")
        XCTAssertEqual(try top("head", in: host), head, accuracy: 0.5, "the inset along the top")
        XCTAssertEqual(try bottom("foot", in: host), foot, accuracy: 0.5, "the inset along the foot")
    }

    /// A SHEET TAKES THE PAGE AS IT STANDS AND GIVES IT BACK SO: no row moves as the window takes its scroller back,
    /// nor as the document has it again.
    func testASheetMovesNoRow() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        let (shown, offset) = (State(wrappedValue: false), State(wrappedValue: Point.zero))
        let host = WebRuntime.running {
            self.rows(offset).sheet(isPresented: shown.projectedValue) { Text("Sheet") }
        }
        host.settle { self.documentScrolls }
        try WebBrowser.run("scrollTo(0, 430)")
        host.settle { offset.wrappedValue.y == 430 }
        let stood = try top("row 12", in: host)

        shown.wrappedValue = true
        host.settle { !self.documentScrolls }
        XCTAssertFalse(documentScrolls, "the page went on scrolling under the sheet")
        XCTAssertEqual(try top("row 12", in: host), stood, accuracy: 0.5, "the rows moved as the sheet came")
        XCTAssertEqual(try scrolled(), 0)
        XCTAssertEqual(offset.wrappedValue.y, 430)

        shown.wrappedValue = false
        host.settle { self.documentScrolls }
        XCTAssertTrue(documentScrolls, "the page's scroller stayed the window's")
        XCTAssertEqual(try top("row 12", in: host), stood, accuracy: 0.5, "the rows moved as the sheet went")
        XCTAssertEqual(try scrolled(), 430)
        XCTAssertEqual(offset.wrappedValue.y, 430)
    }

    /// THE PAGE HAS NOWHERE TO STAND BUT AT ITS START as the document stops scrolling: a browser that had it further down
    /// would hold it at the end of what is left, the rows that far up. It is whole again after.
    func testThePageIsCutAsTheDocumentStopsScrolling() throws {
        let path = State(wrappedValue: [Int]())
        let host = WebRuntime.running {
            NavigationStack(path.projectedValue) {
                self.rows(State(wrappedValue: .zero)).pageTitle("First")
            } destination: { _ in Text("Second").pageTitle("Second") }
        }
        host.settle { self.documentScrolls }
        try WebBrowser.run("scrollTo(0, 430)")
        let left = { try XCTUnwrap(WebBrowser.number("document.documentElement.scrollHeight - innerHeight", on: 0)) }
        path.wrappedValue = [1]
        host.settle { !self.documentScrolls }
        XCTAssertEqual(try left(), 0, "the browser could hold the page down")
        host.settle { (try? left()) == 100 }
        XCTAssertEqual(try left(), 100, "the page stayed cut at the bar")
    }

    /// So near the page's end, where the window's scroller keeps clear of more at its foot than the document does.
    func testASheetNearTheEndMovesNoRow() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        for short in [0.0, 40, 130] {
            WebRuntime.shared?.finish()
            let (shown, offset) = (State(wrappedValue: false), State(wrappedValue: Point.zero))
            let host = WebRuntime.running {
                self.rows(offset).sheet(isPresented: shown.projectedValue) { Text("Sheet") }
            }
            let length = { try XCTUnwrap(WebBrowser.number("document.documentElement.scrollHeight", on: 0)) }
            host.settle { self.documentScrolls && (try? length()) == 2000 }
            XCTAssertEqual(try length(), 2000, "the rows alone, the browser ending the page over its bar")
            let end = try length() - visible()
            try WebBrowser.run("scrollTo(0, \(end - short))")
            host.settle { abs(offset.wrappedValue.y - (end - short)) < 1 }
            let stood = try top("row 30", in: host)
            for shows in [true, false] {
                shown.wrappedValue = shows
                host.settle { self.documentScrolls != shows }
                for _ in 0..<4 { host.step() }
                XCTAssertEqual(try top("row 30", in: host), stood, accuracy: 1, "\(short) from the end, the sheet \(shows ? "up" : "gone")")
                XCTAssertEqual(offset.wrappedValue.y, end - short, accuracy: 1, "\(short) from the end: told as the user's scroll")
            }
        }
    }

    /// LEAVING A FIELD MOVES NO ROW: the document is the page's scroller, not a page the keyboard moved.
    func testLeavingAFieldMovesNoRow() throws {
        let host = WebRuntime.running {
            ScrollView {
                VStack {
                    Rectangle().height(900)
                    TextField(State(wrappedValue: "").projectedValue).id("field")
                    Rectangle().height(2000)
                }
            }
            .ignoresSafeArea(.vertical)
        }
        host.settle { self.documentScrolls }
        try WebBrowser.run("scrollTo(0, 430)")
        let field = try node("field", in: host)
        try WebBrowser.run("e.focus({ preventScroll: true })", on: field)
        try WebBrowser.run("window.leftField = 0; e.blur(); setTimeout(() => { window.leftField = 1 }, 450)", on: field)
        host.settle { (try? WebBrowser.truth("leftField === 1", on: 0)) == true }
        XCTAssertEqual(try scrolled(), 430, "the page went back to its start as the field let go")
    }

    /// EACH PAGE OF A STACK KEEPS ITS PLACE: one pushed starts at its own, and the one it covered stands where it was.
    func testEachPageOfAStackKeepsItsPlace() throws {
        let path = State(wrappedValue: [Int]())
        let (first, second) = (State(wrappedValue: Point.zero), State(wrappedValue: Point.zero))
        let host = WebRuntime.running {
            NavigationStack(path.projectedValue) {
                self.rows(first).pageTitle("First")
            } destination: { _ in
                ScrollView { Rectangle().fill(.red).height(3000).id("tall") }
                    .scrollOffset(second.projectedValue).ignoresSafeArea(.vertical).pageTitle("Second")
            }
        }
        host.settle { self.documentScrolls }
        try WebBrowser.run("scrollTo(0, 430)")
        host.settle { first.wrappedValue.y == 430 }

        path.wrappedValue = [1]
        host.settle {
            self.documentScrolls && host.runtime.tree.root?.first(id: .named("tall")) != nil && (try? self.scrolled()) == 0
        }
        XCTAssertTrue(documentScrolls)
        XCTAssertEqual(try scrolled(), 0, "the pushed page starts at its own place")
        XCTAssertEqual(first.wrappedValue.y, 430, "the covered one keeps its own")
        try WebBrowser.run("scrollTo(0, 200)")
        host.settle { second.wrappedValue.y == 200 }

        path.wrappedValue = []
        host.settle { self.documentScrolls && (try? self.scrolled()) == 430 }
        XCTAssertEqual(try scrolled(), 430, "the page popped back to stands where it stood")
        XCTAssertEqual(first.wrappedValue.y, 430)
    }

    /// A VIEW'S FRAME IS TOLD WHERE THE VIEW STANDS, and the scroller's as the room its rows scroll in.
    func testFramesAreToldWhereTheViewsStand() throws {
        var (row, room) = (Rect.zero, Rect.zero)
        let host = WebRuntime.running {
            ScrollView {
                VStack {
                    Rectangle().height(1000)
                    Text("Row").height(50).id("row").samples(\.presentationFrame[in: .global]) { row = $0 }
                    Rectangle().height(1000)
                }
                .spacing(0)
            }
            .ignoresSafeArea(.vertical)
            .samples(\.presentationFrame[in: .global]) { room = $0 }
        }
        host.settle { self.documentScrolls }
        XCTAssertTrue(documentScrolls)
        try WebBrowser.run("scrollTo(0, 600)")
        host.settle { abs(row.y - 400) < 1 }
        XCTAssertEqual(row.y, 400, accuracy: 1)
        XCTAssertEqual(room.y, 0, accuracy: 1, "the scroller's room goes nowhere")
        XCTAssertEqual(room.height, try visible(), accuracy: 1)
    }

    /// THE DOCUMENT SCROLLS DOWN ALONE: what stands out past a side of the page is cut there, as the scroller cut it.
    func testTheDocumentScrollsNoWayButDown() throws {
        let host = WebRuntime.running {
            ScrollView {
                VStack {
                    Rectangle().height(1500)
                    Rectangle().fill(.red).height(100).translationX(400)
                    Rectangle().height(1500)
                }
            }
            .ignoresSafeArea(.vertical)
        }
        host.settle { self.documentScrolls }
        XCTAssertTrue(documentScrolls)
        try WebBrowser.run("scrollTo(200, 300)")
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(try WebBrowser.number("scrollX", on: 0), 0, "the page went sideways")
        XCTAssertEqual(try scrolled(), 300)
    }

    /// WHERE THE DOCUMENT COULD NOT STAND FOR THE SCROLLER THE WINDOW KEEPS IT: a list, rows cut by a layout around them,
    /// a page on a gradient, a second view beside the scroller, a sidebar, and rows too few to scroll.
    func testAPageOfAnotherShapeKeepsItsScrollerInTheWindow() throws {
        let plain = { ScrollView { Rectangle().height(3000) }.ignoresSafeArea(.vertical) }
        let shapes: [(String, () -> AnyView)] = [
            ("a list", { AnyView(ItemsView(Array(0..<200), id: \.self) { Text("\($0)").height(40) }.ignoresSafeArea(.vertical)) }),
            ("a layout that clips", { AnyView(Grid { plain() }.ignoresSafeArea(.vertical).clipsContent(true)) }),
            ("a gradient", { AnyView(plain().pageBackground(.linearGradient([GradientStop(.red, 0), GradientStop(.blue, 1)]))) }),
            ("a view beside it", { AnyView(ZStack { plain(); Text("Over").id("over") }.ignoresSafeArea(.vertical)) }),
            ("rows too few", { AnyView(ScrollView { Text("One").height(40) }.ignoresSafeArea(.vertical)) }),
        ]
        for (name, shape) in shapes {
            WebRuntime.shared?.finish()
            let host = WebRuntime.running { shape() }
            for _ in 0..<12 { host.step() }
            XCTAssertFalse(documentScrolls, name)
            XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(document.body).overflowY", on: 0), "hidden", name)
        }
    }
}
