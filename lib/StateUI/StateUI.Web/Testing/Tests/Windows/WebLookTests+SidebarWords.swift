// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
@_spi(Host) import StateUIConformance
import XCTest

/// The detail's words beside a sidebar view's sidebar as it hides and shows, laid out by the browser.
extension WebLookTests {
    /// As the sidebar beside the detail hides and shows, a text's box in the detail - alone in it, filling it, or in
    /// a stack a change rearranges amid the slide - grows with the slide from the box it stood in to the one it rests
    /// in, its words laid out where it rests from the start, cut by the box; resting, it stands by itself again.
    func testTheDetailsTextsGrowWithTheSlideTheirWordsWhereTheyRest() throws {
        for alone in [true, false] {
            let clock = DriverClock()
            let shows = State(wrappedValue: true)
            let above = State(wrappedValue: false)
            let host = WebRuntime.running(clock: clock) {
                SidebarView {
                    Text("Folders").pageTitle("Library")
                } detail: {
                    if alone {
                        Text(String(repeating: "Words that wrap across the detail. ", count: 30)).id("words")
                    } else {
                        VStack {
                            if above.wrappedValue { Text("Above") }
                            Text(String(repeating: "Words that wrap across the detail. ", count: 30)).id("words")
                        }
                    }
                }
                .showsSidebar(shows.projectedValue)
            }
            let name = alone ? "alone" : "in a stack"
            let split = "document.querySelector('.stateui-split')"
            let sidebar = { try? WebBrowser.evaluate("\(split)?.dataset.sidebar", on: 0) }
            host.settle { sidebar() == "shown" }
            let text = try XCTUnwrap(
                (host.runtime.tree.root?.first(id: .named("words"))?.native as? WebElement)?.view?.node)
            let box = { (side: String) throws -> Double in
                try WebBrowser.number("e.getBoundingClientRect().\(side)", on: text) ?? -1
            }
            let detail = {
                try WebBrowser.number("document.querySelector('.stateui-detail').getBoundingClientRect().width", on: 0) ?? -1
            }
            let inner = { try WebBrowser.number("e.firstElementChild?.getBoundingClientRect().width ?? -1", on: text) ?? -1 }
            var stood = (room: try detail(), width: try box("width"), height: try box("height"))

            for (shown, way) in [(false, "out"), (true, "in")] {
                shows.wrappedValue = shown
                host.step()
                _ = try WebBrowser.evaluate(
                    "(\(split).getAnimations().forEach((a) => { a.pause(); a.currentTime = 160 }), 'held')", on: 0)
                clock.now += 160
                host.frame()
                let (room, height, words) = (try detail(), try box("height"), try inner())
                let cut = try WebBrowser.evaluate("getComputedStyle(e).overflow", on: text)
                var heightAfterChange = height
                if !alone, !shown {
                    above.wrappedValue = true
                    host.step()
                    clock.now += 16
                    host.frame()
                    heightAfterChange = try box("height")
                }
                _ = try WebBrowser.evaluate("(\(split).getAnimations().forEach((a) => a.finish()), 'done')", on: 0)
                clock.now += 400
                host.frame()
                host.settle { (try? WebBrowser.number("\(split).getAnimations().length", on: 0)) == 0 }
                let rests = (room: try detail(), width: try box("width"), height: try box("height"))
                let progress = (room - stood.room) / (rests.room - stood.room)
                let expected = stood.height + (rests.height - stood.height) * progress

                XCTAssertGreaterThan(abs(rests.room - stood.room), 100, "\(name), sliding \(way), the room changed")
                // Alone, the text fills the page's whole height.
                if !alone {
                    XCTAssertGreaterThan(abs(rests.height - stood.height), 10, "\(name), sliding \(way), its height changed")
                }
                XCTAssertEqual(height, expected, accuracy: 1.5, "\(name), sliding \(way), its box as far as the room at \(progress)")
                XCTAssertEqual(heightAfterChange, expected, accuracy: 1.5, "\(name), sliding \(way), so after a change rearranged it")
                XCTAssertEqual(words, rests.width, accuracy: 1, "\(name), sliding \(way), its words where it rests")
                XCTAssertEqual(cut, "hidden", "\(name), sliding \(way), cut by its box")
                XCTAssertEqual(try inner(), -1, "\(name), slid \(way), its words its own again")
                XCTAssertEqual(try WebBrowser.evaluate("e.style.height", on: text), "", "\(name), slid \(way), its own height")
                stood = rests
                above.wrappedValue = false
                host.step()
                host.settle { true }
                stood = (room: try detail(), width: try box("width"), height: try box("height"))
            }
        }
    }

