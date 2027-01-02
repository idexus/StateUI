// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import StateUIConformance
import XCTest

/// An inset chain on the Web's layout views: each view stands at its place's box, and what the author wrote of it as
/// it was.
@MainActor
final class WebInsetChainTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A GRID AS AN INSET'S CONTENT KEEPS EVERY CHILD SHOWN: the chain standing it darkens no child as a card's.
    func testAGridAsAnInsetsContentKeepsEveryChildShown() throws {
        let host = WebRuntime.running {
            Grid {
                Text("First").gridRow(0).id("first")
                Text("Second").gridRow(1).id("second")
            }
            .rows(.automatic, .automatic)
            .safeAreaInset(edge: .top) { Text("Heading").height(30) }
            .width(300).height(180)
        }
        let view = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view }
        host.settle { view("second") != nil }
        XCTAssertEqual(try XCTUnwrap(view("second")).opacity, 1, "the second child stands as written")
    }

    /// THE KEYBOARD GOES DOWN THE PAGE AS IT IS SEEN: Tab meets what stands along the top and the start before the
    /// content, and what stands along the end and the foot after it - each drawn over the content all the same.
    func testTabMeetsATopInsetBeforeTheContent() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            Grid { Button("Content") {} }
                .safeAreaInset(edge: .end) { Button("End") {} }
                .safeAreaInset(edge: .start) { Button("Start") {} }
                .safeAreaInset(edge: .bottom) { Button("Foot") {} }
                .safeAreaInset(edge: .top) { Button("Top") {}.id("top") }
                .width(300).height(180)
        }
        XCTAssertEqual(try tabs(through: 5, in: host), ["Top", "Start", "Content", "End", "Foot"])
        let top = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("top"))?.native as? WebElement)?.view)
        XCTAssertTrue(try WebBrowser.truth(
            "((r) => e.contains(document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2)))(e.getBoundingClientRect())",
            on: top.node), "the bar stays over the content")
        host.finish()
    }

    /// So it does round an arrangement: its insets, its pages, and the insets after them.
    func testTabMeetsAnArrangementsTopInsetBeforeItsPages() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Button("Page") {} } destination: { _ in Text("") }
                .safeAreaInset(edge: .bottom) { Button("Foot") {} }
                .safeAreaInset(edge: .top) { Button("Inner") {} }
                .safeAreaInset(edge: .top) { Button("Outer") {} }
        }
        XCTAssertEqual(try tabs(through: 4, in: host), ["Outer", "Inner", "Page", "Foot"])
        host.finish()
    }

    /// The words of the buttons the keyboard stops at, `count` of them from the page's start.
    private func tabs(through count: Int, in host: WebRuntime) throws -> [String] {
        host.settle { (try? WebBrowser.number("document.querySelectorAll('.stateui-room button').length", on: 0)) == Double(count) }
        try WebBrowser.run("document.activeElement?.blur()")
        return try (0..<count).map { _ in
            WebBrowser.ask([("key", .words("Tab"))])
            return try WebBrowser.evaluate("document.activeElement.innerText.trim()", on: 0) ?? ""
        }
    }

    /// AN INSET'S CONTENT TAKES ITS MARGINS ONCE AND KEEPS ITS OWN OPACITY: the chain stands the view where its margins
    /// leave it, the browser adding none to that, and it is drawn as transparent as the author wrote.
    func testAnInsetsContentTakesItsMarginsOnceAndKeepsItsOpacity() throws {
        let host = WebRuntime.running {
            Text("Body").width(80).height(20).margin(start: 4, top: 3, end: 6, bottom: 5)
                .alignment(horizontal: .end, vertical: .top).opacity(0.35).id("body")
                .safeAreaInset(edge: .top) { Text("Header").height(30) }
                .width(300).height(180).id("panel")
        }
        let element = { (id: String) in host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement }
        host.settle { element("body")?.frameNumbers().map { $0[2] == 80 } == true }
        let (panel, body) = (try XCTUnwrap(element("panel")?.view?.node), try XCTUnwrap(element("body")?.view?.node))
        let left = { (node: Int32) in try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().left", on: node)) }
        let top = { (node: Int32) in try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().top", on: node)) }
        XCTAssertEqual(try left(body) - left(panel), 214, accuracy: 0.5, "its end margin once")
        XCTAssertEqual(try top(body) - top(panel), 33, accuracy: 0.5, "its top margin once, under the header")
        XCTAssertEqual(try WebBrowser.number("parseFloat(getComputedStyle(e).opacity)", on: body) ?? 0, 0.35,
                       accuracy: 0.01, "as transparent as written")
    }

    /// AN INSET SHOWS ITS GROUND WHILE ROWS PASS UNDER IT: bare at rest, a blur its own size under it
    /// and a line over it along its hard edge once rows are scrolled 10 under, no line for the automatic edge, and
    /// nothing for no edge or for rows back at rest.
    func testAnInsetShowsItsGroundWhileRowsPassUnderIt() throws {
        let look = State(wrappedValue: ScrollEdgeLook.hard)
        let host = WebRuntime.running {
            Grid { ScrollView { Rectangle().fill(.red).height(900) }.id("scroller") }
                .ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                .scrollEdge(look.wrappedValue, at: .top)
                .width(240).height(160).id("panel")
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        host.settle { node("heading").map { WebRelay.size(of: $0).height == 35 } == true }
        let heading = try XCTUnwrap(node("heading"))
        // What the layer draws beside the heading: each box's height as it stands, and whether it stands over it.
        let shown = {
            try ["ground", "line"].map { part in
                try WebBrowser.number(
                    "e.parentElement.querySelector(':scope > .stateui-inset-\(part)')?.getBoundingClientRect().height ?? 0",
                    on: heading) ?? 0
            }
        }
        XCTAssertEqual(try shown(), [0, 0], "bare at rest")
        for (word, stands, drawn) in [
            (ScrollEdgeLook.hard, 10.0, [35.0, 1]), (.automatic, 10, [35, 0]), (.none, 10, [0, 0]), (.hard, 0, [0, 0]),
        ] {
            look.wrappedValue = word
            try WebBrowser.run("e.scrollTop = \(Int(stands))", on: try XCTUnwrap(node("scroller")))
            host.settle { (try? shown()) == drawn }
            XCTAssertEqual(try shown(), drawn, "\(word), \(stands) on")
        }
    }

    /// A RIGHT-TO-LEFT SCROLLER'S EDGES ARE TOLD FROM THE LEFT: rows running across under a rail at the panel's start - its
    /// right - rest clear of it there and leave it bare; gone on 10, they pass under it and its ground shows.
    func testARightToLeftScrollersEdgesAreToldFromTheLeft() throws {
        let host = WebRuntime.running {
            Grid { ScrollView { Rectangle().fill(.red).width(900).height(100) }.orientations(.horizontal).id("scroller") }
                .ignoresSafeArea(.horizontal)
                .safeAreaInset(edge: .start) { Rectangle().fill(.blue).width(40).id("rail") }
                .layoutDirection(.rightToLeft)
                .width(240).height(160).id("panel")
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        host.settle { node("rail").map { WebRelay.size(of: $0).width == 40 } == true }
        let (rail, scroller) = (try XCTUnwrap(node("rail")), try XCTUnwrap(node("scroller")))
        let drawn = {
            try WebBrowser.number(
                "e.parentElement.querySelector(':scope > .stateui-inset-ground')?.getBoundingClientRect().width ?? 0", on: rail) ?? 0
        }
        XCTAssertEqual(try drawn(), 0, "at rest, the rows clear of the rail")
        try WebBrowser.run("e.scrollLeft = -10", on: scroller)
        host.settle { (try? drawn()) == 40 }
        XCTAssertEqual(try drawn(), 40, "under it")
    }

    /// A CHAIN ASKS ITS OWN SIZE OF THE PAGE: in a column, an inset with a heading 30 tall over a body 100 tall stands
    /// 130 tall, what follows it below - and 100 where the body runs under the heading.
    func testAChainAsksItsOwnSizeOfThePage() throws {
        for under in [false, true] {
            let host = WebRuntime.running {
                VStack {
                    VStack { Text("Body").height(100) }.ignoresSafeArea(under ? .top : []).id("body")
                        .safeAreaInset(edge: .top) { Text("Heading").height(30) }.id("inset")
                    Text("After").id("after")
                }
            }
            let frame = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.frameNumbers() }
            host.settle { frame("after").map { $0[1] > 0 } == true }
            XCTAssertEqual(try XCTUnwrap(frame("inset"))[3], under ? 100 : 130, accuracy: 0.5, "the inset, under: \(under)")
            XCTAssertEqual(try XCTUnwrap(frame("after"))[1], under ? 100 : 130, accuracy: 0.5, "what follows it")
            XCTAssertEqual(try XCTUnwrap(frame("body"))[1], under ? 0 : 30, accuracy: 0.5, "the body")
        }
    }

    /// A CHAIN THE BROWSER RESIZES STANDS ITS VIEWS IN ITS NEW ROOM: a panel made 220 wide and back to 300 by the page
    /// alone - nothing of the application's changing - stands its heading across it and its content beside the rail.
    func testAChainTheBrowserResizesStandsItsViewsInItsNewRoom() throws {
        let host = WebRuntime.running {
            Rectangle().fill(.red).id("content")
                .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100).id("rail") }
                .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(20).id("heading") }
                .height(180).id("panel")
        }
        let frame = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.frameNumbers() }
        host.settle { frame("content").map { $0[2] > 0 } == true }
        let panel = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("panel"))?.native as? WebElement)?.view?.node)
        for width in [220.0, 300] {
            try WebBrowser.run("e.style.width = '\(Int(width))px'", on: panel)
            host.settle { frame("content").map { abs($0[2] - (width - 100)) < 0.5 } == true }
            XCTAssertEqual(try XCTUnwrap(frame("heading"))[2], width, accuracy: 0.5, "the heading across \(width)")
            XCTAssertEqual(try XCTUnwrap(frame("content"))[2], width - 100, accuracy: 0.5, "the content beside the rail")
        }
    }

    /// A CHAIN THE BROWSER NARROWS ASKS THE HEIGHT ITS WORDS TAKE THERE: an inset as tall as its words beside a rail,
    /// made narrower by the page alone, grows as they wrap onto more lines, and what follows it moves down with it -
    /// with nothing reading its frame.
    func testAChainTheBrowserNarrowsAsksTheHeightItsWordsTake() throws {
        let host = WebRuntime.running {
            VStack {
                Text("Words long enough to wrap onto more lines as the room around them narrows, and more again")
                    .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100) }.id("inset")
                Text("After").id("after")
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        let frame = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.frameNumbers() }
        host.settle { frame("after").map { $0[1] > 0 } == true }
        let inset = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("inset"))?.native as? WebElement)?.view?.node)
        try WebBrowser.run("e.style.width = '400px'", on: inset)
        host.settle { frame("inset").map { abs($0[2] - 400) < 0.5 } == true }
        let (wide, below) = (try XCTUnwrap(frame("inset"))[3], try XCTUnwrap(frame("after"))[1])
        try WebBrowser.run("e.style.width = '200px'", on: inset)
        host.settle { frame("inset").map { $0[3] > wide + 1 } == true }
        let tall = try XCTUnwrap(frame("inset"))[3]
        XCTAssertGreaterThan(tall, wide + 1, "taller as its words wrap")
        XCTAssertEqual(try XCTUnwrap(frame("after"))[1] - below, tall - wide, accuracy: 0.5, "what follows moves down")
    }

    /// A CHAIN ASKS THE SIZE ITS CONTENT STATES: a body stated 100 tall under a heading 30 tall stands the inset 130
    /// tall in a column, whatever its words measure.
    func testAChainAsksTheSizeItsContentStates() throws {
        let host = WebRuntime.running {
            VStack {
                Text("Body").height(100)
                    .safeAreaInset(edge: .top) { Text("Heading").height(30) }.id("inset")
                Text("After").id("after")
            }
        }
        let frame = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.frameNumbers() }
        host.settle { frame("after").map { $0[1] > 0 } == true }
        XCTAssertEqual(try XCTUnwrap(frame("inset"))[3], 130, accuracy: 0.5, "the inset")
        XCTAssertEqual(try XCTUnwrap(frame("after"))[1], 130, accuracy: 0.5, "what follows it")
    }

    /// A PICTURE ARRIVING IN A BAND STANDS THE CHAIN AGAIN, with no patch and no resize behind it: its file read after
    /// the chain was placed, the band takes its height and the content stands below it.
    func testAPictureArrivingInABandStandsTheChainAgain() throws {
        let host = WebRuntime.running {
            Rectangle().fill(.red).id("content")
                .safeAreaInset(edge: .top) { Image("nowhere.png") }
                .width(300).height(180)
        }
        let frame = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.frameNumbers() }
        host.settle { frame("content").map { $0[3] > 0 } == true }
        XCTAssertEqual(try XCTUnwrap(frame("content"))[1], 0, accuracy: 0.5, "no picture yet: the content at the top")
        let picture = try XCTUnwrap(host.views(WebImageView.self).first)
        picture.attribute("src", "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='40' height='20'/%3E")
        host.settle { frame("content").map { $0[1] > 0 } == true }
        XCTAssertEqual(try XCTUnwrap(frame("content"))[1], 20, accuracy: 0.5, "below the picture's height")
    }

    /// CONTENT A CHAIN'S TURN MOVES TRAVELS TO ITS NEW PLACE under the panel's law, as any layout's child does: the
    /// inset's spacing grown from 0 to 40, halfway through the content stands halfway there.
    func testContentAChainsTurnMovesTravelsToItsNewPlace() throws {
        let (clock, spacing) = (DriverClock(), State(wrappedValue: 0.0))
        let host = WebRuntime.running(clock: clock) {
            Rectangle().fill(.red).id("content")
                .safeAreaInset(edge: .top, spacing: spacing.wrappedValue) { Rectangle().fill(.blue).height(20) }
                .width(300).height(180).id("panel")
                .motionLaw(.eased(.milliseconds(200), curve: .linear))
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        host.settle { node("content") != nil }
        let (panel, content) = (try XCTUnwrap(node("panel")), try XCTUnwrap(node("content")))
        let top = { () throws -> Double in
            try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().top", on: content))
                - XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().top", on: panel))
        }
        host.settle { (try? top()).map { abs($0 - 20) < 0.5 } == true }
        XCTAssertEqual(try top(), 20, accuracy: 0.5, "below the heading")

        spacing.wrappedValue = 40
        host.step()
        clock.now += 100
        host.frame()
        XCTAssertEqual(try top(), 40, accuracy: 2, "halfway on its way")
        clock.now += 200
        host.frame()
        host.step()
        XCTAssertEqual(try top(), 60, accuracy: 0.5, "40 below the heading")
    }

    /// A CHAIN GROWN BY A PICTURE GROWS THE LAYOUT MEASURING IT: a program that sizes itself by an inset 100 tall
    /// stands 120 tall as a picture 20 tall arrives in the inset's band, and what follows it moves down by as much.
    func testAChainGrownByAPictureGrowsTheLayoutMeasuringIt() throws {
        let host = WebRuntime.running {
            VStack {
                Layout([0]) { _ in
                    Text("Body").height(100)
                        .safeAreaInset(edge: .top) { Image("nowhere.png") }
                } placements: { context in
                    [Placement(context.bounds)]
                }
                .measure { context in context.subviews[0].sizeThatFits() }
                .id("measuring")
                Text("After").id("after")
            }
        }
        let frame = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.frameNumbers() }
        host.settle { frame("after").map { $0[1] > 0 } == true }
        XCTAssertEqual(try XCTUnwrap(frame("measuring"))[3], 100, accuracy: 0.5, "no picture yet")
        let picture = try XCTUnwrap(host.views(WebImageView.self).first)
        picture.attribute("src", "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='40' height='20'/%3E")
        host.settle { frame("measuring").map { $0[3] > 100.5 } == true }
        XCTAssertEqual(try XCTUnwrap(frame("measuring"))[3], 120, accuracy: 0.5, "as tall as the inset grown")
        XCTAssertEqual(try XCTUnwrap(frame("after"))[1], 120, accuracy: 0.5, "what follows moved down")
    }

    /// A CHAIN'S BAND THE BROWSER'S FONT SIZE GROWS MOVES ITS CONTENT, its panel's size the same: the heading's words
    /// at twice the size stand the content below them, and back.
    func testABandTheFontSizeGrowsMovesTheContent() async throws {
        let host = WebRuntime.running {
            Rectangle().fill(.red).id("content")
                .safeAreaInset(edge: .top) { Text("Heading").id("heading") }
                .width(300).height(180).id("panel")
        }
        defer { WebBrowser.ask([("fontSize", .number(16))]) }
        let frame = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.frameNumbers() }
        host.settle { frame("content").map { $0[1] > 0 } == true }
        let standing = try XCTUnwrap(frame("content"))[1]
        for size in [32.0, 16] {
            WebBrowser.ask([("fontSize", .number(size))])
            // The page's word is a job of the UI thread's, which runs as the test gives way.
            for _ in 0..<50 {
                guard frame("heading").map({ ($0[3] > standing * 1.5) == (size == 32) }) != true else { break }
                host.step()
                await Task.yield()
            }
            let heading = try XCTUnwrap(frame("heading"))[3]
            XCTAssertEqual(try XCTUnwrap(frame("content"))[1], heading, accuracy: 0.5, "below the heading at \(size)")
            if size == 32 { XCTAssertGreaterThan(heading, standing * 1.5, "grown") }
        }
    }

    /// A CHAIN KEEPS A NEGATIVE CONTENT ORIGIN: content top-aligned with margins of -12 at its start and -40 at its top,
    /// under a heading 30 tall, stands 12 left of the panel and 10 above it, as its margins say.
    func testAChainKeepsANegativeContentOrigin() throws {
        let host = WebRuntime.running {
            Rectangle().fill(.red).height(100).alignment(vertical: .top)
                .margin(start: -12, top: -40, end: 0, bottom: 0).id("content")
                .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(30) }
                .width(300).height(180).id("panel")
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        host.settle { node("content") != nil && node("panel") != nil }
        let (panel, content) = (try XCTUnwrap(node("panel")), try XCTUnwrap(node("content")))
        let side = { (name: String, node: Int32) in try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().\(name)", on: node)) }
        host.settle { ((try? side("left", content)) ?? 0) - ((try? side("left", panel)) ?? 0) < -1 }
        XCTAssertEqual(try side("left", content) - side("left", panel), -12, accuracy: 0.5, "12 left of the panel")
        XCTAssertEqual(try side("top", content) - side("top", panel), -10, accuracy: 0.5, "10 above it")
    }

    /// A PAGE'S CHAIN STANDS ITS BANDS BELOW THE WINDOW'S BAR AND ITS CONTENT UNDER IT: a heading 35 tall at the page's
    /// content stands below the bar, the scroller ignoring the top runs under both, and keeps clear the bar's depth and
    /// the heading's at once.
    func testAPagesChainStandsItsBandsBelowTheBarAndItsContentUnderIt() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack { ScrollView { Text("First row").height(500) }.id("scroller") }.ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        let top = { (node: Int32) in try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().top", on: node)) }
        let clear = { (node: Int32) in try XCTUnwrap(WebBrowser.clear(.top, of: node)) }
        let bar = "document.querySelector('.stateui-window > .stateui-bar').getBoundingClientRect().bottom"
        host.settle { node("scroller").flatMap { try? top($0) } == 0 }
        let (heading, scroller) = (try XCTUnwrap(node("heading")), try XCTUnwrap(node("scroller")))
        let bars = try XCTUnwrap(WebBrowser.number(bar, on: 0))
        XCTAssertGreaterThan(bars, 0, "a bar over the page")
        XCTAssertEqual(try top(heading), bars, accuracy: 0.5, "below the bar")
        XCTAssertEqual(try top(scroller), 0, accuracy: 0.5, "under the bar")
        XCTAssertEqual(try clear(scroller), bars + 35, accuracy: 0.5, "clear of both at once")
    }

    /// A KEYBOARD COMING UP STANDS A PAGE'S CHAIN ON IT: a foot 40 tall at the page's content stands on the keyboard
    /// once it comes up 200 deep and on the room's foot as it goes, nothing of the application's changing; the
    /// scroller ignoring the bottom runs under both, keeping clear of each.
    func testAKeyboardComingUpStandsAPagesChainOnIt() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                ZStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(.bottom)
                    .safeAreaInset(edge: .bottom) { Text("Foot").height(40).id("foot") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        let keyboard = { (depth: Int) in
            try WebBrowser.run("document.documentElement.style.setProperty('--stateui-keyboard', '\(depth)px')", on: 0)
        }
        defer { _ = try? WebBrowser.run("document.documentElement.style.removeProperty('--stateui-keyboard')", on: 0) }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        let bottom = { (node: Int32) in try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().bottom", on: node)) }
        let clear = { (node: Int32) in
            try XCTUnwrap(WebBrowser.clear(.bottom, of: node))
        }
        host.settle { node("foot") != nil && node("scroller") != nil }
        let (foot, scroller) = (try XCTUnwrap(node("foot")), try XCTUnwrap(node("scroller")))
        let room = try XCTUnwrap(WebBrowser.number("innerHeight", on: 0))
        for depth in [200, 0] {
            try keyboard(depth)
            host.settle { (try? bottom(foot)).map { abs($0 - (room - Double(depth))) < 0.5 } == true }
            XCTAssertEqual(try bottom(foot), room - Double(depth), accuracy: 0.5, "on what stands at the foot, \(depth)")
            XCTAssertEqual(try bottom(scroller), room, accuracy: 0.5, "under both, \(depth)")
            XCTAssertEqual(try clear(scroller), Double(depth) + 40, accuracy: 0.5, "clear of each, \(depth)")
        }
    }

    /// A BOUND EDGE INSIDE A PAGE'S CHAIN MOVES THE PAGE'S ROOM: the content's ignored edges a binding turns - no other
    /// change - let the scroller under the bar and the heading, and back out below them.
    func testABoundEdgeInsideAPagesChainMovesThePagesRoom() throws {
        let edges = State(wrappedValue: SafeAreaEdges())
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(edges.projectedValue)
                    .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        let top = { (node: Int32) in try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().top", on: node)) }
        let clear = { (node: Int32) in try XCTUnwrap(WebBrowser.clear(.top, of: node)) }
        host.settle { node("heading") != nil && node("scroller") != nil }
        let (heading, scroller) = (try XCTUnwrap(node("heading")), try XCTUnwrap(node("scroller")))
        host.settle { ((try? top(heading)) ?? 0) > 0 }
        let bars = try top(heading)
        XCTAssertEqual(try top(scroller), bars + 35, accuracy: 0.5, "below the bar and the heading")
        for (ignored, standing, kept) in [(SafeAreaEdges.top, 0.0, bars + 35), ([], bars + 35, 0)] {
            edges.wrappedValue = ignored
            host.settle { ((try? top(scroller)).map { abs($0 - standing) < 0.5 }) == true }
            XCTAssertEqual(try top(scroller), standing, accuracy: 0.5, "the scroller ignoring \(ignored.rawValue)")
            XCTAssertEqual(try clear(scroller), kept, accuracy: 0.5, "its clearance ignoring \(ignored.rawValue)")
        }
    }

    /// A BOUND EDGE STILL MOVES A PAGE'S ROOM ONCE ITS CHAIN IS GONE: the inset taken away from content an identity scope
    /// keeps, the edge its binding ignores stands the scroller under the bar and back below it, clear of it each time.
    func testABoundPageEdgeStillTurnsAfterItsChainLeaves() throws {
        let (edges, inset) = (State(wrappedValue: SafeAreaEdges.top), State(wrappedValue: true))
        @ViewBuilder func rows() -> some View {
            VStack { ScrollView { Text("First row").height(900) }.id("scroller") }
                .ignoresSafeArea(edges.projectedValue).id("rows")
        }
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                (inset.wrappedValue
                    ? AnyView(rows().safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }) : AnyView(rows()))
                    .identityScope(keeping: ["rows"])
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        let top = { (node: Int32) in try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().top", on: node)) }
        host.settle { node("heading").flatMap { try? top($0) }.map { $0 > 0 } == true }
        let (bars, scroller) = (try top(XCTUnwrap(node("heading"))), try XCTUnwrap(node("scroller")))

        inset.wrappedValue = false
        host.settle { node("heading") == nil && ((try? WebBrowser.clear(.top, of: scroller)).map { abs($0 - bars) < 0.5 }) == true }
        XCTAssertEqual(node("scroller"), scroller, "the same scroller kept")
        for (ignored, standing, kept) in [(SafeAreaEdges.top, 0.0, bars), ([], bars, 0), (.top, 0, bars)] {
            edges.wrappedValue = ignored
            host.settle { ((try? top(scroller)).map { abs($0 - standing) < 0.5 }) == true }
            XCTAssertEqual(try top(scroller), standing, accuracy: 0.5, "the scroller ignoring \(ignored.rawValue)")
            XCTAssertEqual(try XCTUnwrap(WebBrowser.clear(.top, of: scroller)), kept, accuracy: 0.5,
                           "its clearance ignoring \(ignored.rawValue)")
        }
    }

    /// A PAGE'S CHAIN FOLLOWS ITS DEPTHS AT AN UNCHANGED SIZE: depths over the page of 60 and 20 traded for 20 and 60 in
    /// one step - the safe area moved, its size the same - stand the heading and the foot on them and the scroller
    /// clear of each.
    func testAPagesChainFollowsItsDepthsAtAnUnchangedSize() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(.vertical)
                    .safeAreaInset(edge: .bottom) { Text("Foot").height(40).id("foot") }
                    .safeAreaInset(edge: .top) { Text("Heading").height(30).id("heading") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        let side = { (name: String, node: Int32) in try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().\(name)", on: node)) }
        let clear = { (edge: SafeAreaEdge, node: Int32) in
            try XCTUnwrap(WebBrowser.clear(edge, of: node))
        }
        host.settle { node("heading") != nil && node("foot") != nil && node("scroller") != nil }
        let page = try XCTUnwrap((host.runtime.tree.root?.first(type: .page)?.native as? WebElement)?.view?.node)
        let (heading, foot, scroller) = (try XCTUnwrap(node("heading")), try XCTUnwrap(node("foot")), try XCTUnwrap(node("scroller")))
        for (over, under) in [(60.0, 20.0), (20, 60)] {
            try WebBrowser.run(
                "e.style.setProperty('--stateui-over-top', '\(Int(over))px'); e.style.setProperty('--stateui-over-bottom', '\(Int(under))px')",
                on: page)
            let (top, bottom) = (try side("top", page), try side("bottom", page))
            host.settle { ((try? side("top", heading)).map { abs($0 - (top + over)) < 0.5 }) == true }
            XCTAssertEqual(try side("top", heading), top + over, accuracy: 0.5, "the heading below \(over)")
            XCTAssertEqual(try side("bottom", foot), bottom - under, accuracy: 0.5, "the foot above \(under)")
            XCTAssertEqual(try clear(.top, scroller), over + 30, accuracy: 0.5, "clear of the top, \(over)")
            XCTAssertEqual(try clear(.bottom, scroller), under + 40, accuracy: 0.5, "clear of the foot, \(under)")
        }
    }

    /// A FRACTIONAL DEPTH STAYS ON ITS OWN SIDE: bars 35.25 deep over the page's top cover nothing of its foot - the
    /// scroller under them keeps nothing clear there.
    func testAFractionalDepthStaysOnItsOwnSide() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(.vertical)
                    .safeAreaInset(edge: .top) { Text("Heading").height(30).id("heading") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        let clear = { (edge: SafeAreaEdge, node: Int32) in
            try XCTUnwrap(WebBrowser.clear(edge, of: node))
        }
        host.settle { node("heading") != nil && node("scroller") != nil }
        let page = try XCTUnwrap((host.runtime.tree.root?.first(type: .page)?.native as? WebElement)?.view?.node)
        let scroller = try XCTUnwrap(node("scroller"))
        for over in [35.25, 35.75] {
            try WebBrowser.run(
                "e.style.setProperty('--stateui-over-top', '\(over)px'); e.style.setProperty('--stateui-over-bottom', '0px')",
                on: page)
            host.settle { ((try? clear(.top, scroller)).map { abs($0 - (over + 30)) < 0.01 }) == true }
            XCTAssertEqual(try clear(.top, scroller), over + 30, accuracy: 0.01, "clear of the top, \(over)")
            XCTAssertEqual(try clear(.bottom, scroller), 0, accuracy: 0.001, "nothing at the foot, \(over)")
        }
    }

    /// A SCROLLER AT ITS END STAYS THERE AS THE KEYBOARD TURNS: rows run to their last under a foot 40 tall at a page's
    /// content stand at their last as a keyboard comes up 200 deep, stands 120 deep and goes.
    func testAScrollerAtItsEndStaysThereAsTheKeyboardTurns() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                ZStack { ScrollView { Text("First row").height(2000) }.id("scroller") }.ignoresSafeArea(.bottom)
                    .safeAreaInset(edge: .bottom) { Text("Foot").height(40).id("foot") }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        defer { _ = try? WebBrowser.run("document.documentElement.style.removeProperty('--stateui-keyboard')", on: 0) }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        host.settle { node("scroller") != nil }
        let scroller = try XCTUnwrap(node("scroller"))
        let end = { try XCTUnwrap(WebBrowser.number("e.scrollHeight - e.clientHeight", on: scroller)) }
        let offset = { try XCTUnwrap(WebBrowser.number("e.scrollTop", on: scroller)) }
        let clear = { try XCTUnwrap(WebBrowser.clear(.bottom, of: scroller)) }
        try WebBrowser.run("e.scrollTop = e.scrollHeight", on: scroller)
        host.settle { ((try? offset()).flatMap { o in (try? end()).map { abs(o - $0) < 1 } }) == true }
        for depth in [200, 120, 0] {
            try WebBrowser.run("document.documentElement.style.setProperty('--stateui-keyboard', '\(depth)px')", on: 0)
            host.settle { ((try? clear()).map { abs($0 - Double(depth + 40)) < 0.5 }) == true }
            XCTAssertEqual(try offset(), try end(), accuracy: 1, "at its last, the keyboard \(depth) deep")
        }
    }

    /// A PAGE'S FIRST FRAME STANDS WHERE IT STAYS: a heading and a foot around rows let under both, a row of bars at the
    /// page's foot, are read before the page goes on a frame - the first row clear of the heading, the scroller clear
    /// of the foot - and the frames after it move nothing.
    func testAPagesFirstFrameStandsWhereItStays() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                ZStack { ScrollView { Text("First row").height(2000).id("row") }.id("scroller") }.ignoresSafeArea(.vertical)
                    .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                    .safeAreaInset(edge: .bottom) { Text("Foot").height(40).id("foot") }
                    .toolbar(.bottom) { Button("Done") {} }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        let read = { () throws -> [Double] in
            try ["heading", "row", "foot", "scroller"].flatMap { id in
                try ["top", "bottom"].map { side in
                    try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().\(side)", on: XCTUnwrap(node(id))))
                }
            } + [XCTUnwrap(WebBrowser.clear(.bottom, of: XCTUnwrap(node("scroller"))))]
        }
        let first = try read()
        XCTAssertEqual(first[2], first[1], accuracy: 0.5, "the first row right below the heading")
        XCTAssertEqual(first[8], first[7] - first[4], accuracy: 0.5, "clear of the foot and of the bar under it")
        for _ in 0..<5 { WebBrowser.pause() }
        XCTAssertEqual(try read(), first, "nothing moved after the first frame")
    }

    /// A ROW AT ITS END STAYS THERE WHICHEVER WAY IT READS: columns run to their last under a rail at the end that grows
    /// and shrinks stand at their last, left to right and right to left alike - and at their first where they stood so.
    func testARowAtItsEndStaysThereWhicheverWayItReads() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let rail = State(wrappedValue: 40.0)
            let host = WebRuntime.running {
                VStack {
                    ZStack { ScrollView { Text("Columns").width(2000) }.orientations(.horizontal).id("scroller") }.ignoresSafeArea(.end)
                        .safeAreaInset(edge: .end) { Text("Rail").width(rail.wrappedValue).id("rail") }
                        .width(300).height(120)
                }
                .layoutDirection(direction)
            }
            let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
            host.settle { node("scroller").flatMap { try? WebBrowser.clear(.end, of: $0) } == 40 }
            let scroller = try XCTUnwrap(node("scroller"))
            let end = { try XCTUnwrap(WebBrowser.number("e.scrollWidth - e.clientWidth", on: scroller)) }
            let offset = { try XCTUnwrap(WebBrowser.number("Math.abs(e.scrollLeft)", on: scroller)) }
            try WebBrowser.run("e.scrollLeft = \(direction == .rightToLeft ? "-" : "")e.scrollWidth", on: scroller)
            host.settle { ((try? offset()).flatMap { o in (try? end()).map { abs(o - $0) < 1 } }) == true }
            for width in [90.0, 60, 40] {
                rail.wrappedValue = width
                host.settle { (try? WebBrowser.clear(.end, of: scroller)) == width }
                XCTAssertEqual(try offset(), try end(), accuracy: 1, "at its last, \(direction), the rail \(width) wide")
            }
            try WebBrowser.run("e.scrollLeft = 0", on: scroller)
            rail.wrappedValue = 90
            host.settle { (try? WebBrowser.clear(.end, of: scroller)) == 90 }
            XCTAssertEqual(try offset(), 0, accuracy: 1, "at its first, \(direction)")
        }
    }

    /// A PAGE KEEPS ITS DEPTHS OR ITS CHAIN'S CLEARANCE, NEVER THEIR SUM: rows under bars 60 deep keep 60; a chain of 30
    /// and 20 coming keeps 110, going 60, coming again 110 - whichever of its holders places first.
    func testAPageKeepsItsDepthsOrItsChainsClearanceNeverTheirSum() throws {
        let chained = State(wrappedValue: true)
        @ViewBuilder func rows() -> some View {
            let column = VStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(.top).id("rows")
            if chained.wrappedValue {
                column.safeAreaInset(edge: .top) { Text("Inner").height(20) }
                    .safeAreaInset(edge: .top) { Text("Outer").height(30) }
            } else {
                column
            }
        }
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                rows().identityScope(keeping: ["rows"]).pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        let scroller = { (host.runtime.tree.root?.first(type: .scrollView)?.native as? WebElement)?.view?.node }
        let clear = { (node: Int32) in try XCTUnwrap(WebBrowser.clear(.top, of: node)) }
        host.settle { scroller() != nil }
        let page = try XCTUnwrap((host.runtime.tree.root?.first(type: .page)?.native as? WebElement)?.view?.node)
        try WebBrowser.run("e.style.setProperty('--stateui-over-top', '60px')", on: page)
        for (chain, kept) in [(true, 110.0), (false, 60), (true, 110)] {
            chained.wrappedValue = chain
            let node = try XCTUnwrap(scroller())
            host.settle { ((try? clear(node)).map { abs($0 - kept) < 0.5 }) == true }
            XCTAssertEqual(try clear(node), kept, accuracy: 0.5, "the chain standing: \(chain)")
        }
    }

    /// A PAGE'S PADDING TURNS WITH ITS LANGUAGE'S DIRECTION: content ignoring its start, under depths of 12 at the left
    /// and 40 at the right, has the page pad its right alone left to right, its left alone right to left, its right
    /// again - the edges the content says the same.
    func testAPagesPaddingTurnsWithItsLanguagesDirection() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack { ScrollView { Text("First row").height(900) }.id("scroller") }.ignoresSafeArea(.start)
                    .safeAreaInset(edge: .top) { Text("Heading").height(30) }
                    .pageTitle("Notes")
            } destination: { _ in Text("Pushed") }
        }
        let speak = { (direction: String) -> Void in
            host.runtime.environmentChanged {
                if let locale = WebEnvironment.locale(["en", "en-US", "", "h23", "1", direction]) {
                    host.runtime.core.setUserLocale(locale)
                }
            }
        }
        defer { speak("ltr") }
        host.settle { host.runtime.tree.root?.first(type: .scrollView) != nil }
        let page = try XCTUnwrap((host.runtime.tree.root?.first(type: .page)?.native as? WebElement)?.view?.node)
        try WebBrowser.run(
            "e.style.setProperty('--stateui-over-left', '12px'); e.style.setProperty('--stateui-over-right', '40px')", on: page)
        let padding = { (side: String) in try XCTUnwrap(WebBrowser.number("parseFloat(getComputedStyle(e).padding\(side))", on: page)) }
        for (direction, left, right) in [("ltr", 0.0, 40.0), ("rtl", 12, 0), ("ltr", 0, 40)] {
            _ = speak(direction)
            host.settle { ((try? padding("Left")).map { abs($0 - left) < 0.5 }) == true && ((try? padding("Right")).map { abs($0 - right) < 0.5 }) == true }
            XCTAssertEqual(try padding("Left"), left, accuracy: 0.5, "the left, \(direction)")
            XCTAssertEqual(try padding("Right"), right, accuracy: 0.5, "the right, \(direction)")
        }
    }

    /// A HEADING'S GROUND TAKES THE HUE OF ITS OWN PAGE, not the window's: the same strip on a page of another color blurs
    /// in another.
    func testAHeadingsGroundTakesItsPagesHue() throws {
        let color = State(wrappedValue: Color(hex: 0xFF0000))
        let host = WebRuntime.running {
            Grid { ScrollView { Rectangle().fill(.red).height(3000) }.id("scroller") }
                .ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                .pageBackground(color.wrappedValue)
        }
        let node = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        host.settle { node("heading").map { WebRelay.size(of: $0).height == 35 } == true }
        let (heading, scroller) = (try XCTUnwrap(node("heading")), try XCTUnwrap(node("scroller")))
        try WebBrowser.run("e.scrollTop = 100", on: scroller)
        let fill = {
            try WebBrowser.evaluate("""
                (() => { const g = e.parentElement.querySelector(':scope > .stateui-inset-ground');
                  return g && !g.hidden ? getComputedStyle(g).backgroundColor : ''; })()
                """, on: heading) ?? ""
        }
        host.settle { (try? fill())?.isEmpty == false }
        let red = try fill()
        color.wrappedValue = Color(hex: 0x0000FF)
        host.settle { (try? fill()) != red }
        XCTAssertNotEqual(try fill(), red, "the page's color turned, the ground's with it")
    }

    /// A page resize can move a child without resizing it. Its frame reader hears the new position.
    func testAChainResizedByTheBrowserReportsItsFixedSizeChildsNewPlace() throws {
        let read = State(wrappedValue: -1.0)
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Body").width(80).height(20)
                .alignment(horizontal: .end, vertical: .top)
                .samples(\.layoutFrame.x) { read.wrappedValue = $0 }
                .id("body")
                .safeAreaInset(edge: .top) { Text("Heading").height(30) }
                .height(180).id("panel")
        }
        defer { host.finish() }
        let element = { (id: String) in
            host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement
        }
        let panel = try XCTUnwrap(element("panel")?.view?.node)
        let body = try XCTUnwrap(element("body"))
        host.settle { read.wrappedValue >= 0 }

        for width in [300.0, 220, 300] {
            try WebBrowser.run("e.style.width = '\(Int(width))px'", on: panel)
            host.settle { body.frameNumbers().map { abs($0[0] - (width - 80)) < 0.5 } == true }
            let actual = try XCTUnwrap(body.frameNumbers())
            XCTAssertEqual(actual[2], 80, accuracy: 0.5)
            XCTAssertEqual(actual[0], width - 80, accuracy: 0.5)
            host.settle { abs(read.wrappedValue - actual[0]) < 0.5 }
            XCTAssertEqual(read.wrappedValue, actual[0], accuracy: 0.5,
                           "the reader did not hear the browser's placement")
        }
    }

    /// A BAND IS MEASURED AGAIN AS A VIEW IN IT WRITES ITS OWN SIZE: a banner of words beside an icon, its panel made
    /// narrower by the page alone, grows as the words wrap, and the content stands right below it.
    func testABandHoldingAChainOfItsOwnGrowsAsItsWordsWrap() throws {
        let host = WebRuntime.running {
            Rectangle().fill(.red).id("content")
                .safeAreaInset(edge: .top) {
                    Text("Words long enough to wrap onto more lines as the room around them narrows, and more again")
                        .id("words")
                        .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100) }
                }
                .height(300).id("panel")
        }
        let element = { (id: String) in host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement }
        host.settle { element("content")?.frameNumbers().map { $0[1] > 0 } == true }
        let (panel, words) = (try XCTUnwrap(element("panel")?.view), try XCTUnwrap(element("words")?.view))
        for width in [400.0, 200] {
            try WebBrowser.run("e.style.width = '\(Int(width))px'", on: panel.node)
            host.settle { element("content")?.frameNumbers().map { abs($0[2] - width) < 0.5 } == true }
            for _ in 0..<5 { host.step() }
            XCTAssertEqual(
                try XCTUnwrap(element("content")?.frameNumbers())[1],
                WebRelay.fitting(words.node, width: width - 100).height, accuracy: 0.5, "right below the words in \(width)")
        }
    }

    /// AN INSET FADING KEEPS ITS HEIGHT: words wrapped beside a rail stand as tall on every frame of the fade, so what
    /// follows says no other place.
    func testAnInsetFadingKeepsTheHeightItsWordsTake() throws {
        let (clock, shown) = (DriverClock(), State(wrappedValue: 1.0))
        let heard = Received<Double>()
        let host = WebRuntime.running(clock: clock) {
            VStack {
                Text("Words long enough to wrap onto more lines beside the rail, and more again, and more after that")
                    .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100) }
                    .opacity(shown.wrappedValue)
                    .motionLaw(.eased(.milliseconds(200), curve: .linear))
                Text("After").samples(\.layoutFrame) { heard.values.append($0.y) }
            }
            .width(300)
        }
        host.settle { heard.values.last.map { $0 > 30 } == true }
        for _ in 0..<5 { host.step() }
        let standing = try XCTUnwrap(heard.values.last)

        heard.values = []
        shown.wrappedValue = 0.2
        host.step()
        for _ in 0..<5 {
            clock.now += 50
            host.frame()
            host.step()
        }
        XCTAssertEqual(heard.values.filter { abs($0 - standing) > 0.5 }, [], "told another place on the way")
        XCTAssertEqual(heard.values.last ?? standing, standing, accuracy: 0.5, "and where it stands at the end")
    }

    /// A SCROLLER STANDS WHERE IT STOOD AS THE INSET OVER IT GROWS, counted from its first row clear: 100 on under a
    /// heading 30 tall, then 70 and 30 again, its state hears no move.
    func testAScrollersOffsetStandsAsTheInsetOverItGrows() throws {
        let (tall, offset) = (State(wrappedValue: 30.0), State(wrappedValue: Point(x: 0, y: 0)))
        let host = WebRuntime.running(reducesMotion: true) {
            ZStack {
                ScrollView { Rectangle().fill(.red).height(900) }.scrollOffset(offset.projectedValue).id("scroller")
            }
            .ignoresSafeArea(.top)
            .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(tall.wrappedValue) }
            .width(300).height(200)
        }
        let node = { (host.runtime.tree.root?.first(id: .named("scroller"))?.native as? WebElement)?.view?.node }
        host.settle { node().flatMap { try? WebBrowser.clear(.top, of: $0) } == 30 }
        let scroller = try XCTUnwrap(node())
        offset.wrappedValue = Point(x: 0, y: 100)
        host.settle { (try? WebBrowser.number("e.scrollTop", on: scroller)) == 100 }

        for height in [70.0, 30] {
            tall.wrappedValue = height
            host.settle { (try? WebBrowser.clear(.top, of: scroller)) == height }
            for _ in 0..<5 { host.step() }
            XCTAssertEqual(try WebBrowser.number("e.scrollTop", on: scroller) ?? -1, 100, accuracy: 0.5, "under \(height)")
            XCTAssertEqual(offset.wrappedValue.y, 100, accuracy: 0.5, "its state under \(height)")
        }
    }

    /// A plain page's scroller standing a little short of its end stands there still as its content is let under the keyboard and
    /// back out: only one at its end is kept at it.
    func testAPlainScrollerShortOfItsEndStaysWhereItStoodAsAnEdgeTurns() throws {
        let edges = State(wrappedValue: SafeAreaEdges())
        let host = WebRuntime.running(reducesMotion: true) {
            ScrollView { Rectangle().fill(.red).height(3000) }.ignoresSafeArea(edges.projectedValue)
        }
        let scroll = try XCTUnwrap(
            (host.runtime.tree.root?.first(type: .scrollView)?.native as? WebElement)?.view?.node)
        let number = { (script: String) in try XCTUnwrap(WebBrowser.number(script, on: scroll)) }
        defer { host.viewportMoved(layout: 800, top: 0, visible: 800, scale: 1) }
        host.viewportMoved(layout: 800, top: 0, visible: 600, scale: 1)
        for _ in 0..<3 { host.step() }

        try WebBrowser.run("e.scrollTop = e.scrollHeight - e.clientHeight - 30", on: scroll)
        host.step()
        let stood = try number("e.scrollTop")
        for ignored in [SafeAreaEdges.bottom, []] {
            edges.wrappedValue = ignored
            host.settle { (try? WebBrowser.clear(.bottom, of: scroll)) == (ignored.isEmpty ? 0 : 200) }
            for _ in 0..<3 { host.step() }
            XCTAssertEqual(try number("e.scrollTop"), stood, accuracy: 1, "ignoring \(ignored.rawValue)")
        }
    }

    /// A PLAIN PAGE'S SCROLLER LEFT AT ITS END STAYS THERE AS THE KEYBOARD RISES, as one under an inset does.
    func testAPlainScrollerKeepsItsEndAsTheKeyboardRises() throws {
        let host = WebRuntime.running(reducesMotion: true) {
            ScrollView { Rectangle().fill(.red).height(3000) }
                .ignoresSafeArea(.bottom)
        }
        let scroll = try XCTUnwrap(
            (host.runtime.tree.root?.first(type: .scrollView)?.native
                as? WebElement)?.view?.node)
        let reach = {
            try XCTUnwrap(WebBrowser.number(
                "e.scrollHeight - e.clientHeight", on: scroll))
        }
        let offset = {
            try XCTUnwrap(WebBrowser.number("e.scrollTop", on: scroll))
        }

        try WebBrowser.run("e.scrollTop = e.scrollHeight", on: scroll)
        host.step()
        let before = try reach()
        XCTAssertGreaterThan(before, 0)
        XCTAssertEqual(try offset(), before, accuracy: 1)

        defer { host.viewportMoved(layout: 800, top: 0, visible: 800, scale: 1) }
        host.viewportMoved(layout: 800, top: 0, visible: 600, scale: 1)
        host.settle { ((try? reach()) ?? 0) >= before + 199 }
        for _ in 0..<3 { host.step() }

        XCTAssertEqual(try reach(), before + 200, accuracy: 1)
        XCTAssertEqual(try offset(), try reach(), accuracy: 1,
                       "the last message stayed above the keyboard")
    }

    /// A PLAIN PAGE'S LIST COUNTS NO ROW BEHIND THE KEYBOARD AS SEEN.
    func testAPlainListsVisibleRoomExcludesTheKeyboard() throws {
        let host = WebRuntime.running(reducesMotion: true) {
            ItemsView(0..<100) { Text("Row \($0)").height(40) }
                .ignoresSafeArea(.bottom)
        }
        let list = try XCTUnwrap(
            (host.runtime.tree.root?.first(type: .itemsView)?.native
                as? WebElement)?.view as? WebItemsView)
        defer { host.viewportMoved(layout: 800, top: 0, visible: 800, scale: 1) }

        host.viewportMoved(layout: 800, top: 0, visible: 600, scale: 1)
        host.settle { list.holders.viewportInsets.bottom == 200 }

        XCTAssertEqual(list.holders.viewportInsets.bottom, 200,
                       "covered rows are outside the visible viewport")
    }

    func testABoundMarginChangesAPlainScrollersClearance() throws {
        let margin = State(wrappedValue:
            Insets(start: 0, top: 0, end: 0, bottom: 80))
        let host = WebRuntime.running(reducesMotion: true) {
            ScrollView { Rectangle().fill(.red).height(3000) }
                .ignoresSafeArea(.bottom)
                .margin(margin.projectedValue)
        }
        defer {
            host.viewportMoved(layout: 800, top: 0, visible: 800, scale: 1)
            host.finish()
        }
        let scroll = try XCTUnwrap(host.views(WebScrollView.self).first)
        host.viewportMoved(layout: 800, top: 0, visible: 600, scale: 1)
        let clear = { try WebBrowser.clear(.bottom, of: scroll.node) }
        host.settle { (try? clear()) == 120 }
        XCTAssertEqual(try clear(), 120)

        margin.wrappedValue = Insets(0)
        host.settle { (try? clear()) == 200 }
        XCTAssertEqual(try clear(), 200,
                       "the scroller moved under another 80 points of keyboard")
    }
}