    /// The sidebar turned back amid its slide turns the detail's text back from where its box stands - no jump - its
    /// words laid out in the box it set out from.
    func testATurnAmidTheSlideTurnsTheTextBackFromWhereItStands() throws {
        let clock = DriverClock()
        let shows = State(wrappedValue: true)
        let host = WebRuntime.running(clock: clock) {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 30)).id("words") }
            }
            .showsSidebar(shows.projectedValue)
        }
        let split = "document.querySelector('.stateui-split')"
        let sidebar = { try? WebBrowser.evaluate("\(split)?.dataset.sidebar", on: 0) }
        host.settle { sidebar() == "shown" }
        let text = try XCTUnwrap(
            (host.runtime.tree.root?.first(id: .named("words"))?.native as? WebElement)?.view?.node)
        let height = { try WebBrowser.number("e.getBoundingClientRect().height", on: text) ?? -1 }
        let inner = { try WebBrowser.number("e.firstElementChild?.getBoundingClientRect().width ?? -1", on: text) ?? -1 }
        let started = try WebBrowser.number("e.getBoundingClientRect().width", on: text) ?? -1

        shows.wrappedValue = false
        host.step()
        _ = try WebBrowser.evaluate(
            "(\(split).getAnimations().forEach((a) => { a.pause(); a.currentTime = 160 }), 'held')", on: 0)
        clock.now += 160
        host.frame()
        let midway = try height()
        // The page holds the turn the moment it starts: the page goes on while the program waits, so a hold asked for
        // after the turn lets a slow machine run it - its end lays the texts out at rest - first.
        defer { _ = try? WebBrowser.evaluate("(delete document.body.dataset.turnHeld, 'cleared')", on: 0) }
        _ = try WebBrowser.evaluate("""
            (\(split).addEventListener('transitionrun', () => {
                document.getAnimations().forEach((a) => { a.pause(); a.currentTime = 0 })
                document.body.dataset.turnHeld = 'yes'
            }, { once: true }), 'armed')
            """, on: 0)
        shows.wrappedValue = true
        host.step()
        host.settle { (try? WebBrowser.evaluate("document.body.dataset.turnHeld", on: 0)) == "yes" }
        WebBrowser.pause()
        clock.now += 16
        host.frame()

        XCTAssertEqual(try height(), midway, accuracy: 1.5, "turned, its box where it stood")
        XCTAssertEqual(try inner(), started, accuracy: 1, "its words where it set out")
    }

    /// A button filling the detail, its long words wrapping: as the sidebar hides and shows, its words stand in the
    /// room they will rest in the whole way.
    func testADetailsButtonsWordsStandWhereTheyRestAsTheSidebarSlides() throws {
        let (clock, shows) = (DriverClock(), State(wrappedValue: true))
        let host = WebRuntime.running(clock: clock) {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                VStack {
                    Button(String(repeating: "Words that wrap across the button. ", count: 30)) {}
                        .lineBreak(.wordWrap).id("button")
                }
            }
            .showsSidebar(shows.projectedValue)
        }
        let button = try shownNode(host, "button")
        let words = { try WebBrowser.number("e.querySelector(':scope > span').getBoundingClientRect().width", on: button) ?? -1 }

        for (shown, way) in [(false, "out"), (true, "in")] {
            let (midway, rests) = try slid(host, clock, shows, to: shown, read: words)
            XCTAssertEqual(midway, rests, accuracy: 1, "sliding \(way), its words where they rest")
        }
    }

    /// Right to left, a text in the detail stands its words at its own start - its right - as the sidebar slides.
    func testADetailsWordsRightToLeftStandAtItsStartAsTheSidebarSlides() throws {
        let (clock, shows) = (DriverClock(), State(wrappedValue: true))
        let host = WebRuntime.running(clock: clock) {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 30)).id("words") }
                    .layoutDirection(.rightToLeft)
            }
            .showsSidebar(shows.projectedValue)
        }
        let text = try shownNode(host, "words")
        let fromEnd = {
            try WebBrowser.number(
                "e.getBoundingClientRect().right - (e.firstElementChild ?? e).getBoundingClientRect().right", on: text) ?? -1
        }

        for (shown, way) in [(false, "out"), (true, "in")] {
            let (midway, _) = try slid(host, clock, shows, to: shown, read: fromEnd)
            XCTAssertEqual(midway, 0, accuracy: 1, "sliding \(way), its words at its right")
        }
    }

    /// A text in the detail drawn at twice its size is bound by its own size, not the size it is drawn at.
    func testADetailsScaledTextIsBoundByItsOwnSize() throws {
        let (clock, shows) = (DriverClock(), State(wrappedValue: true))
        let host = WebRuntime.running(clock: clock) {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 30)).scale(2).id("words") }
            }
            .showsSidebar(shows.projectedValue)
        }
        let text = try shownNode(host, "words")
        let detail = {
            try WebBrowser.number("document.querySelector('.stateui-detail').getBoundingClientRect().width", on: 0) ?? -1
        }
        let height = { try WebBrowser.number("e.offsetHeight", on: text) ?? -1 }
        var stood = (room: try detail(), height: try height())

        for (shown, way) in [(false, "out"), (true, "in")] {
            let (midway, rests) = try slid(host, clock, shows, to: shown) { (room: try detail(), height: try height()) }
            let progress = (midway.room - stood.room) / (rests.room - stood.room)
            XCTAssertEqual(
                midway.height, stood.height + (rests.height - stood.height) * progress, accuracy: 1.5,
                "sliding \(way), as tall as its own box at \(progress)")
            stood = rests
        }
    }

    /// The node of the view shown for the element `id` on `host`.
    private func shownNode(_ host: WebRuntime, _ id: String) throws -> Int32 {
        let split = "document.querySelector('.stateui-split')"
        host.settle { (try? WebBrowser.evaluate("\(split)?.dataset.sidebar", on: 0)) == "shown" }
        return try XCTUnwrap((host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node)
    }

    /// Hides or shows the sidebar on `host`, reading `read` with the style sheet's slide held at 160 ms and again once
    /// it rests.
    private func slid<Read>(
        _ host: WebRuntime, _ clock: DriverClock, _ shows: State<Bool>, to shown: Bool, read: () throws -> Read
    ) throws -> (midway: Read, rests: Read) {
        let split = "document.querySelector('.stateui-split')"
        shows.wrappedValue = shown
        host.step()
        _ = try WebBrowser.evaluate(
            "(\(split).getAnimations().forEach((a) => { a.pause(); a.currentTime = 160 }), 'held')", on: 0)
        clock.now += 160
        host.frame()
        let midway = try read()
        _ = try WebBrowser.evaluate("(\(split).getAnimations().forEach((a) => a.finish()), 'done')", on: 0)
        clock.now += 400
        host.frame()
        host.settle { (try? WebBrowser.number("\(split).getAnimations().length", on: 0)) == 0 }
        return (midway, try read())
    }

    /// With motion reduced, the sidebar beside the detail hidden and shown again: the detail's words rest as tall as
    /// they are in the room they rest in, cut nowhere, never framed.
    func testWithMotionReducedTheDetailsWordsRestAsTallAsTheyAre() throws {
        let shows = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 30)).id("words") }
            }
            .showsSidebar(shows.projectedValue)
        }
        let split = "document.querySelector('.stateui-split')"
        let sidebar = { try? WebBrowser.evaluate("\(split)?.dataset.sidebar", on: 0) }
        host.settle { sidebar() == "shown" }
        let text = try XCTUnwrap(
            (host.runtime.tree.root?.first(id: .named("words"))?.native as? WebElement)?.view?.node)

        for (shown, name) in [(false, "hidden"), (true, "shown"), (false, "hidden again")] {
            shows.wrappedValue = shown
            host.step()
            let framed = try WebBrowser.evaluate("String(e.firstElementChild !== null)", on: text)
            host.settle { sidebar() == (shown ? "shown" : "hidden") }
            host.settle { (try? WebBrowser.number("\(split).getAnimations().length", on: 0)) == 0 }
            let height = try WebBrowser.number("e.getBoundingClientRect().height", on: text) ?? -1
            let needs = try WebBrowser.number("e.scrollHeight", on: text) ?? -2
            let width = try WebBrowser.number("e.getBoundingClientRect().width", on: text) ?? -1

            XCTAssertEqual(framed, "false", "\(name), its words never framed")
            XCTAssertGreaterThan(height, 0, "\(name), shown")
            XCTAssertEqual(height, needs, accuracy: 1, "\(name), as tall as its words, \(width) wide")
        }
    }
}
