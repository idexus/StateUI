// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
@_spi(Host) import StateUIConformance
import XCTest

/// A control wears the page's stylesheet wherever it stands - in the window's room, on a sheet, over every page, in a
/// popover - and takes a tap at once there. The browser draws, so the suite runs it in a browser
/// (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebLookTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A SPLIT BUTTON STANDS AS ONE BUTTON: as tall and as wide as a plain one beside it, its words where the padding
    /// starts them, its arrow's line after them by its gap, within the button; every point just inside its edges runs
    /// its action or opens its menu - none falls between; disabled, it dims whole and neither part takes a press.
    func testASplitButtonStandsAsOneButton() throws {
        let (heard, enabled) = (Received<String>(), State(wrappedValue: true))
        let host = WebRuntime.running {
            VStack {
                Button("Save") { heard.values.append("save") }.menu { Button("As PDF") {} }.isEnabled(enabled.projectedValue)
                Button("Save") {}
            }
            .alignment(horizontal: .start)
        }
        for _ in 0..<5 { host.step() }
        let (split, plain) = (host.views(WebButtonView.self)[0], host.views(WebButtonView.self)[1])
        let box = { (node: Int32, selector: String?) throws -> [Double] in
            let target = selector.map { "e.querySelector('\($0)')" } ?? "e"
            return try WebBrowser.evaluate(
                "((b) => [b.left, b.top, b.right, b.bottom].join(' '))(\(target).getBoundingClientRect())", on: node
            )?.split(separator: " ").compactMap { Double($0) } ?? []
        }
        let (outer, words, arrow) = (try box(split.node, nil), try box(split.node, "span"), try box(split.node, ".stateui-split-arrow"))
        let same = try box(plain.node, nil)
        XCTAssertEqual(outer[3] - outer[1], same[3] - same[1], accuracy: 0.5, "as tall as a plain button")
        XCTAssertEqual(outer[2] - outer[0], same[2] - same[0], accuracy: 0.5, "as wide, in one column")
        XCTAssertEqual(words[0] - outer[0], 15, accuracy: 1, "the words where the padding starts them")
        XCTAssertEqual(arrow[0] - words[2], 10, accuracy: 1, "the arrow after them by its gap")
        XCTAssertLessThanOrEqual(arrow[2], outer[2] + 0.5, "the arrow within the button")

        // What a click at a point did: the action heard, the menu open - taken down again - or nothing.
        let clicked = { (x: Double, y: Double) -> String in
            let before = heard.values.count
            for type in ["mousePressed", "mouseReleased"] {
                WebBrowser.ask([("mouse", .words(type)), ("x", .number(x)), ("y", .number(y))])
            }
            for _ in 0..<3 { host.step() }
            let opened = (try? WebBrowser.truth("!!document.querySelector('.stateui-menu:popover-open')", on: 0)) ?? false
            if opened {
                WebBrowser.ask([("key", .words("Escape"))])
                for _ in 0..<3 { host.step() }
            }
            return heard.values.count > before ? "action" : opened ? "menu" : "nothing"
        }
        let (left, top, right, bottom) = (outer[0], outer[1], outer[2], outer[3])
        let (middle, wordsX, arrowX) = ((top + bottom) / 2, (words[0] + words[2]) / 2, (arrow[0] + arrow[2]) / 2)
        let edges = [(left + 2, middle), (right - 2, middle), (wordsX, top + 2), (wordsX, bottom - 2),
                     (arrowX, top + 2), (arrowX, bottom - 2)]
        for (x, y) in edges {
            XCTAssertNotEqual(clicked(x, y), "nothing", "a click just inside an edge at \(x), \(y)")
        }
        XCTAssertEqual(clicked(wordsX, middle), "action", "its words run its action")
        XCTAssertEqual(clicked(arrowX, middle), "menu", "its arrow opens its menu")

        enabled.wrappedValue = false
        for _ in 0..<5 { host.step() }
        XCTAssertLessThan(try WebBrowser.number("Number(getComputedStyle(e).opacity)", on: split.node) ?? 1, 0.6, "dimmed whole")
        XCTAssertEqual(clicked(wordsX, middle), "nothing", "disabled, its words take no press")
        XCTAssertEqual(clicked(arrowX, middle), "nothing", "nor its arrow")
    }

    /// A SPLIT WEARS WHAT A PLAIN BUTTON WEARS: the padding the application writes stands around its words as around a
    /// plain button's - their offset, its height - and every point just inside its edges is one of its parts, no ring
    /// of padding between; the main action's role colors it whole, as a plain button; its keys are its button's.
    func testASplitWearsWhatAPlainButtonWears() throws {
        let heard = Received<String>()
        let host = WebRuntime.running {
            VStack {
                Button("Save") { heard.values.append("save") }.menu { Button("As PDF") {} }
                    .padding(horizontal: 20, vertical: 12).alignment(horizontal: .start)
                Button("Save") {}.padding(horizontal: 20, vertical: 12).alignment(horizontal: .start)
                Button("Send") {}.menu { Button("Later") {} }.role(.primary).keyboardShortcut(.f10)
                Button("Send") {}.role(.primary).keyboardShortcut(.f10)
            }
        }
        for _ in 0..<5 { host.step() }
        let buttons = host.views(WebButtonView.self)
        let box = { (view: WebDOMView, selector: String?) throws -> [Double] in
            let target = selector.map { "e.querySelector('\($0)')" } ?? "e"
            return try WebBrowser.evaluate(
                "((b) => [b.left, b.top, b.right, b.bottom].join(' '))(\(target).getBoundingClientRect())", on: view.node
            )?.split(separator: " ").compactMap { Double($0) } ?? []
        }
        let (split, plain) = (try box(buttons[0], nil), try box(buttons[1], nil))
        let (splitWords, plainWords) = (try box(buttons[0], "span"), try box(buttons[1], "span"))
        XCTAssertEqual(splitWords[0] - split[0], plainWords[0] - plain[0], accuracy: 1, "the words where its padding starts them")
        XCTAssertEqual(splitWords[1] - split[1], plainWords[1] - plain[1], accuracy: 1, "and from its top")
        XCTAssertEqual(split[3] - split[1], plain[3] - plain[1], accuracy: 1, "as tall")
        // What a click at a point did: the action heard, the menu open - taken down again - or nothing.
        let clicked = { (x: Double, y: Double) -> String in
            let before = heard.values.count
            for type in ["mousePressed", "mouseReleased"] {
                WebBrowser.ask([("mouse", .words(type)), ("x", .number(x)), ("y", .number(y))])
            }
            for _ in 0..<3 { host.step() }
            let opened = (try? WebBrowser.truth("!!document.querySelector('.stateui-menu:popover-open')", on: 0)) ?? false
            if opened {
                WebBrowser.ask([("key", .words("Escape"))])
                for _ in 0..<3 { host.step() }
            }
            return heard.values.count > before ? "action" : opened ? "menu" : "nothing"
        }
        let middle = (split[1] + split[3]) / 2
        for (x, y) in [(split[0] + 2, middle), (split[2] - 2, middle), (splitWords[0], split[1] + 2), (splitWords[0], split[3] - 2)] {
            XCTAssertNotEqual(clicked(x, y), "nothing", "a click just inside an edge at \(x), \(y)")
        }

        let look = { (view: WebDOMView, property: String) in
            try WebBrowser.evaluate("getComputedStyle(e).\(property)", on: view.node) ?? ""
        }
        XCTAssertEqual(try look(buttons[2], "backgroundColor"), try look(buttons[3], "backgroundColor"), "the main action's fill")
        XCTAssertEqual(try look(buttons[2].named, "color"), try look(buttons[3].named, "color"), "its words' color")
        let keys = "e.getAttribute('aria-keyshortcuts')"
        XCTAssertEqual(try WebBrowser.evaluate(keys, on: buttons[2].named.node), try WebBrowser.evaluate(keys, on: buttons[3].node),
                       "its keys, its button's")
        XCTAssertNotNil(try WebBrowser.evaluate(keys, on: buttons[3].node))
    }

    func testAControlOnASheetWearsTheStylesheet() throws {
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                VStack { Toggle(true).kind(.switch); Button("Done") }
            }
        }
        host.settle { (try? WebBrowser.number("document.querySelectorAll('dialog[open]').length", on: 0)) == 1 }

        XCTAssertEqual(try look("dialog[open] input.stateui-switch", "appearance"), "none", "the page's switch")
        XCTAssertEqual(try look("dialog[open] .stateui-sheet-room button", "touchAction"), "manipulation", "a tap at once")
    }

    func testAControlInAPopoverWearsTheStylesheet() throws {
        let host = WebRuntime.running {
            Button("Filters").popover(isPresented: State(wrappedValue: true).projectedValue) {
                VStack { Toggle(true).kind(.switch); Button("Done") }
            }
        }
        host.settle { (try? WebBrowser.number("document.querySelectorAll('.stateui-popover input').length", on: 0)) == 1 }

        XCTAssertEqual(try look(".stateui-popover input.stateui-switch", "appearance"), "none", "the page's switch")
        XCTAssertEqual(try look(".stateui-popover button", "touchAction"), "manipulation", "a tap at once")
    }

    /// A question stands as tall as what it says, its buttons side by side at their own height - also where the
    /// browser stretches a modal dialog with no height of its own over the window, as WebKit does.
    func testAQuestionStandsAsTallAsWhatItSays() throws {
        _ = WebRuntime.running { Text("Beneath") }
        let call = HostActCall(
            act: .confirm,
            arguments: [
                .string(""), .string(""), .string("Delete draft?"), .string("Gone for good"), .string("Delete"),
                .string("Keep"),
            ],
            completion: nil)
        let asked = WebQuestion(try XCTUnwrap(HostQuestion(call))) { _ in }
        asked.show()
        defer { asked.withdraw() }
        try withExtendedLifetime(asked) {
            let dialog = "document.querySelector('dialog.stateui-question[open]')"
            let height = try XCTUnwrap(WebBrowser.number("\(dialog).getBoundingClientRect().height", on: 0))
            let window = try XCTUnwrap(WebBrowser.number("innerHeight", on: 0))
            let buttons = try XCTUnwrap(WebBrowser.evaluate(
                "[...\(dialog).querySelectorAll('button')].map(b => { const r = b.getBoundingClientRect(); return r.top + ',' + r.height; }).join(';')",
                on: 0))
            XCTAssertLessThan(height, window / 2, "the dialog as tall as what it says")
            let places = buttons.split(separator: ";").map { $0.split(separator: ",").compactMap { Double($0) } }
            XCTAssertEqual(places.count, 2)
            XCTAssertEqual(places.map { $0[0] }.max(), places.map { $0[0] }.min(), "the buttons side by side")
            XCTAssertLessThan(places.map { $0[1] }.max() ?? 0, 60, "each at its own height")
        }
    }

    /// A QUESTION STANDS RAISED IN THE DARK: lighter than the window the shade darkens around it, so its words and
    /// buttons stand apart from what lies beneath - a dialog as dark as the page reads as a hole in the shade.
    func testAQuestionStandsRaisedInTheDark() throws {
        _ = WebRuntime.running { Text("Beneath") }
        try WebBrowser.run("document.documentElement.style.colorScheme = 'dark'")
        defer { try? WebBrowser.run("document.documentElement.style.colorScheme = ''") }
        let call = HostActCall(
            act: .confirm,
            arguments: [
                .string(""), .string(""), .string("Delete draft?"), .string("Gone for good"), .string("Delete"),
                .string("Keep"),
            ],
            completion: nil)
        let asked = WebQuestion(try XCTUnwrap(HostQuestion(call))) { _ in }
        asked.show()
        defer { asked.withdraw() }
        try withExtendedLifetime(asked) {
            let dialog = "document.querySelector('dialog.stateui-question[open]')"
            // Past the dialog's rise, so its own color reads.
            try WebBrowser.run("\(dialog).getAnimations().forEach((a) => a.finish())")
            let box = try XCTUnwrap(WebBrowser.evaluate(
                "((r) => [r.left, r.top, r.bottom].join(' '))(\(dialog).getBoundingClientRect())", on: 0)
            ).split(separator: " ").compactMap { Double($0) }
            let colors = (WebBrowser.ask([("pixel", .points([
                Point(x: box[0] + 6, y: box[2] - 6), Point(x: max(2, box[0] / 2), y: box[1] + 6),
            ]))]) ?? "").split(separator: ",").compactMap { Double($0) }
            XCTAssertEqual(colors.count, 8)
            let lightness = { (at: Int) -> Double in
                // Each channel's light, near enough by its square.
                let linear = colors[at..<at + 3].map { ($0 / 255) * ($0 / 255) }
                return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
            }
            let (raised, shaded) = (lightness(0), lightness(4))
            XCTAssertGreaterThan((raised + 0.05) / (shaded + 0.05), 1.3, "the dialog against the shade: \(colors)")
        }
    }

    /// A popover stands as tall as what it holds: its height is the page's `auto`, never the browser's own
    /// `fit-content`, which WebKit stretches over the whole window.
    func testAPopoverStandsAsTallAsWhatItHolds() throws {
        let host = WebRuntime.running {
            Button("Filters").popover(isPresented: State(wrappedValue: true).projectedValue) {
                VStack { Toggle(true).kind(.switch); Button("Done") }
            }
        }
        let popover = "document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.number("\(popover) ? 1 : 0", on: 0)) == 1 }

        let height = try XCTUnwrap(WebBrowser.number("\(popover).getBoundingClientRect().height", on: 0))
        let window = try XCTUnwrap(WebBrowser.number("innerHeight", on: 0))
        let declared = try WebBrowser.evaluate("""
            [...document.styleSheets].flatMap(s => { try { return [...s.cssRules]; } catch { return []; } })
              .filter(r => r.style?.height && \(popover).matches(r.selectorText)).map(r => r.style.height).join(" | ")
            """, on: 0)
        XCTAssertLessThan(height, window / 2, "as tall as what it holds")
        XCTAssertEqual(declared, "auto", "the page's height, not the browser's")
    }

    /// A sheet stands as large as its page asks, within the dialog's room; one holding a stack, whose pages come and
    /// go, at the dialog's standard size. Its parts stand in a column: WebKit stretches a modal dialog laid out as a
    /// grid over the window, whatever height it asks.
    func testASheetStandsAsLargeAsItsPageAndAStacksAtTheStandardSize() throws {
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                VStack { Text("A short note"); Button("Done") }.padding(24)
            }
        }
        let dialog = "document.querySelector('dialog.stateui-sheet[open]')"
        host.settle { (try? WebBrowser.number("\(dialog) ? 1 : 0", on: 0)) == 1 }
        let window = try XCTUnwrap(WebBrowser.evaluate("innerWidth + ',' + innerHeight", on: 0))
            .split(separator: ",").compactMap { Double($0) }
        let fitted = try XCTUnwrap(WebBrowser.evaluate(
            "(() => { const r = \(dialog).getBoundingClientRect(); return r.width + ',' + r.height; })()", on: 0))
            .split(separator: ",").compactMap { Double($0) }
        XCTAssertLessThan(fitted[0], min(560, window[0] - 32), "as wide as its page")
        XCTAssertLessThan(fitted[1], 300, "as tall as its page")
        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(\(dialog)).display", on: 0), "flex", "a column")

        let stacked = WebRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Root") } destination: { _ in Text("Next") }
            }
        }
        stacked.settle { (try? WebBrowser.number("\(dialog) ? 1 : 0", on: 0)) == 1 }
        let standard = try XCTUnwrap(WebBrowser.evaluate(
            "(() => { const r = \(dialog).getBoundingClientRect(); return r.width + ',' + r.height; })()", on: 0))
            .split(separator: ",").compactMap { Double($0) }
        XCTAssertEqual(standard, [min(560, window[0] - 32), min(640, window[1] - 64)], "the standard size")
    }

    /// A SHEET OVER A SHEET SHADES NOTHING MORE: the shade is the first sheet's alone; the newer stands a little lower,
    /// and the one under it draws back, its top showing above the newer's - as stacked sheets stand on a phone.
    func testASheetOverASheetStandsLowerAndShadesNothingMore() throws {
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                Text("First").sheet(isPresented: State(wrappedValue: true).projectedValue) { Text("Second") }
            }
        }
        defer { host.finish() }
        let sheets = "[...document.querySelectorAll('dialog.stateui-sheet[open]')]"
        host.settle { (try? WebBrowser.number("\(sheets).length", on: 0)) == 2 }
        try WebBrowser.run("document.getAnimations().forEach((a) => a.finish())")
        let read = try XCTUnwrap(WebBrowser.evaluate("""
            (() => {
              const [newer, older] = \(sheets);
              return [newer.textContent.trim(), getComputedStyle(newer, '::backdrop').backgroundColor,
                getComputedStyle(older, '::backdrop').backgroundColor, getComputedStyle(older).scale,
                newer.getBoundingClientRect().top - older.getBoundingClientRect().top].join('|');
            })()
            """, on: 0)).split(separator: "|").map(String.init)

        XCTAssertEqual(read[0], "Second", "the newer stands first in the page")
        XCTAssertEqual(read[1], "rgba(0, 0, 0, 0)", "the newer shades nothing more")
        XCTAssertNotEqual(read[2], "rgba(0, 0, 0, 0)", "the first sheet's shade stays")
        XCTAssertEqual(read[3], "0.94", "the one under it draws back")
        XCTAssertGreaterThan(Double(read[4]) ?? 0, 10, "the newer a little lower, the older's top showing above")
    }

    /// THE LOADING SCREEN STANDS ON THE PAGE'S OWN GROUND: it paints none of its own, so the page's color under the
    /// window - written as the program starts - is what Safari's bars wear; an opaque ground over the page's edges
    /// held them at its first color, the system's, on a first visit.
    func testTheLoadingScreenStandsOnThePagesOwnGround() throws {
        let host = WebRuntime.running { Text("Page") }
        defer { host.finish() }
        let ground = try WebBrowser.evaluate("""
            (() => { const l = document.createElement('div'); l.className = 'stateui-loading'; document.body.append(l);
              const ground = getComputedStyle(l).backgroundColor; l.remove(); return ground; })()
            """, on: 0)

        XCTAssertEqual(ground, "rgba(0, 0, 0, 0)", "no ground of its own")
    }

    /// A SHEET UNDER A CLOSING SHEET COMES FORWARD AT ONCE: as the newer moves out, the one under it returns to its
    /// size and place in the same moment, not once the newer is gone.
    func testASheetUnderAClosingSheetComesForwardAtOnce() throws {
        let second = State(wrappedValue: true)
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                Text("First").sheet(isPresented: second.projectedValue) { Text("Second") }
            }
        }
        defer { host.finish() }
        let sheets = "[...document.querySelectorAll('dialog.stateui-sheet[open]')]"
        host.settle { (try? WebBrowser.number("\(sheets).length", on: 0)) == 2 }
        try WebBrowser.run("document.getAnimations().forEach((a) => a.finish())")

        second.wrappedValue = false
        let closing = "document.querySelector('dialog.stateui-sheet[data-closing]')"
        host.settle { (try? WebBrowser.truth("!!\(closing)", on: 0)) == true }
        let read = try XCTUnwrap(WebBrowser.evaluate("""
            (() => {
              const older = \(sheets).find((d) => !d.hasAttribute('data-closing'));
              older.getAnimations().forEach((a) => a.finish());
              const style = getComputedStyle(older);
              return [!!\(closing), older.textContent.trim(), style.scale, style.translate].join('|');
            })()
            """, on: 0)).split(separator: "|").map(String.init)

        XCTAssertEqual(read[0], "true", "read while the newer still moves out")
        XCTAssertEqual(read[1], "First")
        XCTAssertEqual(read[2], "none", "its own size again")
        XCTAssertEqual(read[3], "none", "its own place again")
    }

    /// A SHEET FOCUSED AGAIN DRAWS NO RING ROUND ITSELF: closing the sheet over it gives it the focus back, and the
    /// browser's ring round a dialog outlined the whole sheet - a sheet is no control; what it holds keeps its own.
    func testASheetFocusedAgainDrawsNoRingRoundItself() throws {
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                Button("Inside")
            }
        }
        defer { host.finish() }
        let sheet = "document.querySelector('dialog.stateui-sheet[open]')"
        host.settle { (try? WebBrowser.truth("!!\(sheet)", on: 0)) == true }
        let ring = try WebBrowser.evaluate("""
            ((d) => { d.focus({ focusVisible: true }); const s = getComputedStyle(d);
              return [d.matches(':focus-visible'), s.outlineStyle].join(' '); })(\(sheet))
            """, on: 0)

        XCTAssertEqual(ring, "true none", "focused, and no ring round the sheet")
    }

    /// A phone's status bar and home indicator stand over the window: its bar reaches under the top, its words clear
    /// of it, and a page's content stands clear of the bottom, or under it where the content says so.
    func testAPageStandsClearOfWhatStandsOverTheWindow() throws {
        WebBrowser.ask([("safeTop", .number(47)), ("safeBottom", .number(34))])
        defer { WebBrowser.ask([("safeTop", .number(0)), ("safeBottom", .number(0))]) }
        let under = State(wrappedValue: false)
        let host = WebRuntime.running {
            ZStack {}.ignoresSafeArea(under.wrappedValue ? .all : []).id("content")
        }
        let content = { (host.runtime.tree.root?.first(id: .named("content"))?.native as? WebElement)?.view?.node }
        host.settle { content() != nil }
        let node = try XCTUnwrap(content())
        let bottom: () throws -> Double? = { try WebBrowser.number("e.getBoundingClientRect().bottom", on: node) }
        let window = try XCTUnwrap(WebBrowser.number("innerHeight", on: 0))
        let bar = try XCTUnwrap(WebBrowser.number(
            "parseFloat(getComputedStyle(document.querySelector('.stateui-window > .stateui-bar')).paddingTop)", on: 0))
        XCTAssertEqual(bar, 47, "the bar's words clear of the notch")
        XCTAssertEqual(try WebBrowser.number("e.getBoundingClientRect().top", on: node), 47, "only the notch above a bare page")
        XCTAssertEqual(try XCTUnwrap(bottom()), window - 34, accuracy: 0.5, "clear of the home indicator")

        under.wrappedValue = true
        host.settle { (try? bottom()) == window }
        XCTAssertEqual(try XCTUnwrap(bottom()), window, accuracy: 0.5, "under it")
    }

    func testAnEmptyWindowBarReservesNoSpaceAboveAScroller() throws {
        let title = State(wrappedValue: "")
        let save = State(wrappedValue: false)
        let host = WebRuntime.running {
            Grid { ScrollView { Text("Rows").height(2000) }.id("rows") }
                .pageTitle(title.projectedValue)
                .toolbar { if save.wrappedValue { Button("Save") {} } }
        }
        let rows = { (host.runtime.tree.root?.first(id: .named("rows"))?.native as? WebElement)?.view?.node }
        host.settle { rows() != nil }
        let node = try XCTUnwrap(rows())
        let bar = "document.querySelector('.stateui-window > .stateui-bar')"
        let top = { try WebBrowser.number("e.getBoundingClientRect().top", on: node) }
        let height = { try WebBrowser.number("\(bar).getBoundingClientRect().height", on: 0) }
        XCTAssertEqual(try height(), 0)
        XCTAssertEqual(try top(), 0)
        try WebBrowser.run("e.scrollTop = 90", on: node)
        title.wrappedValue = "Notes"
        host.settle { ((try? height()) ?? 0) > 0 }
        XCTAssertGreaterThan(try XCTUnwrap(height()), 0)
        XCTAssertEqual(try top(), try height())
        save.wrappedValue = true
        title.wrappedValue = ""
        let hasAction = { try WebBrowser.truth("!!\(bar).querySelector('.stateui-bar-group button')", on: 0) }
        host.settle { (try? hasAction()) == true }
        XCTAssertTrue(try hasAction())
        XCTAssertGreaterThan(try XCTUnwrap(height()), 0)
        save.wrappedValue = false
        host.settle { (try? height()) == 0 }
        XCTAssertEqual(try top(), 0)
        XCTAssertEqual(try WebBrowser.number("e.scrollTop", on: node), 90)
    }

    /// The window's bar is a material over the top of its room: a page's content stands below it, and a page's rows
    /// let under it scroll under it, the first clear of it.
    func testAPagesRowsScrollUnderTheWindowsBar() throws {
        let under = State(wrappedValue: false)
        let host = WebRuntime.running {
            Grid { ScrollView { Text("rows").height(2000) }.id("rows") }
                .pageTitle("Reading")
                .ignoresSafeArea(under.wrappedValue ? .all : [])
        }
        let rows = { (host.runtime.tree.root?.first(id: .named("rows"))?.native as? WebElement)?.view?.node }
        host.settle { rows() != nil }
        let node = try XCTUnwrap(rows())
        let bar = try XCTUnwrap(WebBrowser.number(
            "document.querySelector('.stateui-window > .stateui-bar').getBoundingClientRect().height", on: 0))
        let top: () throws -> Double? = { try WebBrowser.number("e.getBoundingClientRect().top", on: node) }
        XCTAssertEqual(try XCTUnwrap(top()), bar, accuracy: 0.5, "below the bar")
        let window = try XCTUnwrap(WebBrowser.number("innerWidth", on: 0))
        let barWidth = try XCTUnwrap(WebBrowser.number(
            "document.querySelector('.stateui-window > .stateui-bar').getBoundingClientRect().width", on: 0))
        let rowsWidth = try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().width", on: node))
        XCTAssertEqual(barWidth, window, accuracy: 0.5, "the bar across the window")
        XCTAssertEqual(rowsWidth, window, accuracy: 0.5, "the rows across it under the bar")

        under.wrappedValue = true
        host.settle { (try? top()) == 0 }
        XCTAssertEqual(try XCTUnwrap(top()), 0, accuracy: 0.5, "under it")
        let clear = try XCTUnwrap(WebBrowser.clear(.top, of: node))
        XCTAssertEqual(clear, bar, accuracy: 0.5, "its first row clear of it")
    }

    /// A page's rows let under its bar keep their author's padding beside the bar's depth and the home indicator's:
    /// the first row stands that far below the bar, the last that far above the indicator, the sides the padding alone.
    func testAPagesRowsLetUnderTheBarKeepTheirAuthorsPadding() throws {
        WebBrowser.ask([("safeTop", .number(0)), ("safeBottom", .number(34))])
        defer { WebBrowser.ask([("safeTop", .number(0)), ("safeBottom", .number(0))]) }
        let host = WebRuntime.running {
            Grid { ScrollView { Text("rows").height(2000) }.padding(20).id("rows") }
                .pageTitle("Reading").ignoresSafeArea(.all)
        }
        let rows = { (host.runtime.tree.root?.first(id: .named("rows"))?.native as? WebElement)?.view?.node }
        host.settle { rows() != nil }
        let node = try XCTUnwrap(rows())
        let bar = try XCTUnwrap(WebBrowser.number(
            "document.querySelector('.stateui-window > .stateui-bar').getBoundingClientRect().height", on: 0))
        let clear = { (edge: SafeAreaEdge) in try WebBrowser.clear(edge, of: node) }
        host.settle { (try? clear(.top)) == bar + 20 }
        XCTAssertEqual(try XCTUnwrap(clear(.top)), bar + 20, accuracy: 0.5, "the bar's depth and the author's padding")
        XCTAssertEqual(try XCTUnwrap(clear(.bottom)), 54, accuracy: 0.5, "the indicator's depth and the padding")
        for side in [SafeAreaEdge.start, .end] {
            XCTAssertEqual(try XCTUnwrap(clear(side)), 20, accuracy: 0.5, "the author's padding \(side)")
        }
    }

    /// A view given no height stands its padding and border tall, as CSS keeps every box - a padded text as a field
    /// its style pads - says the height it stands, and its layout places what follows below it.
    func testAViewGivenNoHeightStandsItsPaddingTallAndSaysSo() throws {
        let words = State(wrappedValue: "Words")
        let host = WebRuntime.running {
            VStack {
                TextField(words.projectedValue).height(0).id("field")
                Text("x").padding(8).height(0).id("padded")
                Text("After").id("after")
            }
        }
        let element = { (id: String) in host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement }
        host.settle { element("after")?.frameNumbers().map { $0[1] > 0 } == true }
        var top = 0.0
        for id in ["field", "padded"] {
            let node = try XCTUnwrap(element(id)?.view?.node)
            let stands = try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().height", on: node))
            XCTAssertGreaterThan(stands, 0, "\(id): its padding and border")
            let frame = try XCTUnwrap(element(id)?.frameNumbers())
            XCTAssertEqual(frame[1], top, accuracy: 0.5, "\(id): below what stands before it")
            XCTAssertEqual(frame[3], stands, accuracy: 0.5, "\(id): the height it says")
            top += stands
        }
        XCTAssertEqual(try XCTUnwrap(element("padded")?.frameNumbers())[3], 16, accuracy: 0.5, "a padded text")
        XCTAssertEqual(try XCTUnwrap(element("after")?.frameNumbers())[1], top, accuracy: 0.5, "what follows below them")
    }

    /// On a window too narrow for a sidebar beside its page the open sidebar is a drawer over the page with a top of
    /// its own: the bar's part over it stands as wide as the drawer, its name shown and its toggle over the drawer,
    /// as beside a page, on the drawer's own ground.
    func testAnOpenDrawerShowsItsNameAndItsToggleOverIt() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(600))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let host = WebRuntime.running {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                Text("Words of the page")
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
            .sidebarOverlayBackground(State(wrappedValue: Color(hex: 0x224466)).projectedValue)
        }
        let bar = "document.querySelector('.stateui-window > .stateui-bar')"
        host.settle { (try? WebBrowser.evaluate("\(bar)?.dataset.sidebar", on: 0)) == "shown" }
        let brand = try XCTUnwrap(WebBrowser.evaluate("""
            (() => { const b = \(bar).querySelector('.stateui-bar-brand'), s = getComputedStyle(b);
              const r = b.getBoundingClientRect(), d = document.querySelector('.stateui-sidebar').getBoundingClientRect();
              return s.opacity + ' ' + s.visibility + ' ' + (r.right <= d.right + 0.5 ? 'within' : 'past') + ' the drawer'; })()
            """, on: 0))
        let toggle = try WebBrowser.evaluate("""
            (() => { const t = \(bar).querySelector('[aria-label=Sidebar]'), r = t.getBoundingClientRect();
              const hit = document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2);
              return t.contains(hit) ? 'the toggle' : (hit?.className || hit?.tagName); })()
            """, on: 0)

        let grounds = try WebBrowser.evaluate("""
            (() => { const g = (e) => { const s = getComputedStyle(e); return s.backgroundColor + ' ' + s.backgroundImage; };
              const side = g(\(bar).querySelector('.stateui-bar-side')), drawer = g(document.querySelector('.stateui-sidebar'));
              return side === drawer ? 'the same' : side + ' over ' + drawer; })()
            """, on: 0)

        XCTAssertEqual(brand, "1 visible within the drawer", "the drawer's name over it")
        XCTAssertEqual(grounds, "the same", "the part over the drawer on the drawer's ground")
        XCTAssertEqual(toggle, "the toggle", "its toggle over the drawer")
    }

    /// A title the page stands at the bar's start stands right after the way back over a sidebar view's detail,
    /// the sidebar shown beside it or hidden - its words at the start of the room the actions leave, never in the
    /// middle of the detail.
    func testATitleAtTheStartStandsAfterTheWayBackBesideASidebar() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(1280))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let shows = State(wrappedValue: true)
        let host = WebRuntime.running {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                NavigationStack(State(wrappedValue: [1]).projectedValue) {
                    Text("Root").pageTitle("Root")
                } destination: { _ in
                    Text("Words of the page").pageTitle("Notes").pageTitlePosition(.start)
                        .toolbar { Button("Share") {} }
                }
            }
            .showsSidebar(shows.projectedValue)
        }
        let bar = "document.querySelector('.stateui-window > .stateui-bar')"
        // How far the title's words stand past the way back: a few points at the start, the detail's half in its middle.
        let gap = { try WebBrowser.number("""
            (() => { const b = \(bar), title = b.querySelector('.stateui-bar-title');
              const walk = document.createTreeWalker(title, NodeFilter.SHOW_TEXT); let words = null;
              while (!words && walk.nextNode()) if (walk.currentNode.textContent.trim()) words = walk.currentNode;
              const range = document.createRange(); range.selectNodeContents(words);
              return range.getBoundingClientRect().left - b.querySelector('button:has(> [data-glyph=back])').getBoundingClientRect().right; })()
            """, on: 0) }
        host.settle { (try? WebBrowser.evaluate("\(bar)?.dataset.sidebar", on: 0)) == "shown" && (try? gap()) != nil }
        let beside = try XCTUnwrap(gap())

        shows.wrappedValue = false
        host.settle { (try? WebBrowser.evaluate("\(bar)?.dataset.sidebar", on: 0)) == "hidden" }
        for _ in 0..<60 { host.step() }
        let alone = try XCTUnwrap(gap())

        XCTAssertLessThan(beside, 30, "right after the way back, the sidebar beside it")
        XCTAssertLessThan(alone, 30, "right after the way back, the sidebar hidden")
    }

    /// ON A PHONE A STACK SLIDES AND A SHEET COMES UP FROM BELOW: a page pushed comes in from the trailing edge, the
    /// page a pop goes back to from a little before the leading one, and a sheet rises from below the screen - as a
    /// phone's own navigation moves.
    func testOnAPhoneAStackSlidesAndASheetRisesFromBelow() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let path = State(wrappedValue: [Int]())
        let shown = State(wrappedValue: false)
        let host = WebRuntime.running {
            NavigationStack(path.projectedValue) {
                Text("Root").pageTitle("Root").sheet(isPresented: shown.projectedValue) { Text("Sheet") }
            } destination: { _ in
                Text("Next").pageTitle("Next")
            }
        }
        defer { host.finish() }
        let moving = { (selector: String) -> String? in
            try? WebBrowser.evaluate(
                "((n) => n ? getComputedStyle(n).animationName : 'none')(document.querySelector('\(selector)'))", on: 0)
        }

        path.wrappedValue = [1]
        host.settle { moving(".stateui-stack > [data-arriving]") != "none" }
        XCTAssertEqual(moving(".stateui-stack > [data-arriving]"), "stateui-slide-in", "pushed: in from the trailing edge")

        path.wrappedValue = []
        host.settle { moving(".stateui-stack > [data-returning]") != "none" }
        XCTAssertEqual(moving(".stateui-stack > [data-returning]"), "stateui-slide-back", "popped back to: from before")

        shown.wrappedValue = true
        host.settle { moving("dialog.stateui-sheet[open]") != "none" }
        XCTAssertEqual(moving("dialog.stateui-sheet[open]"), "stateui-rise-whole", "a sheet up from below the screen")
    }

    /// ON A PHONE A PAGE POPPED SLIDES OUT AT THE TRAILING EDGE over the page it goes back to, and leaves the page
    /// once it is out - kept as it leaves, the application's no more, by the move its stack gives it.
    func testOnAPhoneAPagePoppedSlidesOutAtTheTrailingEdge() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let path = State(wrappedValue: [1])
        let host = WebRuntime.running {
            NavigationStack(path.projectedValue) {
                Text("Root").pageTitle("Root")
            } destination: { _ in
                Text("Next").pageTitle("Next").accessibilityIdentifier("next")
            }
        }
        defer { host.finish() }
        let next = "document.querySelector('[data-identifier=next]')"
        let left = { (try? WebBrowser.number("((n) => n ? n.getBoundingClientRect().left : -1)(\(next))", on: 0)) ?? -1 }
        host.settle { left() >= 0 }
        let stood = left()

        path.wrappedValue = []
        host.settle { left() > stood + 60 }
        XCTAssertGreaterThan(left(), stood + 60, "on its way out at the trailing edge")
        host.settle { left() < 0 }
        XCTAssertLessThan(left(), 0, "gone from the page once out")
    }

    /// ON A PHONE A PAGE POPPED FROM A STACK DECLARING AN ACTION AROUND ITS PAGES SLIDES OUT ALL THE SAME: the
    /// stack's path is its pages, and the action held after them stays as they change.
    func testOnAPhoneAPagePoppedUnderAStacksOwnActionSlidesOut() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let path = State(wrappedValue: [1])
        let host = WebRuntime.running {
            NavigationStack(path.projectedValue) {
                Text("Root").pageTitle("Root")
            } destination: { _ in
                Text("Next").pageTitle("Next").accessibilityIdentifier("next")
            }
            .toolbar { Button("Add") {} }
        }
        defer { host.finish() }
        let next = "document.querySelector('[data-identifier=next]')"
        let left = { (try? WebBrowser.number("((n) => n ? n.getBoundingClientRect().left : -1)(\(next))", on: 0)) ?? -1 }
        host.settle { left() >= 0 }
        let stood = left()

        path.wrappedValue = []
        host.settle { left() > stood + 60 || left() < 0 }
        XCTAssertGreaterThan(left(), stood + 60, "on its way out at the trailing edge")
        host.settle { left() < 0 }
        XCTAssertLessThan(left(), 0, "gone from the page once out")
    }

    /// A SHEET CLOSING MOVES OUT BEFORE IT GOES: on a phone its dialog stands on, closing and deaf, falling below the
    /// screen with its page in it - the tree keeps the page - and is gone once it is out.
    func testASheetClosingMovesOutBeforeItGoes() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: shown.projectedValue) {
                Text("Sheet").accessibilityIdentifier("inside")
            }
        }
        defer { host.finish() }
        let sheet = "document.querySelector('dialog.stateui-sheet[open]')"
        let seen = {
            (try? WebBrowser.evaluate("""
                ((d) => d ? [d.hasAttribute('data-closing'), getComputedStyle(d).animationName,
                  !!d.querySelector('[data-identifier=inside]')].join(' ') : 'gone')(\(sheet))
                """, on: 0)) ?? "-"
        }
        host.settle { seen() != "gone" }

        shown.wrappedValue = false
        host.settle { seen().hasPrefix("true") || seen() == "gone" }
        XCTAssertEqual(seen(), "true stateui-fall true", "falling below the screen, its page in it")
        host.settle { seen() == "gone" }
        XCTAssertEqual(seen(), "gone", "gone once out")
    }

    /// A PHONE'S SHEET PULLED DOWN BY A FINGER CLOSES, and one let go short comes back: the sheet stands under the
    /// finger, pulled far enough it closes as the user's dismissal - its state written false - and falls on from where
    /// the finger left it.
    func testAPhonesSheetPulledDownCloses() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: shown.projectedValue) { Text("Sheet") }
        }
        defer { host.finish() }
        let sheet = "document.querySelector('dialog.stateui-sheet[open]')"
        host.settle { (try? WebBrowser.truth("!!\(sheet)", on: 0)) == true }
        try WebBrowser.run("\(sheet).getAnimations().forEach((a) => a.finish())")
        let middle = try XCTUnwrap(WebBrowser.evaluate(
            "((r) => [r.left + r.width / 2, r.top + 120].join(' '))(\(sheet).getBoundingClientRect())", on: 0))
            .split(separator: " ").compactMap { Double($0) }
        let standing = { (try? WebBrowser.evaluate("((d) => d ? d.style.translate || 'none' : 'gone')(\(sheet))", on: 0)) ?? "-" }
        func pull(_ moves: [Double], lifts: Bool) {
            WebBrowser.ask([("touch", .words("touchStart")), ("points", .points([Point(x: middle[0], y: middle[1])]))])
            for down in moves {
                WebBrowser.ask([("touch", .words("touchMove")), ("points", .points([Point(x: middle[0], y: middle[1] + down)]))])
                host.step()
            }
            if lifts { WebBrowser.ask([("touch", .words("touchEnd")), ("points", .points([]))]) }
            for _ in 0..<3 { host.step() }
        }

        pull([6, 14, 30, 50], lifts: false)
        XCTAssertEqual(standing(), "0px 40px", "under the finger, past the press's ten pixels")
        WebBrowser.ask([("touch", .words("touchEnd")), ("points", .points([]))])
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(standing(), "none", "let go short: back")
        XCTAssertTrue(shown.wrappedValue)

        pull([10, 60, 160, 260, 360], lifts: true)
        host.settle { !shown.wrappedValue }
        XCTAssertFalse(shown.wrappedValue, "pulled far enough: closed by the user")
        host.settle { standing() == "gone" }
        XCTAssertEqual(standing(), "gone")
    }

    /// A PHONE'S SHEET KEEPS ITS SCROLLER'S PAN: a finger on rows that scroll moves them, never the sheet - the
    /// sheet takes the page's pan alone.
    func testAPhonesSheetKeepsItsScrollersPan() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                ScrollView { VStack { ForEach(0..<60) { Text("Row \($0)").padding(10) } } }
                    .accessibilityIdentifier("rows")
            }
        }
        defer { host.finish() }
        let sheet = "document.querySelector('dialog.stateui-sheet[open]')"
        let rows = "document.querySelector('[data-identifier=rows]')"
        host.settle { (try? WebBrowser.truth("!!\(sheet) && !!\(rows)", on: 0)) == true }
        try WebBrowser.run("\(sheet).getAnimations().forEach((a) => a.finish())")
        let middle = try XCTUnwrap(WebBrowser.evaluate(
            "((r) => [r.left + r.width / 2, r.top + r.height / 2].join(' '))(\(rows).getBoundingClientRect())", on: 0))
            .split(separator: " ").compactMap { Double($0) }
        WebBrowser.ask([("touch", .words("touchStart")), ("points", .points([Point(x: middle[0], y: middle[1])]))])
        for up in [10.0, 40, 90, 150, 220] {
            WebBrowser.ask([("touch", .words("touchMove")), ("points", .points([Point(x: middle[0], y: middle[1] - up)]))])
            host.step()
        }
        WebBrowser.ask([("touch", .words("touchEnd")), ("points", .points([]))])
        for _ in 0..<3 { host.step() }

        let scrolled = try XCTUnwrap(WebBrowser.evaluate("""
            (() => { const all = [\(rows), ...\(rows).querySelectorAll('*')];
              return Math.max(...all.map((n) => n.scrollTop)) + ' ' + (\(sheet).style.translate || 'none'); })()
            """, on: 0))
        let parts = scrolled.split(separator: " ")
        XCTAssertGreaterThan(Double(parts[0]) ?? 0, 50, "the rows scrolled")
        XCTAssertEqual(parts.dropFirst().joined(separator: " "), "none", "the sheet stood")
    }

    /// THE WAY BACK STANDS WHERE NO TOGGLE STANDS: a sidebar view whose toggle is hidden, its sidebar hidden, keeps
    /// no empty place for it - the way back stands at the bar's start, as it stands after the toggle shown.
    func testTheWayBackStandsWhereNoToggleStands() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let toggle = State(wrappedValue: true)
        let host = WebRuntime.running {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                NavigationStack(State(wrappedValue: [1]).projectedValue) {
                    Text("Root").pageTitle("Root")
                } destination: { _ in
                    Text("Words of the page").pageTitle("Notes")
                }
            }
            .showsSidebar(State(wrappedValue: false).projectedValue)
            .showsSidebarToggle(toggle.projectedValue)
        }
        let bar = "document.querySelector('.stateui-window > .stateui-bar')"
        let back = { try WebBrowser.number(
            "\(bar).querySelector('button:has(> [data-glyph=back])').getBoundingClientRect().left", on: 0) }
        host.settle { (try? back()) != nil }
        for _ in 0..<30 { host.step() }
        let afterToggle = try XCTUnwrap(back())

        toggle.wrappedValue = false
        for _ in 0..<30 { host.step() }
        let alone = try XCTUnwrap(back())

        XCTAssertGreaterThan(afterToggle, 40, "after the toggle")
        XCTAssertLessThan(alone, 16, "at the bar's start, where the toggle stood")
    }

    // Chromium parses the rule. Safari draws the contact button when the user focuses a name field.
    func testTheContactAutoFillButtonUsesTheFieldsTextColor() throws {
        let host = WebRuntime.running { TextField(State(wrappedValue: "").projectedValue).placeholder("Name") }
        let field = try XCTUnwrap(host.views(WebTextInputView.self).first)
        let ink = try WebBrowser.evaluate("""
            [...document.styleSheets].flatMap(s => { try { return [...s.cssRules]; } catch { return []; } })
              .find(r => {
                const [target, button] = r.selectorText?.split("::-webkit-contacts-auto-fill-button") ?? [];
                return button !== undefined && e.matches(target);
              })?.style.backgroundColor
            """, on: field.node)
        XCTAssertEqual(ink, "currentcolor", "the contact icon follows the field in light and dark appearances")
    }

    /// A SEARCH FIELD SAID TO SHOW NO CLEAR BUTTON SHOWS NONE OF THE BROWSER'S: holding words and the keyboard, the
    /// browser draws its own button at the field's end - and draws nothing there once the tree takes it away.
    func testASearchFieldShowsTheClearButtonItIsSaidTo() throws {
        let shows = State(wrappedValue: true)
        let host = WebRuntime.running {
            SearchField(State(wrappedValue: "tea").projectedValue).showsClearButton(shows.projectedValue).width(240)
                .alignment(horizontal: .start, vertical: .top)
        }
        let field = "document.querySelector('input[type=search]')"
        host.settle { (try? WebBrowser.truth("!!\(field)", on: 0)) == true }
        try WebBrowser.run("\(field).focus()")
        // The colors along the field's end, where the browser stands its button: one color where it draws none.
        let end = { () throws -> Int in
            let box = try XCTUnwrap(WebBrowser.evaluate(
                "((r) => [r.right, r.top + r.height / 2].join(' '))(\(field).getBoundingClientRect())", on: 0)
            ).split(separator: " ").compactMap { Double($0) }
            let points = (8...30).map { Point(x: box[0] - Double($0), y: box[1]) }
            let colors = (WebBrowser.ask([("pixel", .points(points))]) ?? "").split(separator: ",").compactMap { Int($0) }
            return Set(stride(from: 0, to: colors.count - 3, by: 4).map { colors[$0..<$0 + 4].map(String.init).joined(separator: ",") }).count
        }
        for _ in 0..<5 { host.step() }
        XCTAssertGreaterThan(try end(), 2, "the browser's button, drawn at the end")

        shows.wrappedValue = false
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try end(), 1, "nothing drawn there")
    }

    /// On a window as narrow as a phone the bar's parts overlap nothing and stand within it: the first actions in
    /// reading order stay on the bar, and those that do not fit stand behind More.
    func testABarOnANarrowWindowOverlapsNothing() throws {
        WebBrowser.ask([("density", .number(3)), ("width", .number(430))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Toolbar and menus").toolbar {
                    ToolbarGroup {
                        Button("Save")
                        Button("Add")
                    }
                    Button("Sort")
                    Button("Favorite")
                    ToolbarGroup {
                        Button("Inspector")
                        Button("Home")
                    }
                    Button("Share")
                    Button("Duplicate")
                }
            } destination: { _ in Text("Pushed") }
        }
        // The bar's buttons and title as they stand, a crossing counted for each part beyond the bar's edges or
        // over the part before it.
        let crossings = """
            (() => {
              const bar = document.querySelector('.stateui-window > .stateui-bar');
              const seen = (e) => { const r = e.getBoundingClientRect(); return r.width > 0 && !e.closest('[hidden]')
                && getComputedStyle(e).visibility !== 'hidden'; };
              const parts = [...bar.querySelectorAll('button, .stateui-bar-title')]
                .filter((e) => seen(e) && !e.parentElement.closest('button')).map((e) => e.getBoundingClientRect())
                .sort((a, b) => a.left - b.left);
              const box = bar.getBoundingClientRect();
              return parts.filter((r, i) => r.left < box.left - 0.5 || r.right > box.right + 0.5
                || (i > 0 && r.left < parts[i - 1].right - 0.5)).length;
            })()
            """
        let words = "document.querySelector('.stateui-window > .stateui-bar').innerText"
        host.settle { (try? WebBrowser.evaluate(words, on: 0))?.contains("Save") == true }
        host.settle { (try? WebBrowser.number(crossings, on: 0)) == 0 }

        XCTAssertEqual(try WebBrowser.number(crossings, on: 0), 0, "nothing overlaps or leaves the bar")
        let shown = """
            [...document.querySelectorAll('.stateui-window > .stateui-bar .stateui-bar-group button')]
              .filter((b) => !b.closest('[hidden]')).map((b) => b.innerText.trim()).join(',')
            """
        let standing = try XCTUnwrap(WebBrowser.evaluate(shown, on: 0)).split(separator: ",").map(String.init)
        XCTAssertEqual(standing.first, "Save", "the first action stays on the bar")
        let left = ["Save", "Add", "Sort", "Favorite", "Inspector", "Home", "Share", "Duplicate"]
            .filter { !standing.contains($0) }
        XCTAssertEqual(left.last, "Duplicate", "a phone's bar has no room for all eight: the last leaves first")
        try WebBrowser.run("document.querySelector('.stateui-window > .stateui-bar > .stateui-bar-actions > button[aria-label=More]').click()")
        let behind = try XCTUnwrap(WebBrowser.evaluate(
            "[...document.querySelectorAll('.stateui-menu')].filter((m) => m.matches(':popover-open'))"
                + ".map((m) => m.innerText).join('\\n')", on: 0))
        for action in left { XCTAssertTrue(behind.contains(action), "\(action) behind More: \(behind)") }
    }

    /// A bar holds still once it stands: on a phone beside a hidden sidebar, its actions crowding its title, it
    /// stands one way frame after frame - what it tries in deciding moves nothing it measures next.
    func testACrowdedBarHoldsStill() throws {
        WebBrowser.ask([("density", .number(3)), ("width", .number(430))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let host = WebRuntime.running {
            SidebarView {
                Text("Samples").pageTitle("Gallery")
            } detail: {
                Text("Shortcut").pageTitle("Keyboard shortcut").toolbar {
                    ToolbarGroup {
                        Button("Mark")
                        Button("Code")
                    }
                    Button("Share")
                }
            }
            .showsSidebar(State(wrappedValue: false).projectedValue)
        }
        let standing = """
            (() => {
              const bar = document.querySelector('.stateui-window > .stateui-bar');
              const shown = [...bar.querySelectorAll('.stateui-bar-group')].filter((g) => !g.closest('[hidden]'));
              return (bar.hasAttribute('data-crowded') ? 'crowded, ' : 'centered, ') + shown.length + ' groups';
            })()
            """
        host.settle { (try? WebBrowser.evaluate(standing, on: 0)) != nil }
        var seen: [String] = []
        for _ in 0..<40 {
            WebBrowser.pause()
            if let now = try WebBrowser.evaluate(standing, on: 0), now != seen.last { seen.append(now) }
        }

        XCTAssertEqual(seen.count, 1, "one standing, frame after frame: \(seen)")
    }

    /// An editor's size is its layout's alone, as on every host: no handle of the browser's resizes it to a size the
    /// tree does not know, which the next placing - the editor moved to another panel - would take away.
    func testAnEditorsSizeIsItsLayoutsAlone() throws {
        let draft = State(wrappedValue: "Words")
        let host = WebRuntime.running { VStack { TextEditor(draft.projectedValue) } }
        host.settle { (try? WebBrowser.evaluate("document.querySelector('textarea') ? 'here' : ''", on: 0)) == "here" }

        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(document.querySelector('textarea')).resize", on: 0), "none")
    }

    /// A search field and the buttons beside it use the same height and shape.
    func testABarsSearchFieldStandsAsItsButtons() throws {
        let query = State(wrappedValue: "")

        let look = """
            (() => {
              const bar = document.querySelector('.stateui-window > .stateui-bar');
              const field = bar.querySelector('input[type="search"]'), button = [...bar.querySelectorAll('button')]
                .find((b) => b.innerText.trim() === 'Add');
              if (!field || !button) return 'none';
              const glass = button.closest('.stateui-bar-group') ?? button;
              const f = getComputedStyle(field), b = getComputedStyle(glass);
              const ground = f.backgroundColor !== 'rgba(0, 0, 0, 0)' && f.backgroundColor !== 'transparent';
              return [f.borderTopLeftRadius === b.borderTopLeftRadius ? 'shaped as they are'
                  : f.borderTopLeftRadius + ' beside ' + b.borderTopLeftRadius,
                ground ? 'on a ground' : 'on nothing',
                Math.abs(field.getBoundingClientRect().height - glass.getBoundingClientRect().height) < 1
                  ? 'as tall' : field.getBoundingClientRect().height + ' beside ' + glass.getBoundingClientRect().height,
                f.backgroundImage.includes('svg') ? 'its magnifier' : 'no magnifier'].join(', ');
            })()
            """
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Notes").pageTitle("Notes").toolbar {
                    Button("Add") {}
                    SearchField(query.projectedValue).placeholder("Search notes")
                }
            } destination: { _ in Text("Pushed") }
        }
        host.settle { (try? WebBrowser.evaluate(look, on: 0)).map { $0 != "none" } == true }
        XCTAssertEqual(try WebBrowser.evaluate(look, on: 0), "shaped as they are, on a ground, as tall, its magnifier")
    }

    /// A search opened from its magnifier stands across the bar's end beside the way back, a bar's spacing apart from
    /// it, and nothing of the bar - the way back, the sidebar's toggle, the title, an action - stands under it, over it
    /// or against it: on a stack's bar and over a sidebar view's detail alike.
    func testAnOpenedSearchCoversNothingOfItsBar() throws {
        WebBrowser.ask([("density", .number(3)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let query = State(wrappedValue: "")
        let stack = {
            NavigationStack(State(wrappedValue: [1]).projectedValue) {
                Text("Root").pageTitle("Root")
            } destination: { _ in
                Text("Rows \(query.wrappedValue)").pageTitle("Search on the bar").pageTitlePosition(.start).toolbar {
                    Button("About") {}
                    Button("Home") {}
                    SearchField(query.projectedValue).placeholder("Search the list")
                }
            }
        }
        let covered = """
            (() => {
              const bar = document.querySelector('.stateui-window > .stateui-bar');
              if (bar?.getAttribute('data-search') !== 'opened') return 'not opened';
              const search = bar.querySelector('.stateui-bar-search'), slot = search.getBoundingClientRect();
              const shown = (e) => { const r = e.getBoundingClientRect(), s = getComputedStyle(e);
                return r.width > 0 && r.height > 0 && s.visibility === 'visible' && !e.closest('[hidden]'); };
              // Closer than a bar's spacing beside the field is against it.
              const meets = (r) => r.left < slot.right + 7.5 && slot.left - 7.5 < r.right
                && r.top < slot.bottom - 0.5 && slot.top < r.bottom - 0.5;
              const under = [...bar.querySelectorAll('button, .stateui-bar-words, .stateui-bar-group')]
                .filter((e) => !e.closest('.stateui-bar-search') && !e.contains(search) && shown(e)
                  && meets(e.getBoundingClientRect()))
                .map((e) => e.getAttribute('aria-label') || e.innerText.trim() || e.className);
              return under.length ? under.join(', ') : 'nothing';
            })()
            """
        let open = "document.querySelector('.stateui-window > .stateui-bar button[aria-label=Search]')?.click()"
        for (name, sidebar) in [("a stack's bar", false), ("a sidebar view's bar", true)] {
            let host = WebRuntime.running {
                if sidebar {
                    SidebarView { Text("Samples").pageTitle("Gallery") } detail: { stack() }
                        .showsSidebar(State(wrappedValue: false).projectedValue)
                } else {
                    stack()
                }
            }
            host.settle { (try? WebBrowser.evaluate("\(open) ? 'pressed' : 'none'", on: 0)) == "pressed" }
            host.settle { (try? WebBrowser.evaluate(covered, on: 0)) != "not opened" }
            XCTAssertEqual(try WebBrowser.evaluate(covered, on: 0), "nothing", "the opened search over \(name)")
            host.finish()
        }
    }

    /// THE BAR'S SEARCH FOLDS BEFORE ANY ACTION LEAVES: on a wide bar the field stands at its end; on a phone's bar it
    /// is the magnifier, the actions all standing; pressed, the field opens across the bar holding the keyboard, and
    /// let go empty it folds again.
    func testTheBarsSearchFoldsBeforeAnyActionLeaves() throws {
        let query = State(wrappedValue: "")
        let page = {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Notes \(query.wrappedValue)").pageTitle("Notes").toolbar {
                    Button("Add") {}
                    Button("Share") {}
                    SearchField(query.projectedValue).placeholder("Search notes")
                }
            } destination: { _ in Text("Pushed") }
        }
        let standing = """
            (() => {
              const bar = document.querySelector('.stateui-window > .stateui-bar');
              const field = bar.querySelector('.stateui-bar-search');
              const button = bar.querySelector('button[aria-label=Search]');
              const actions = [...bar.querySelectorAll('.stateui-bar-group')].filter((g) => !g.closest('[hidden]'));
              return (field && !field.hidden ? 'field' : button && !button.hidden ? 'folded' : 'none')
                + (bar.getAttribute('data-search') === 'opened' ? ' opened' : '') + ', ' + actions.length + ' groups';
            })()
            """
        do {
            let wide = WebRuntime.running { page() }
            wide.settle { (try? WebBrowser.evaluate(standing, on: 0)) == "field, 2 groups" }
            XCTAssertEqual(try WebBrowser.evaluate(standing, on: 0), "field, 2 groups", "a field where it fits")
            wide.finish()
        }

        WebBrowser.ask([("density", .number(3)), ("width", .number(300))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let narrow = WebRuntime.running { page() }
        narrow.settle { (try? WebBrowser.evaluate(standing, on: 0))?.hasPrefix("folded") == true }
        XCTAssertEqual(try WebBrowser.evaluate(standing, on: 0), "folded, 2 groups", "folded, the actions all standing")

        try WebBrowser.run("document.querySelector('.stateui-window > .stateui-bar button[aria-label=Search]').click()")
        narrow.settle { (try? WebBrowser.evaluate(standing, on: 0))?.contains("opened") == true }
        XCTAssertEqual(try WebBrowser.evaluate(standing, on: 0), "field opened, 2 groups")
        let holds = "document.activeElement?.closest('.stateui-bar-search') ? 'held' : 'not'"
        XCTAssertEqual(try WebBrowser.evaluate(holds, on: 0), "held", "the field holds the keyboard")

        // Typing into it on a page that reads the query describes the page again at every key.
        for typed in ["a", "al"] {
            try WebBrowser.run("""
                (() => { const field = document.activeElement; field.value = '\(typed)';
                  field.dispatchEvent(new Event('input', { bubbles: true })); })()
                """)
            narrow.settle { query.wrappedValue == typed }
        }
        XCTAssertEqual(query.wrappedValue, "al", "typed")
        XCTAssertEqual(try WebBrowser.evaluate(standing, on: 0), "field opened, 2 groups", "still open as the page reads it")
        XCTAssertEqual(try WebBrowser.evaluate(holds, on: 0), "held", "still holding the keyboard")
        try WebBrowser.run("""
            (() => { const field = document.activeElement; field.value = '';
              field.dispatchEvent(new Event('input', { bubbles: true })); })()
            """)
        narrow.settle { query.wrappedValue.isEmpty }

        try WebBrowser.run("document.activeElement.blur()")
        narrow.settle { (try? WebBrowser.evaluate(standing, on: 0))?.hasPrefix("folded") == true }
        XCTAssertEqual(try WebBrowser.evaluate(standing, on: 0), "folded, 2 groups", "let go empty, it folds again")
    }

    /// THE ROOM BETWEEN A BAR'S GROUPS AND THE ROOM IN ONE ARE TWO: the page's room moves a group from the item
    /// beside it and leaves the group's children as they stand; the group's own moves its children and leaves the
    /// room beside it - on the window's bar and on the bar at the page's foot alike.
    func testTheRoomBetweenGroupsIsNotTheRoomInOne() throws {
        for (edge, bar) in [(ToolbarEdge.top, ".stateui-window > .stateui-bar"), (.bottom, ".stateui-bottom-toolbar")] {
            try assertTwoRooms(on: edge, standing: bar)
        }
    }

    private func assertTwoRooms(on edge: ToolbarEdge, standing selector: String) throws {
        let measured = """
            (() => {
              const bar = document.querySelector('\(selector)');
              if (!bar) return 'unready';
              const button = (words) => [...bar.querySelectorAll('button')]
                .find((b) => b.textContent.trim() === words || b.getAttribute('aria-label') === words);
              const [save, add, share] = ['Save', 'Add', 'Share'].map(button);
              if (!save || !add || !share) return 'unready';
              const group = save.closest('.stateui-bar-group'), beside = share.closest('.stateui-bar-group') ?? share;
              const r = (e) => e.getBoundingClientRect();
              const apart = Math.max(r(beside).left - r(group).right, r(group).left - r(beside).right);
              return Math.round(r(add).left - r(save).right) + ' ' + Math.round(apart);
            })()
            """
        func rooms(bar: Double?, group: Double?) throws -> (inGroup: Int, between: Int) {
            let host = WebRuntime.running {
                let page = NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Root").pageTitle("Root").toolbar(edge) {
                        if let group {
                            ToolbarGroup { Button("Save") {}; Button("Add") {} }.spacing(group)
                        } else {
                            ToolbarGroup { Button("Save") {}; Button("Add") {} }
                        }
                        Button("Share") {}
                    }
                } destination: { _ in Text("Pushed") }
                if let bar { page.barGroupSpacing(bar) } else { page }
            }
            defer { host.finish() }
            host.settle { ((try? WebBrowser.evaluate(measured, on: 0)) ?? "unready") != "unready" }
            let said = try XCTUnwrap(WebBrowser.evaluate(measured, on: 0)).split(separator: " ").compactMap { Int($0) }
            return (said[0], said[1])
        }

        let plain = try rooms(bar: nil, group: nil)
        let barRoom = try rooms(bar: 30, group: nil)
        let groupRoom = try rooms(bar: nil, group: 20)
        let both = try rooms(bar: 30, group: 20)

        XCTAssertEqual(barRoom.between, 30, "\(edge): the page's room between the group and the item beside it")
        XCTAssertEqual(barRoom.inGroup, plain.inGroup, "\(edge): and none in the group")
        XCTAssertEqual(groupRoom.inGroup, 20, "\(edge): the group's room between its children")
        XCTAssertEqual(groupRoom.between, plain.between, "\(edge): and none beside it")
        XCTAssertEqual([both.inGroup, both.between], [20, 30], "\(edge): each its own")

        // From a state, `$x`: a write reaches the bar as it stands.
        let room = State(wrappedValue: 30.0)
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Root").toolbar(edge) {
                    ToolbarGroup { Button("Save") {}; Button("Add") {} }
                    Button("Share") {}
                }
            } destination: { _ in Text("Pushed") }
            .barGroupSpacing(room.projectedValue)
        }
        defer { host.finish() }
        let between = { ((try? WebBrowser.evaluate(measured, on: 0)) ?? nil)?.split(separator: " ").last.flatMap { Int($0) } }
        host.settle { between() == 30 }
        XCTAssertEqual(between(), 30, "\(edge): the room the state holds")
        room.wrappedValue = 14
        host.settle { between() == 14 }
        XCTAssertEqual(between(), 14, "\(edge): a write to it reaches the bar")
    }

    /// THE BAR'S OWN BUTTONS WEAR THEIR EDGE'S LOOK: the foot's More the bottom's look of the bar's actions, the
    /// window bar's More the top's.
    func testTheOwnButtonsWearTheirEdgesLook() throws {
        let host = WebRuntime.running { EdgeLookPage() }
        defer { host.finish() }
        let ground = { (bar: String) in
            "(() => { const b = [...document.querySelectorAll('\(bar) button[aria-label=More]')]"
                + ".find((b) => b.getClientRects().length > 0);"
                + " if (!b) return 'none'; b.style.transition = 'none'; return getComputedStyle(b).backgroundColor; })()"
        }
        let (foot, top) = (ground(".stateui-bottom-toolbar"), ground(".stateui-window > .stateui-bar"))
        host.settle { (try? WebBrowser.evaluate(foot, on: 0)) == "rgb(255, 0, 0)" }
        host.settle { (try? WebBrowser.evaluate(top, on: 0)) == "rgb(0, 128, 0)" }

        XCTAssertEqual(try WebBrowser.evaluate(foot, on: 0), "rgb(255, 0, 0)", "the foot's More")
        XCTAssertEqual(try WebBrowser.evaluate(top, on: 0), "rgb(0, 128, 0)", "the window bar's More")
    }

    /// A TOGGLE'S WORDS STAND IN THE PAGE'S FONT WHERE IT SAYS NONE: no font of their own written on them; a size
    /// said stands them at it.
    func testAToggleSaysItsWordsInThePagesFontUnlessToldAnother() throws {
        let host = WebRuntime.running {
            VStack {
                Toggle("Plain", isOn: false)
                Toggle("Large", isOn: false).font(.size(28))
            }
        }
        defer { host.finish() }
        let said = """
            [...document.querySelectorAll('.stateui-toggle span')].filter((s) => s.textContent.trim())
              .map((s) => s.textContent.trim() + ':' + (s.style.fontSize || 'none')).join(',')
            """
        host.settle { ((try? WebBrowser.evaluate(said, on: 0)) ?? nil)?.contains("Large") == true }
        let read = try XCTUnwrap(WebBrowser.evaluate(said, on: 0))
        XCTAssertTrue(read.contains("Plain:none"), read)
        XCTAssertFalse(read.contains("Large:none"), read)
    }

    /// WORDS ON A BAR WEAR ONLY THE LOOK THEY SAY: words saying nothing of their look carry no style of their own,
    /// standing as they always did; words given a weight wear it.
    func testWordsOnABarWearOnlyTheLookTheySay() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").toolbar(.bottom) {
                    Text("Plain").id("plain")
                    Text("Bold").font(.weight(.bold)).id("bold")
                }
            } destination: { _ in Text("Pushed") }
        }
        let styles = "[...document.querySelectorAll('.stateui-bar-label')].map((l) => l.getAttribute('style') ?? '')"
            + ".join('|')"
        host.settle { ((try? WebBrowser.evaluate(styles, on: 0)) ?? nil)?.contains("|") == true }
        let said = try XCTUnwrap(WebBrowser.evaluate(styles, on: 0)).split(separator: "|", omittingEmptySubsequences: false)
        XCTAssertEqual(said.first, "", "the plain words wear no style of their own")
        XCTAssertTrue(said.last?.contains("font-weight") == true, "the bold words wear their weight: \(said)")
    }

    /// Groups placed behind a bar's More are sections of its menu, a line between two - on the window's bar and on
    /// the bar at the page's foot.
    func testGroupsBehindTheOverflowAreSectionsOfItsMenu() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar {
                        ToolbarGroup {
                            Button("Rename")
                            Button("Move")
                        }
                        .placement(at: .overflow)
                        Button("Delete").placement(at: .overflow)
                    }
                    .toolbar(.bottom) {
                        Button("Share").placement(at: .overflow)
                        Button("Print").placement(at: .overflow)
                    }
            } destination: { _ in Text("Pushed") }
        }
        let open = "[...document.querySelectorAll('.stateui-menu')].filter((m) => m.matches(':popover-open'))"
        let said = "\(open).map((m) => [...m.children].map((c) => c.getAttribute('role') === 'separator' ? '-'"
            + " : [...c.querySelectorAll('span')].pop()?.textContent ?? '').join(';')).join(' and ')"
        let mores = [
            (".stateui-window > .stateui-bar > .stateui-bar-actions > button[aria-label=More]", "Rename;Move;-;Delete"),
            (".stateui-bottom-toolbar > .stateui-bar-actions > button[aria-label=More]", "Share;-;Print"),
        ]
        for (more, sections) in mores {
            let shown = "((b) => !!b && !b.closest('[hidden]'))(document.querySelector('\(more)'))"
            host.settle { (try? WebBrowser.truth(shown, on: 0)) == true }
            try WebBrowser.run("document.querySelector('\(more)').click()")
            XCTAssertEqual(try WebBrowser.evaluate(said, on: 0), sections, more)
            try WebBrowser.run("\(open).forEach((m) => m.hidePopover())")
        }
    }

    /// A held button selects no words: a finger held on a button - the page's, the bar's, a tab's - presses it, and
    /// the browser's selection never takes its words.
    func testALongPressButtonSelectsNoWords() throws {
        let host = WebRuntime.running {
            TabView([0, 1]) { tab in
                VStack { Button("Reset") }
                    .pageTitle("Tab \(tab)")
                    .toolbar { Button("Share") }
            }
        }
        let count = "document.querySelectorAll('.stateui-window button').length"
        host.settle { (try? WebBrowser.number(count, on: 0)) ?? 0 >= 4 }
        let selectable = """
            [...document.querySelectorAll('.stateui-window button')]
              .filter((b) => getComputedStyle(b).userSelect !== 'none')
              .map((b) => b.innerText.trim() || b.getAttribute('aria-label')).join(',')
            """

        XCTAssertEqual(try WebBrowser.evaluate(selectable, on: 0) ?? "", "", "buttons whose words a long press selects")
    }

    /// The page stands in a desktop's window on every machine, a machine with no mouse too, and after a touch screen's
    /// run: its pointer a mouse that hovers, which the looks under the pointer wait for.
    func testThePagesPointerIsADesktopsMouseOnEveryMachine() throws {
        let pointer = "['hover', 'any-hover', 'pointer', 'any-pointer'].map((f) => f + ' '"
            + " + ['hover', 'fine', 'coarse', 'none'].find((v) => matchMedia(`(${f}: ${v})`).matches)).join(', ')"

        XCTAssertEqual(try WebBrowser.evaluate(pointer, on: 0), "hover hover, any-hover hover, pointer fine, any-pointer fine")
    }

    /// A grouped button lights under a pointer that hovers, whatever the bar's look: its group's ground at rest, its
    /// own light over it - as a button standing alone lights.
    func testAGroupedButtonLightsUnderThePointerInEveryLook() throws {
        let itemLook = State(wrappedValue: BarItemLook.glass)
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Notes").toolbar {
                    ToolbarGroup {
                        Button("Add")
                        Button("Edit")
                    }
                }
            } destination: { _ in Text("Pushed") }
            .barItemLook(itemLook.wrappedValue)
        }
        let add = "[...document.querySelectorAll('.stateui-window > .stateui-bar .stateui-bar-group button')]"
            + ".find((b) => b.innerText.trim() === 'Add')"
        let bar = "document.querySelector('.stateui-window > .stateui-bar')"
        host.settle { (try? WebBrowser.truth("!!\(add)", on: 0)) == true }
        try WebBrowser.run("document.querySelectorAll('dialog[open]').forEach((d) => d.close())")
        let middle = try XCTUnwrap(WebBrowser.evaluate(
            "(() => { const r = \(add).getBoundingClientRect(); return (r.left + r.width / 2) + ',' + (r.top + r.height / 2); })()",
            on: 0)).split(separator: ",").compactMap { Double($0) }
        let ground = { try WebBrowser.evaluate("(\(add).style.transition = 'none', getComputedStyle(\(add)).backgroundColor)", on: 0) }
        let move = { (x: Double, y: Double) -> Void in
            WebBrowser.ask([
                ("mouse", .words("mouseMoved")), ("x", .number(x)), ("y", .number(y)), ("count", .number(1)),
                ("held", .truth(false)), ("deltaY", .number(0)), ("modifiers", .number(0)), ("button", .words("left")),
            ])
        }
        var lit: [String: String] = [:]
        for look in [BarItemLook.glass, .plain, .rounded] {
            itemLook.wrappedValue = look
            host.settle { (try? WebBrowser.evaluate("\(bar).dataset.barItemLook ?? 'glass'", on: 0)) == "\(look)" }
            move(0, 0)
            let rest = try ground()
            move(middle[0], middle[1])
            host.settle { (try? WebBrowser.truth("\(add).matches(':hover')", on: 0)) == true }
            lit["\(look)"] = try ground() != rest ? "lit" : "unlit"
        }

        XCTAssertEqual(lit, ["glass": "lit", "plain": "lit", "rounded": "lit"])
    }

    /// A button on a bar that cannot be chosen lights under no pointer and no press, whatever the bar's look - as a
    /// menu's entry that cannot be chosen.
    func testADisabledBarButtonLightsUnderNoPointer() throws {
        let itemLook = State(wrappedValue: BarItemLook.glass)
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Notes").toolbar {
                    ToolbarGroup {
                        Button("Add")
                        Button("Edit").isEnabled(false)
                    }
                }
            } destination: { _ in Text("Pushed") }
            .barItemLook(itemLook.wrappedValue)
        }
        let edit = "[...document.querySelectorAll('.stateui-window > .stateui-bar .stateui-bar-group button')]"
            + ".find((b) => b.innerText.trim() === 'Edit')"
        let bar = "document.querySelector('.stateui-window > .stateui-bar')"
        host.settle { (try? WebBrowser.truth("!!\(edit)", on: 0)) == true }
        try WebBrowser.run("document.querySelectorAll('dialog[open]').forEach((d) => d.close())")
        let middle = try XCTUnwrap(WebBrowser.evaluate(
            "(() => { const r = \(edit).getBoundingClientRect(); return (r.left + r.width / 2) + ',' + (r.top + r.height / 2); })()",
            on: 0)).split(separator: ",").compactMap { Double($0) }
        let ground = { try WebBrowser.evaluate("(\(edit).style.transition = 'none', getComputedStyle(\(edit)).backgroundColor)", on: 0) }
        let mouse = { (kind: String, x: Double, y: Double) -> Void in
            WebBrowser.ask([
                ("mouse", .words(kind)), ("x", .number(x)), ("y", .number(y)), ("count", .number(1)),
                ("held", .truth(kind == "mousePressed")), ("deltaY", .number(0)), ("modifiers", .number(0)),
                ("button", .words("left")),
            ])
        }
        var lit: [String: String] = [:]
        for look in [BarItemLook.glass, .plain, .rounded] {
            itemLook.wrappedValue = look
            host.settle { (try? WebBrowser.evaluate("\(bar).dataset.barItemLook ?? 'glass'", on: 0)) == "\(look)" }
            mouse("mouseMoved", 0, 0)
            let rest = try ground()
            mouse("mouseMoved", middle[0], middle[1])
            host.settle { (try? WebBrowser.truth("\(edit).matches(':hover')", on: 0)) == true }
            let over = try ground()
            mouse("mousePressed", middle[0], middle[1])
            let pressed = try ground()
            mouse("mouseReleased", middle[0], middle[1])
            lit["\(look)"] = over == rest && pressed == rest ? "unlit" : "lit"
        }

        XCTAssertEqual(lit, ["glass": "unlit", "plain": "unlit", "rounded": "unlit"])
    }

    /// A setting standing on keeps its tint under the pointer on glass: the light a pointer brings a bar's button
    /// gives way to the tint saying it is on.
    func testASettingStandingOnKeepsItsTintUnderThePointer() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Notes").toolbar { ToolbarToggle("Pin", isOn: true) }
            } destination: { _ in Text("Pushed") }
            .barItemLook(.glass)
        }
        let pin = "[...document.querySelectorAll('.stateui-window > .stateui-bar button')]"
            + ".find((b) => b.innerText.trim() === 'Pin')"
        host.settle { (try? WebBrowser.truth("!!\(pin) && \(pin).getAttribute('aria-pressed') === 'true'", on: 0)) == true }
        try WebBrowser.run("document.querySelectorAll('dialog[open]').forEach((d) => d.close())")
        let middle = try XCTUnwrap(WebBrowser.evaluate(
            "(() => { const r = \(pin).getBoundingClientRect(); return (r.left + r.width / 2) + ',' + (r.top + r.height / 2); })()",
            on: 0)).split(separator: ",").compactMap { Double($0) }
        let ground = { try WebBrowser.evaluate("(\(pin).style.transition = 'none', getComputedStyle(\(pin)).backgroundColor)", on: 0) }
        let move = { (x: Double, y: Double) -> Void in
            WebBrowser.ask([
                ("mouse", .words("mouseMoved")), ("x", .number(x)), ("y", .number(y)), ("count", .number(1)),
                ("held", .truth(false)), ("deltaY", .number(0)), ("modifiers", .number(0)), ("button", .words("left")),
            ])
        }
        move(0, 0)
        let tint = try ground()
        move(middle[0], middle[1])
        host.settle { (try? WebBrowser.truth("\(pin).matches(':hover')", on: 0)) == true }

        XCTAssertEqual(try ground(), tint)
    }

    /// A bar's button saying the room inside it is as tall as its words and that room, as a control is - lower than
    /// the bar's own buttons stand where it says none.
    func testABarButtonSayingItsRoomIsAsTallAsItsWordsAndRoom() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Notes").toolbar {
                    Button("Save").padding(horizontal: 10, vertical: 4)
                    Button("Sort")
                }
            } destination: { _ in Text("Pushed") }
        }
        let button = { (words: String) in
            "[...document.querySelectorAll('.stateui-window > .stateui-bar button')].find((b) => b.innerText.trim() === '\(words)')"
        }
        host.settle { (try? WebBrowser.truth("!!\(button("Save")) && !!\(button("Sort"))", on: 0)) == true }
        let height = { (words: String) in try WebBrowser.number("\(button(words)).getBoundingClientRect().height", on: 0) ?? 0 }
        let words = try WebBrowser.number("\(button("Save")).querySelector('span').getBoundingClientRect().height", on: 0) ?? 0

        XCTAssertEqual(try height("Save"), words + 8, accuracy: 1, "its words and the room it says")
        XCTAssertEqual(try height("Sort"), 42, accuracy: 0.5, "the bar's own height where it says none")
    }

    /// The application's name over a sidebar beside the page stands at the start of its part, in line with the
    /// content of the rows under it - 20 from the edge - the toggle at the part's end.
    func testTheApplicationsNameStandsAtTheStartOverTheSidebar() throws {
        let host = WebRuntime.running {
            SidebarView {
                Text("Samples").pageTitle("Gallery")
            } detail: {
                Text("Detail").pageTitle("Page")
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        let bar = "document.querySelector('.stateui-window > .stateui-bar')"
        let name = "\(bar).querySelector('.stateui-bar-name')"
        let side = "\(bar).querySelector('.stateui-bar-side')"
        host.settle {
            (try? WebBrowser.truth("\(bar).dataset.sidebar === 'shown' && \(name).textContent === 'Gallery'", on: 0)) == true
        }
        let start = try XCTUnwrap(WebBrowser.number(
            "\(name).getBoundingClientRect().left - \(side).getBoundingClientRect().left", on: 0))

        XCTAssertEqual(start, 20, accuracy: 1, "in line with a row's content")
    }

    /// The application's mark - the sidebar's page's picture - stands before its name over the sidebar, 32 high and
    /// as wide as its picture is at that height.
    func testTheApplicationsMarkStandsBeforeItsNameOverTheSidebar() throws {
        let host = WebRuntime.running {
            SidebarView {
                Text("Samples").pageTitle("Gallery").pageIcon("test_dot.png")
            } detail: {
                Text("Detail").pageTitle("Page")
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        let bar = "document.querySelector('.stateui-window > .stateui-bar')"
        let mark = "\(bar).querySelector('.stateui-bar-brand img')"
        let name = "\(bar).querySelector('.stateui-bar-name')"
        host.settle {
            (try? WebBrowser.truth("\(bar).dataset.sidebar === 'shown' && !!\(mark) && !\(mark).hidden "
                + "&& \(mark).getBoundingClientRect().width > 0", on: 0)) == true
        }

        XCTAssertTrue(try WebBrowser.truth("(\(mark).getAttribute('src') ?? '').includes('test_dot')", on: 0), "its picture")
        XCTAssertTrue(try WebBrowser.truth(
            "\(mark).getBoundingClientRect().right <= \(name).getBoundingClientRect().left", on: 0), "before the name")
        XCTAssertEqual(try WebBrowser.number("\(mark).getBoundingClientRect().height", on: 0) ?? 0, 32, accuracy: 0.5)
        XCTAssertEqual(try WebBrowser.number("\(mark).getBoundingClientRect().width", on: 0) ?? 0, 48, accuracy: 0.5,
                       "a picture of 6 by 4, 32 high")
    }

    /// A clear bar paints nothing while nothing of the page stands under it, and stands on a blur in the page's hue
    /// while the rows the page lets under it pass under it - none once they are back at their start. A bar of a color
    /// paints itself instead.
    func testAClearBarShowsItsEdgeWhileRowsPassUnderIt() throws {
        let clear = State(wrappedValue: true)
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Grid { ScrollView { Text("rows").height(2000) }.id("rows") }.ignoresSafeArea(.all).pageTitle("Clear")
            } destination: { _ in Text("Pushed") }
            .barBackground(clear.wrappedValue ? .transparent : .white)
        }
        let bar = ".stateui-window > .stateui-bar"
        let rows = { (host.runtime.tree.root?.first(id: .named("rows"))?.native as? WebElement)?.view?.node }
        host.settle { rows() != nil }
        let node = try XCTUnwrap(rows())
        let under = { try WebBrowser.truth("document.querySelector('\(bar)').hasAttribute('data-under')", on: 0) }
        let edge = { (property: String) in
            try WebBrowser.evaluate("getComputedStyle(document.querySelector('\(bar)'), '::before').\(property)", on: 0)
        }
        XCTAssertFalse(try under(), "the rows at their start")
        XCTAssertEqual(try edge("content"), "none", "nothing drawn")

        try WebBrowser.run("e.scrollTop = 300", on: node)
        host.settle { (try? under()) == true }
        XCTAssertEqual(try edge("backdropFilter")?.hasPrefix("blur("), true, "a blur")
        XCTAssertNotEqual(try edge("backgroundColor"), "rgba(0, 0, 0, 0)", "in the page's hue")

        try WebBrowser.run("e.scrollTop = 0", on: node)
        host.settle { (try? under()) == false }
        XCTAssertEqual(try edge("content"), "none", "back at their start")

        try WebBrowser.run("e.scrollTop = 300", on: node)
        clear.wrappedValue = false
        host.settle { (try? self.look(bar, "backgroundColor")) == "rgb(255, 255, 255)" }
        XCTAssertEqual(try edge("content"), "none", "a bar of a color")
    }

    /// The bar's edge is the arrangement's: a hard one draws a line along the bar's foot while rows pass under it, and
    /// none draws nothing even then.
    func testABarsEdgeIsTheOneItsArrangementSays() throws {
        let edge = State(wrappedValue: ScrollEdgeLook.hard)
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Grid { ScrollView { Text("rows").height(2000) }.id("rows") }.ignoresSafeArea(.all).pageTitle("Edge")
            } destination: { _ in Text("Pushed") }
            .barBackground(.transparent)
            .scrollEdge(edge.wrappedValue, at: .top)
        }
        let rows = { (host.runtime.tree.root?.first(id: .named("rows"))?.native as? WebElement)?.view?.node }
        host.settle { rows() != nil }
        let before = { (property: String) in
            try WebBrowser.evaluate(
                "getComputedStyle(document.querySelector('.stateui-window > .stateui-bar'), '::before').\(property)", on: 0)
        }
        try WebBrowser.run("e.scrollTop = 300", on: try XCTUnwrap(rows()))
        host.settle { (try? before("borderBottomStyle")) == "solid" }
        XCTAssertEqual(try before("borderBottomStyle"), "solid", "a line along its foot")

        edge.wrappedValue = .none
        host.settle { (try? before("content")) == "none" }
        XCTAssertEqual(try before("content"), "none", "nothing drawn, rows under it or not")
    }

    /// A sheet's bar stands over the top of its room, as the window's does: a page's content stands below it, and its
    /// rows let under it scroll under it, the bar showing its edge once they pass under it.
    func testASheetsRowsScrollUnderItsBar() throws {
        let under = State(wrappedValue: false)
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Grid { ScrollView { Text("rows").height(2000) }.id("rows") }
                        .ignoresSafeArea(under.wrappedValue ? .all : [])
                        .pageTitle("Sheet")
                } destination: { _ in Text("Next") }
                .barBackground(.transparent)
            }
        }
        let rows = { (host.runtime.tree.root?.first(id: .named("rows"))?.native as? WebElement)?.view?.node }
        host.settle { rows() != nil }
        let node = try XCTUnwrap(rows())
        let sheetBar = "document.querySelector('dialog.stateui-sheet[open] > .stateui-bar')"
        let top: () throws -> Double? = {
            try WebBrowser.number("e.getBoundingClientRect().top - \(sheetBar).getBoundingClientRect().top", on: node)
        }
        let barHeight = try XCTUnwrap(WebBrowser.number("\(sheetBar).getBoundingClientRect().height", on: 0))
        XCTAssertEqual(try XCTUnwrap(top()), barHeight, accuracy: 0.5, "below the bar")

        under.wrappedValue = true
        host.settle { (try? top()) == 0 }
        XCTAssertEqual(try XCTUnwrap(top()), 0, accuracy: 0.5, "under it")
        try WebBrowser.run("e.scrollTop = 300", on: node)
        host.settle { (try? WebBrowser.truth("\(sheetBar).hasAttribute('data-under')", on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth("\(sheetBar).hasAttribute('data-under')", on: 0), "its edge")
    }

    /// An editor given a ground of its own stands in it with no frame of the page's look, focused or not - the
    /// platforms' editors draw none; one given none keeps the frame.
    func testAnEditorGivenItsOwnGroundStandsWithNoFrame() throws {
        let host = WebRuntime.running {
            VStack {
                TextEditor(State(wrappedValue: "").projectedValue).id("plain")
                TextEditor(State(wrappedValue: "").projectedValue).background(Color.transparent).id("grounded")
            }
        }
        let editor = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node }
        host.settle { editor("plain") != nil && editor("grounded") != nil }
        let frame = { (id: String) in
            try WebBrowser.evaluate("getComputedStyle(e).borderTopColor", on: try XCTUnwrap(editor(id)))
        }
        XCTAssertNotEqual(try frame("plain"), "rgba(0, 0, 0, 0)", "the page's frame")
        XCTAssertEqual(try frame("grounded"), "rgba(0, 0, 0, 0)", "none")
        try WebBrowser.run("e.focus()", on: try XCTUnwrap(editor("grounded")))
        XCTAssertEqual(try frame("grounded"), "rgba(0, 0, 0, 0)", "none, focused")
        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(e).boxShadow", on: try XCTUnwrap(editor("grounded"))),
                       "none", "no ring, focused")
    }

    /// Segments stand in one frame, rounded at its ends and split by lines: a segment draws no frame, corners or
    /// ground of its own, but the selected one's accent, and the segments share the room the picker is given.
    func testSegmentsStandInOneFrame() throws {
        let host = WebRuntime.running {
            Picker(["Small", "Medium", "Large"], selection: State(wrappedValue: "Medium").projectedValue) { $0 }
                .kind(.segmented)
                .width(300)
        }
        host.settle { (try? WebBrowser.number("document.querySelectorAll('.stateui-segment').length", on: 0)) == 3 }
        let segment = { (index: Int, property: String) in
            try WebBrowser.evaluate(
                "getComputedStyle(document.querySelectorAll('.stateui-segment')[\(index)]).\(property)", on: 0)
        }
        XCTAssertEqual(try look(".stateui-segments", "borderTopWidth"), "1px", "one frame")
        XCTAssertNotEqual(try look(".stateui-segments", "borderTopLeftRadius"), "0px", "rounded at its ends")
        for index in 0..<3 {
            XCTAssertEqual(try segment(index, "borderTopLeftRadius"), "0px", "no corners of its own")
            XCTAssertEqual(try segment(index, "borderTopWidth"), "0px", "no frame of its own")
        }
        XCTAssertEqual(try segment(0, "backgroundColor"), "rgba(0, 0, 0, 0)", "no ground of its own")
        XCTAssertNotEqual(try segment(1, "backgroundColor"), "rgba(0, 0, 0, 0)", "the selected one's accent")
        XCTAssertEqual(try segment(1, "borderInlineStartWidth"), "1px", "a line between")
        let widths = try (0..<3).map {
            try XCTUnwrap(WebBrowser.number(
                "document.querySelectorAll('.stateui-segment')[\($0)].getBoundingClientRect().width", on: 0))
        }
        XCTAssertEqual(widths.reduce(0, +), 298, accuracy: 1, "sharing the room within the frame")
    }

    /// A picker's menu stands on a ground that lets what lies behind it through, as the platforms' pickers do.
    func testAPickersMenuLetsWhatLiesBehindThrough() throws {
        let host = WebRuntime.running {
            Picker(["Small", "Large"], selection: State(wrappedValue: "Small").projectedValue) { $0 }
        }
        host.settle { (try? WebBrowser.number("document.querySelectorAll('.stateui-room select').length", on: 0)) == 1 }
        let ground = try XCTUnwrap(look(".stateui-room select", "backgroundColor"))
        XCTAssertTrue(ground.hasPrefix("rgba(") || ground.contains("/"), "translucent: \(ground)")
    }

    func testAControlOverEveryPageWearsTheStylesheet() throws {
        let host = WebRuntime.running {
            Text("Beneath").overlays { VStack { Toggle(true).kind(.switch); Button("Over") } }
        }
        host.settle { (try? WebBrowser.number("document.querySelectorAll('.stateui-overlays input').length", on: 0)) == 1 }

        XCTAssertEqual(try look(".stateui-overlays input.stateui-switch", "appearance"), "none", "the page's switch")
        XCTAssertEqual(try look(".stateui-overlays button", "touchAction"), "manipulation", "a tap at once")
    }

    /// Where the user asks for less motion, nothing the stylesheet moves once - a sheet rising, its shade, a
    /// question, a menu, a page arriving, a drawer, a switch's knob, a bar's value, the loading screen fading - moves:
    /// each part it animates, or moves by a transition, stands in the less-motion rules.
    func testLessMotionStillsEveryPartTheStylesheetMoves() throws {
        _ = WebRuntime.running { Text("Still") }
        let moving = try WebBrowser.evaluate("""
            (() => {
              const rules = [];
              const walk = (list, still) => {
                for (const r of list) {
                  if (r.cssRules && r.media) walk(r.cssRules, still || r.media.mediaText.includes("prefers-reduced-motion"));
                  else if (r.style) rules.push({ r, still });
                }
              };
              for (const s of document.styleSheets) { try { walk(s.cssRules, false); } catch {} }
              const selectors = (text) => {
                const out = []; let depth = 0, from = 0;
                for (let i = 0; i < text.length; i++) {
                  if ("([".includes(text[i])) depth++;
                  else if (")]".includes(text[i])) depth--;
                  else if (text[i] === "," && depth === 0) { out.push(text.slice(from, i).trim()); from = i + 1; }
                }
                return [...out, text.slice(from).trim()];
              };
              const compounds = (selector) => {
                const out = []; let depth = 0, from = 0;
                for (let i = 0; i < selector.length; i++) {
                  if ("([".includes(selector[i])) depth++;
                  else if (")]".includes(selector[i])) depth--;
                  else if (depth === 0 && " >+~".includes(selector[i])) { out.push(selector.slice(from, i)); from = i + 1; }
                }
                return [...out, selector.slice(from)].filter(c => c !== "");
              };
              const tokens = (compound) => {
                const at = compound.indexOf("::");
                const body = at < 0 ? compound : compound.slice(0, at);
                return { pseudo: at < 0 ? "" : compound.slice(at), tag: (body.match(/^[a-z]+/) ?? [""])[0],
                         marks: [...(body.match(/\\.[a-z-]+/g) ?? []), ...(body.match(/\\[[^\\]]+\\]/g) ?? [])] };
              };
              const covers = (still, part) => {
                const [s, p] = [compounds(still), compounds(part)];
                if (s[s.length - 1] === "*") return tokens(s[s.length - 2] ?? "").marks.every(m => part.includes(m));
                const [a, b] = [tokens(s[s.length - 1]), tokens(p[p.length - 1])];
                return (a.tag !== "" || a.marks.length > 0) && a.pseudo === b.pseudo && (a.tag === "" || a.tag === b.tag)
                  && a.marks.every(m => b.marks.includes(m));
              };
              const glides = ["transform", "translate", "width", "height", "opacity", "padding", "margin", "inset",
                              "grid-template-columns", "top", "left", "right", "bottom", "--"];
              const moves = (style) => {
                const transition = style.transitionProperty || style.getPropertyValue("transition");
                return (style.animationName && style.animationName !== "none" && style.animationIterationCount !== "infinite")
                  || transition.split(",").some(t => glides.some(g => t.trim().startsWith(g)));
              };
              const stilled = rules.filter(x => x.still && x.r.style.animationName === "none"
                  && x.r.style.transitionProperty === "none").flatMap(x => selectors(x.r.selectorText));
              return rules.filter(x => !x.still && moves(x.r.style))
                .flatMap(x => selectors(x.r.selectorText))
                .filter(part => !stilled.some(still => covers(still, part)))
                .join(" | ");
            })()
            """, on: 0)

        XCTAssertEqual(moving, "", "these move where the user asks for less motion")
    }

    /// The sidebar stands beside the detail from the sidebar view's breakpoint on, and over it below: the stylesheet's
    /// drawer stops short of the width the host layer's rule shows the sidebar at, and its bar starts there.
    func testTheDrawerStopsWhereTheSidebarStandsBeside() throws {
        _ = WebRuntime.running { Text("Wide") }
        let widths = try WebBrowser.evaluate("""
            [...document.styleSheets].flatMap(s => { try { return [...s.cssRules]; } catch { return []; } })
              .filter(r => r.media && /(max|min)-width/.test(r.media.mediaText) && /stateui-split|data-sidebar/.test(r.cssText))
              .map(r => r.media.mediaText).join(" | ")
            """, on: 0) ?? ""
        let breakpoint = WebSidebarView.breakpoint
        let most = widths.matches(of: /max-width: ([0-9.]+)px/).compactMap { Double($0.1) }
        let least = widths.matches(of: /min-width: ([0-9.]+)px/).compactMap { Double($0.1) }

        XCTAssertFalse(most.isEmpty || least.isEmpty, widths)
        XCTAssertTrue(most.allSatisfy { $0 < breakpoint && $0 > breakpoint - 1 }, "the drawer reaches the breakpoint: \(widths)")
        XCTAssertTrue(least.allSatisfy { $0 == breakpoint }, "the sidebar beside starts past it: \(widths)")
    }

    /// Words on a band the tree paints and gives no color for them stand dark on a light band, whatever the page's
    /// own scheme - the window's bar's and a strip of tabs' alike, as the host layer's rule says.
    func testWordsOnALightBandStandDark() throws {
        let host = WebRuntime.running {
            TabView([0, 1]) { tab in Text("Tab \(tab)").pageTitle("Tab \(tab)") }
                .pageTitle("Light")
                .barBackground(.white)
        }
        host.settle { (try? self.look(".stateui-tab-strip > button", "color")) != nil }

        XCTAssertEqual(try look(".stateui-window .stateui-bar", "color"), "rgb(0, 0, 0)", "the window's bar")
        XCTAssertEqual(
            try look(".stateui-tab-strip > button:not([aria-selected=true])", "color"), "rgb(0, 0, 0)",
            "a tab not selected")
    }

    /// The page itself holds still under a finger: the window stands over the browser's, and a finger pulling past a
    /// view that does not scroll would pull the browser's page after it - bounced back, it takes the next tap to stop.
    func testThePageItselfNeverBounces() throws {
        let host = WebRuntime.running { Text("Still") }
        host.settle { (try? self.look(".stateui-window", "position")) != nil }

        XCTAssertEqual(try look("html", "overscrollBehaviorY"), "none", "the document")
        XCTAssertEqual(try look("body", "overscrollBehaviorY"), "none", "the body")
    }

    /// A bar's button moving from the part over the sidebar to the detail's as the sidebar hides slides there from
    /// where it stood, as the sidebar slides.
    func testAButtonMovingBetweenTheBarsPartsSlidesThere() throws {
        let shows = State(wrappedValue: true)
        let host = WebRuntime.running {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                Text("Books").pageTitle("All books")
            }
            .showsSidebar(shows.projectedValue)
            .toolbar { Button("Add").placement(.sidebar) }
        }
        let found = { (part: String) in
            (try? WebBrowser.truth("!!document.querySelector('\(part) .stateui-bar-group button')", on: 0)) == true
        }
        host.settle { found(".stateui-bar-side") }
        XCTAssertTrue(found(".stateui-bar-side"), "over the sidebar")

        shows.wrappedValue = false
        host.settle { found(".stateui-bar-start") }
        let sliding = "document.querySelector('.stateui-bar-start .stateui-bar-group button').getAnimations().length"
        XCTAssertEqual(try WebBrowser.number(sliding, on: 0), 1, "at the detail's start, sliding there")
    }

    /// A bar's columns move as its sidebar view's sidebar does: where the sidebar first stands they stand at once, and
    /// as the user hides it the widths of the bar's first and last columns move with it, and nothing else of them.
    func testABarsColumnsMoveAsTheSidebarDoes() throws {
        let shows = State(wrappedValue: true)
        let host = WebRuntime.running {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                Text("Books").pageTitle("All books")
            }
            .showsSidebar(shows.projectedValue)
        }
        let bar = "document.querySelector('.stateui-window > .stateui-bar')"
        let moving = "\(bar).getAnimations().map((a) => a.transitionProperty).sort().join(',')"
        let sidebar = { try? WebBrowser.evaluate("\(bar)?.dataset.sidebar", on: 0) }
        host.settle { sidebar() == "shown" }
        XCTAssertEqual(try WebBrowser.evaluate(moving, on: 0) ?? "", "", "where the sidebar first stands, at once")

        shows.wrappedValue = false
        host.settle { sidebar() == "hidden" }
        XCTAssertEqual(try WebBrowser.evaluate(moving, on: 0), "--stateui-bar-first,--stateui-bar-last", "as it hides")
    }

    /// One computed style of the first element `selector` finds on the page.
    private func look(_ selector: String, _ property: String) throws -> String? {
        try WebBrowser.evaluate("getComputedStyle(document.querySelector('\(selector)')).\(property)", on: 0)
    }

    /// A browser animation that does not finish cannot keep a modal dialog over a released page.
    func testAClosingSheetLeavesWhenTheTreeEndsItsBudget() throws {
        let clock = DriverClock()
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running(clock: clock) {
            Text("Beneath").sheet(isPresented: shown.projectedValue) {
                Text("Inside").accessibilityIdentifier("inside")
            }
        }
        defer { host.finish() }
        let dialog = "document.querySelector('dialog.stateui-sheet[open]')"
        host.settle { (try? WebBrowser.truth("!!\(dialog)", on: 0)) == true }
        try WebBrowser.run("document.getAnimations().forEach(a => a.finish())")
        shown.wrappedValue = false
        host.runtime.pump.turn()
        try WebBrowser.run("""
            const d = \(dialog);
            if (d) d.getAnimations().forEach(a => a.pause())
            """)
        XCTAssertTrue(try WebBrowser.truth("!!\(dialog)?.hasAttribute('data-closing')", on: 0))

        clock.now += RetainedExits.timeLimit + 1
        host.frame()
        XCTAssertEqual(host.runtime.tree.exits.count, 0)
        XCTAssertFalse(try WebBrowser.truth("!!\(dialog)", on: 0),
                       "a dialog outlived the tree's release")
    }

    /// A dismissal sent to a dialog on its way out cannot close its predecessor.
    func testAClosingSheetAcceptsNoSecondDismissal() throws {
        let first = State(wrappedValue: true)
        let second = State(wrappedValue: true)
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: first.projectedValue) {
                Text("First").sheet(isPresented: second.projectedValue) { Text("Second") }
            }
        }
        defer { host.finish() }
        let sheets = "document.querySelectorAll('dialog.stateui-sheet[open]')"
        host.settle { (try? WebBrowser.number("\(sheets).length", on: 0)) == 2 }
        try WebBrowser.run("document.getAnimations().forEach(a => a.finish())")

        second.wrappedValue = false
        host.runtime.pump.turn()
        let closing = "document.querySelector('dialog.stateui-sheet[data-closing]')"
        XCTAssertTrue(try WebBrowser.truth("!!\(closing)", on: 0))
        try WebBrowser.run("""
            const d = \(closing);
            if (d) {
              d.getAnimations().forEach(a => a.pause());
              d.dispatchEvent(new Event('cancel', { cancelable: true }));
            }
            """)
        host.runtime.pump.turn()
        XCTAssertTrue(first.wrappedValue, "the dismissal reached the sheet beneath")
        XCTAssertTrue(try WebBrowser.truth("\(closing)?.inert === true", on: 0),
                      "the closing dialog still takes input")
    }

    /// A SHEET CLOSING TAKES ITS STACK AND THE STACK'S INSETS OUT WITH IT: both stand in the dialog as it falls below
    /// the screen, and go with it.
    func testASheetClosingKeepsItsStackAndItsInsets() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: shown.projectedValue) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Sheet").accessibilityIdentifier("inside").pageTitle("Sheet")
                } destination: { _ in Text("Next") }
                .safeAreaInset(edge: .bottom) { Text("Player").accessibilityIdentifier("player") }
            }
        }
        defer { host.finish() }
        let sheet = "document.querySelector('dialog.stateui-sheet[open]')"
        let seen = {
            (try? WebBrowser.evaluate("""
                ((d) => d ? [d.hasAttribute('data-closing'), !!d.querySelector('[data-identifier=inside]'),
                  !!d.querySelector('[data-identifier=player]')].join(' ') : 'gone')(\(sheet))
                """, on: 0)) ?? "-"
        }
        host.settle { seen() == "false true true" }
        XCTAssertEqual(seen(), "false true true", "the stack and its inset in the sheet")

        shown.wrappedValue = false
        host.settle { seen().hasPrefix("true") || seen() == "gone" }
        XCTAssertEqual(seen(), "true true true", "on its way out with both in it")
        host.settle { seen() == "gone" }
        XCTAssertEqual(seen(), "gone", "gone once out")
    }

    /// ON A PHONE A PAGE POPPED TAKES THE BAR AT ITS FOOT OUT WITH IT.
    func testOnAPhoneAPagePoppedTakesItsFootBarOut() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let path = State(wrappedValue: [1])
        let host = WebRuntime.running {
            NavigationStack(path.projectedValue) {
                Text("Root").pageTitle("Root")
            } destination: { _ in
                Text("Next").pageTitle("Next").accessibilityIdentifier("next").toolbar(.bottom) { Button("Save") {} }
            }
        }
        defer { host.finish() }
        let next = "document.querySelector('[data-identifier=next]')"
        let left = { (try? WebBrowser.number("((n) => n ? n.getBoundingClientRect().left : -1)(\(next))", on: 0)) ?? -1 }
        let foot = "!!\(next)?.closest('section')?.querySelector('.stateui-foot-bar')"
        host.settle { left() >= 0 && (try? WebBrowser.truth(foot, on: 0)) == true }
        let stood = left()

        path.wrappedValue = []
        host.settle { left() > stood + 60 || left() < 0 }
        XCTAssertGreaterThan(left(), stood + 60, "on its way out")
        XCTAssertTrue(try WebBrowser.truth(foot, on: 0), "its bar at its foot still")
    }

    /// A tabbed page popped from a stack takes its own inset with it throughout the slide.
    func testAPoppedArrangementTakesItsFrameAndItsInsetWithIt() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let path = State(wrappedValue: [1])
        let clock = DriverClock()
        let host = WebRuntime.running(clock: clock) {
            NavigationStack(path.projectedValue) {
                Text("Root").pageTitle("Root")
            } destination: { _ in
                TabView([0]) { _ in
                    Text("Next").pageTitle("Next").accessibilityIdentifier("next")
                }
                .safeAreaInset(edge: .top) {
                    Text("Heading").height(40).accessibilityIdentifier("heading")
                }
            }
        }
        defer { host.finish() }
        let left = { (name: String) in
            try WebBrowser.number("""
                ((v) => v ? v.getBoundingClientRect().left : -1000)(
                  document.querySelector('[data-identifier=\(name)]'))
                """, on: 0) ?? -1000
        }
        host.settle { (try? left("next")) ?? -1000 >= 0 && (try? left("heading")) ?? -1000 >= 0 }
        let page = try left("next")
        let heading = try left("heading")
        XCTAssertGreaterThanOrEqual(page, 0)
        XCTAssertGreaterThanOrEqual(heading, 0)

        path.wrappedValue = []
        host.runtime.pump.turn()
        clock.now += 160
        host.frame()
        let pageMove = try left("next") - page
        let headingMove = try left("heading") - heading
        XCTAssertGreaterThan(pageMove, 1, "the page is still moving out")
        XCTAssertEqual(headingMove, pageMove, accuracy: 1, "the inset moves with its arrangement")

        clock.now += 500
        host.frame()
        XCTAssertEqual(try left("next"), -1000)
        XCTAssertEqual(try left("heading"), -1000)
    }

    func testEveryPicturedChoiceCanBeReachedInANarrowBar() throws {
        for kind in [PickerKind.tabBar, .segmented] {
            let selected = State(wrappedValue: "All")
            let host = WebRuntime.running(reducesMotion: true) {
                VStack {
                    Picker(["All", "Favorites", "People", "Shared"],
                           selection: selected.projectedValue) { item in
                        Label(item, icon: item == "All" ? nil : .star)
                    }
                    .kind(kind).font(.size(17)).width(288)
                }
            }
            defer { host.finish() }
            let group = try XCTUnwrap(host.views(WebChoiceGroupView.self).first)
            host.settle {
                (try? WebBrowser.truth("e.clientWidth > 0", on: group.node)) == true
            }

            let reachable = """
                e.scrollWidth <= e.clientWidth + 1 ||
                ['auto', 'scroll'].includes(getComputedStyle(e).overflowX)
                """
            XCTAssertTrue(try WebBrowser.truth(reachable, on: group.node),
                          "\(kind) lets the last choice escape without a way to reach it")
        }
    }

    /// A menu opened in a sheet stands in the sheet's dialog, where the user's click reaches it.
    func testAMenuOnASheetReceivesTheUsersClick() throws {
        var chosen = 0
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Under").sheet(
                isPresented: State(wrappedValue: true).projectedValue
            ) {
                Menu("Export") {
                    Button("PDF") { chosen += 1 }
                }
            }
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        host.settle {
            (try? WebBrowser.truth(
                "!!e.closest('dialog[open]')", on: button.node)) == true
        }
        try WebBrowser.run("e.click()", on: button.node)
        let row = "document.querySelector('.stateui-menu:popover-open [role=menuitem]')"
        host.settle {
            (try? WebBrowser.truth("!!\(row)", on: 0)) == true
        }

        let point = try XCTUnwrap(WebBrowser.evaluate("""
            (() => {
              const b = \(row), r = b.getBoundingClientRect();
              return [r.left + r.width / 2, r.top + r.height / 2].join(',');
            })()
            """, on: 0)).split(separator: ",").compactMap { Double($0) }
        XCTAssertEqual(point.count, 2)
        guard point.count == 2 else { return }

        XCTAssertTrue(try WebBrowser.truth("""
            \(row).contains(document.elementFromPoint(\(point[0]), \(point[1])))
            """, on: 0), "the menu is visible but its row is inert")

        for kind in ["mousePressed", "mouseReleased"] {
            WebBrowser.ask([
                ("mouse", .words(kind)), ("x", .number(point[0])),
                ("y", .number(point[1])),
            ])
        }
        host.settle { chosen != 0 }
        XCTAssertEqual(chosen, 1, "the sheet's menu took no click")
    }

    /// A popover its sheet comes with stands in the sheet's dialog too, where the user's click reaches it.
    func testAPopoverItsSheetComesWithReceivesTheUsersClick() throws {
        var chosen = 0
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Under").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                Text("Draft").popover(isPresented: State(wrappedValue: true).projectedValue) {
                    Button("Inside") { chosen += 1 }
                }
            }
        }
        defer { host.finish() }
        let button = "[...document.querySelectorAll('button')].find((b) => b.innerText.trim() === 'Inside')"
        host.settle { (try? WebBrowser.truth("!!\(button)?.closest(':popover-open')", on: 0)) == true }

        XCTAssertTrue(try WebBrowser.truth("!!\(button)?.closest('dialog[open]')", on: 0), "it stands outside its sheet")
        let point = try XCTUnwrap(WebBrowser.evaluate(
            "(() => { const r = \(button).getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2].join(','); })()",
            on: 0)).split(separator: ",").compactMap { Double($0) }
        for kind in ["mousePressed", "mouseReleased"] {
            WebBrowser.ask([("mouse", .words(kind)), ("x", .number(point[0])), ("y", .number(point[1]))])
        }
        host.settle { chosen != 0 }
        XCTAssertEqual(chosen, 1, "the sheet's popover took no click")
    }

    /// The sidebar button of a sheet's bar shows and hides the sheet's own sidebar.
    func testASheetsSidebarToggleOpensItsOwnSidebar() throws {
        let open = State(wrappedValue: false)
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Under").sheet(
                isPresented: State(wrappedValue: true).projectedValue
            ) {
                SidebarView {
                    Text("Folders")
                } detail: {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Draft")
                    } destination: { _ in Text("Next") }
                }
                .showsSidebar(open.projectedValue)
            }
        }
        defer { host.finish() }
        let toggle = """
            document.querySelector(
              'dialog.stateui-sheet[open] header button:has(> [data-glyph=sidebar])')
            """
        host.settle { (try? WebBrowser.truth("!!\(toggle)", on: 0)) == true }
        XCTAssertFalse(open.wrappedValue)
        try WebBrowser.run("\(toggle).click()")
        host.settle { open.wrappedValue }
        XCTAssertTrue(open.wrappedValue, "the sheet's sidebar button did nothing")
    }

    /// A finger on a menu open over a phone's sheet is the menu's: sliding down it neither moves the sheet nor closes it - a menu
    /// a button opened, or one the same finger opened by holding.
    func testAFingerOnAMenuOverAPhonesSheetPullsNoSheet() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        for held in [false, true] {
            let shown = State(wrappedValue: true)
            let host = WebRuntime.running(reducesMotion: true) {
                Text("Beneath").sheet(isPresented: shown.projectedValue) {
                    VStack {
                        Menu("Export") {
                            Button("PDF") {}
                            Button("Web page") {}
                        }
                        Text("Weekly notes").padding(20).contextMenu {
                            Button("Archive") {}
                            Button("Remove") {}
                        }
                    }
                }
            }
            defer { host.finish() }
            let sheet = "document.querySelector('dialog.stateui-sheet[open]')"
            let row = "document.querySelector('.stateui-menu:popover-open [role=menuitem]')"
            let words = "[...document.querySelectorAll('*')].find((e) => e.children.length === 0 && e.textContent === 'Weekly notes')"
            let middle = { (found: String) throws -> Point in
                let at = try XCTUnwrap(WebBrowser.evaluate(
                    "((r) => [r.left + r.width / 2, r.top + r.height / 2].join(' '))(\(found).getBoundingClientRect())", on: 0))
                    .split(separator: " ").compactMap { Double($0) }
                return Point(x: at[0], y: at[1])
            }
            let touch = { (kind: String, points: [Point]) in _ = WebBrowser.ask([("touch", .words(kind)), ("points", .points(points))]) }
            let standing = { (try? WebBrowser.evaluate("((d) => d ? d.style.translate || 'none' : 'gone')(\(sheet))", on: 0)) ?? "-" }
            let button = try XCTUnwrap(host.views(WebButtonView.self).first)
            host.settle { (try? WebBrowser.truth("!!e.closest('dialog[open]')", on: button.node)) == true }
            try WebBrowser.run("\(sheet).getAnimations().forEach((a) => a.finish())")

            if held { touch("touchStart", [try middle(words)]) } else { try WebBrowser.run("e.click()", on: button.node) }
            for _ in 0..<150 {
                guard (try? WebBrowser.truth("!!\(row)", on: 0)) != true else { break }
                host.step()
                WebBrowser.pause()
            }
            let from = held ? try middle(words) : try middle(row)
            if !held { touch("touchStart", [from]) }
            for down in [10.0, 60, 120, 180] {
                touch("touchMove", [Point(x: from.x, y: from.y + down)])
                host.step()
            }
            XCTAssertEqual(standing(), "none", "the menu's finger pulled the sheet, held: \(held)")
            touch("touchEnd", [])
            for _ in 0..<5 { host.step() }
            XCTAssertTrue(shown.wrappedValue, "the menu's finger closed the sheet, held: \(held)")
        }
    }

    /// A menu opened in a popover keeps the popover it stands in, and its entry is chosen there.
    func testAMenuKeepsThePopoverItWasOpenedIn() throws {
        let editing = State<Int?>(wrappedValue: 1)
        var chosen = 0
        let host = WebRuntime.running(reducesMotion: true) {
            Button("Filters") {}
                .popover(item: editing.projectedValue) { _ in
                    Menu("Format") {
                        Button("PDF") { chosen += 1 }
                    }
                }
        }
        defer { host.finish() }

        let panel = ".stateui-popover:popover-open"
        host.settle {
            (try? WebBrowser.truth(
                "!!document.querySelector('\(panel) button')", on: 0)) == true
        }
        try WebBrowser.run("document.querySelector('\(panel) button').click()")
        for _ in 0..<4 { host.step() }

        XCTAssertEqual(editing.wrappedValue, 1,
                       "opening Format dismissed Filters")
        XCTAssertTrue(try WebBrowser.truth(
            "!!document.querySelector('\(panel)')", on: 0),
            "the panel disappeared under its own menu")

        let row = ".stateui-menu:popover-open [role=menuitem]"
        guard try WebBrowser.truth(
            "!!document.querySelector('\(row)')", on: 0)
        else { return XCTFail("the choice disappeared with the panel") }
        WebBrowser.ask([("key", .words("ArrowDown"))])
        for _ in 0..<3 { host.step() }
        XCTAssertTrue(try WebBrowser.truth(
            "document.activeElement.matches('\(row):focus-visible') && getComputedStyle(document.activeElement).boxShadow === 'none'",
            on: 0), "an entry reached by the arrows wears the panel's ring")

        try WebBrowser.run("document.querySelector('\(row)').click()")
        host.settle { chosen == 1 }
        XCTAssertEqual(chosen, 1)
        XCTAssertEqual(editing.wrappedValue, 1)
    }

    /// A popover on a view in another waits for that one, and comes open in it.
    func testAPopoverInAClosedPopoverWaitsForIt() throws {
        let (filters, hint) = (State(wrappedValue: false), State(wrappedValue: true))
        let host = WebRuntime.running(reducesMotion: true) {
            Button("Filters") {}
                .popover(isPresented: filters.projectedValue) {
                    Text("Sort").popover(isPresented: hint.projectedValue) { Text("New") }
                }
        }
        defer { host.finish() }
        let open = "document.querySelectorAll('.stateui-popover:popover-open').length"
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try WebBrowser.number(open, on: 0), 0, "the hint stands alone, its anchor in no page")

        filters.wrappedValue = true
        host.settle { (try? WebBrowser.number(open, on: 0)) == 2 }
        XCTAssertEqual(try WebBrowser.number(open, on: 0), 2)
        XCTAssertTrue(hint.wrappedValue, "the browser's closing was taken for the user's")
    }

    /// A popover in a sheet opened from another popover shows though that one went: the sheet stands without it.
    func testAPopoverInASheetOpenedFromAPopoverShows() throws {
        let options = State(wrappedValue: true)
        let (editing, help) = (State(wrappedValue: false), State(wrappedValue: false))
        let host = WebRuntime.running(reducesMotion: true) {
            Button("Options") {}
                .popover(isPresented: options.projectedValue) {
                    Text("Edit").sheet(isPresented: editing.projectedValue) {
                        Text("Draft").popover(isPresented: help.projectedValue) { Text("Help") }
                    }
                }
        }
        defer { host.finish() }
        host.settle { (try? WebBrowser.truth("!!document.querySelector('.stateui-popover:popover-open')", on: 0)) == true }

        options.wrappedValue = false
        editing.wrappedValue = true
        host.settle { (try? WebBrowser.truth("!!document.querySelector('dialog.stateui-sheet[open]')", on: 0)) == true }
        help.wrappedValue = true
        let shown = "!!document.querySelector('dialog.stateui-sheet[open] .stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth(shown, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(shown, on: 0), "the sheet's popover waits for one that is gone")
    }

    /// A context menu open in a popover the program closes goes with it: left open there unseen, it would keep the page's keys.
    func testAContextMenuGoesWithItsPopover() throws {
        let filters = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            Button("Filters") {}.popover(isPresented: filters.projectedValue) {
                Text("Sort").contextMenu { Button("Copy") {} }
            }
        }
        defer { host.finish() }
        let held = "document.querySelector('.stateui-popover:popover-open [data-holds-menu]')"
        host.settle { (try? WebBrowser.truth("!!\(held)", on: 0)) == true }
        try WebBrowser.run("\(held).dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true }))")
        let open = "!!document.querySelector('.stateui-menu:popover-open')"
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(open, on: 0))

        filters.wrappedValue = false
        host.settle { (try? WebBrowser.truth("!document.querySelector('.stateui-popover:popover-open')", on: 0)) == true }
        XCTAssertFalse(try WebBrowser.truth(open, on: 0), "the menu stayed open in a popover nobody sees")
    }

    /// A popover coming with a new view of a sheet already open stands in the sheet's dialog.
    func testANewAnchorInAnExistingSheetOwnsItsPopover() throws {
        let extra = State(wrappedValue: false)
        let problem = State<Int?>(wrappedValue: 1)
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Under").sheet(
                isPresented: State(wrappedValue: true).projectedValue
            ) {
                VStack {
                    Text("Draft")
                    if extra.wrappedValue {
                        Text("New field").popover(item: problem.projectedValue) {
                            _ in Button("Explain") {}
                        }
                    }
                }
            }
        }
        defer { host.finish() }
        host.settle {
            (try? WebBrowser.truth(
                "!!document.querySelector('dialog.stateui-sheet[open]')",
                on: 0)) == true
        }

        extra.wrappedValue = true
        let panel = "document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth("!!\(panel)", on: 0)) == true }

        XCTAssertTrue(try WebBrowser.truth(
            "!!\(panel)?.closest('dialog.stateui-sheet[open]')", on: 0),
            "the new anchor was still detached when its popover opened")
    }

    /// An open popover goes with its page as another covers it, and comes back with it.
    func testAnOpenPopoverGoesWithItsCoveredPage() throws {
        let (path, hint) = (State(wrappedValue: [Int]()), State(wrappedValue: true))
        let host = WebRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Inbox").popover(isPresented: hint.projectedValue) { Text("Pull to refresh") }
            } destination: { _ in
                Text("Message")
            }
        }
        defer { host.finish() }
        let open = "!!document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        path.wrappedValue = [1]
        host.settle { (try? WebBrowser.truth(open, on: 0)) == false }
        XCTAssertFalse(try WebBrowser.truth(open, on: 0), "it stands over a page its anchor is not on")
        XCTAssertTrue(hint.wrappedValue)
        path.wrappedValue = []
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(open, on: 0))
    }

    /// A press beside an open popover that opens a page too is the user's dismissal: the popover comes back with no page.
    func testAPressThatLeavesThePageDismissesItsPopover() throws {
        let (path, hint) = (State(wrappedValue: [Int]()), State(wrappedValue: true))
        let host = WebRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                VStack {
                    Button("Open") { path.wrappedValue = [1] }
                    Text("Sort").popover(isPresented: hint.projectedValue) { Text("New") }
                }
            } destination: { _ in
                Text("Message")
            }
        }
        defer { host.finish() }
        let open = "!!document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        let point = try XCTUnwrap(WebBrowser.evaluate(
            "((r) => [r.left + r.width / 2, r.top + r.height / 2].join(','))(e.getBoundingClientRect())", on: button.node))
            .split(separator: ",").compactMap { Double($0) }
        for kind in ["mousePressed", "mouseReleased"] {
            WebBrowser.ask([("mouse", .words(kind)), ("x", .number(point[0])), ("y", .number(point[1]))])
        }
        host.settle { path.wrappedValue == [1] && !hint.wrappedValue }
        XCTAssertEqual(path.wrappedValue, [1])
        XCTAssertFalse(hint.wrappedValue, "the press beside it dismissed nothing")

        path.wrappedValue = []
        for _ in 0..<5 { host.step() }
        XCTAssertFalse(try WebBrowser.truth(open, on: 0), "the popover the user dismissed came back")
    }

    /// A press beside an open popover dismisses it though the same press turns what it says.
    func testAPressThatTurnsThePopoversWordsDismissesItToo() throws {
        let (hint, count) = (State(wrappedValue: true), State(wrappedValue: 0))
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Button("Add") { count.wrappedValue += 1 }
                Text("Inbox").popover(isPresented: hint.projectedValue) { Text("\(count.wrappedValue) new") }
            }
        }
        defer { host.finish() }
        let open = "!!document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        let point = try XCTUnwrap(WebBrowser.evaluate(
            "((r) => [r.left + r.width / 2, r.top + r.height / 2].join(','))(e.getBoundingClientRect())", on: button.node))
            .split(separator: ",").compactMap { Double($0) }
        for kind in ["mousePressed", "mouseReleased"] {
            WebBrowser.ask([("mouse", .words(kind)), ("x", .number(point[0])), ("y", .number(point[1]))])
        }
        host.settle { !hint.wrappedValue }
        XCTAssertEqual(count.wrappedValue, 1)
        XCTAssertFalse(hint.wrappedValue, "the press beside it dismissed nothing")
        XCTAssertFalse(try WebBrowser.truth(open, on: 0))
    }

    /// A press beside a popover that asks it for another value shows that value in its place.
    func testAPressThatAsksForAnotherValueShowsIt() throws {
        let explained = State<String?>(wrappedValue: "Sync keeps your mail the same.")
        let host = WebRuntime.running(reducesMotion: true) {
            HStack {
                Button("Backup") { explained.wrappedValue = "Backup saves a copy." }
            }
            .popover(item: explained.projectedValue) { Text($0) }
        }
        defer { host.finish() }
        let panel = "document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth("!!\(panel)", on: 0)) == true }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        let point = try XCTUnwrap(WebBrowser.evaluate(
            "((r) => [r.left + r.width / 2, r.top + r.height / 2].join(','))(e.getBoundingClientRect())", on: button.node))
            .split(separator: ",").compactMap { Double($0) }
        for kind in ["mousePressed", "mouseReleased"] {
            WebBrowser.ask([("mouse", .words(kind)), ("x", .number(point[0])), ("y", .number(point[1]))])
        }
        // The browser's closing is heard by then, if it is told at all.
        for _ in 0..<10 { host.step() }
        XCTAssertEqual(explained.wrappedValue, "Backup saves a copy.", "the press's own value was dismissed")
        XCTAssertEqual(
            try WebBrowser.evaluate("\(panel)?.textContent.trim() ?? ''", on: 0), "Backup saves a copy.")
    }

    /// The button a popover stands by, pressed again, takes it away: a press writing what the state says already asks for
    /// nothing anew.
    func testItsOwnButtonPressedAgainTakesAPopoverAway() throws {
        let shown = State(wrappedValue: false)
        let host = WebRuntime.running(reducesMotion: true) {
            Button("Filters") { shown.wrappedValue = true }
                .popover(isPresented: shown.projectedValue) { Text("Unread") }
        }
        defer { host.finish() }
        let open = "!!document.querySelector('.stateui-popover:popover-open')"
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        for opens in [true, false, true] {
            let point = try XCTUnwrap(WebBrowser.evaluate(
                "((r) => [r.left + r.width / 2, r.top + r.height / 2].join(','))(e.getBoundingClientRect())", on: button.node))
                .split(separator: ",").compactMap { Double($0) }
            for kind in ["mousePressed", "mouseReleased"] {
                WebBrowser.ask([("mouse", .words(kind)), ("x", .number(point[0])), ("y", .number(point[1]))])
            }
            for _ in 0..<10 { host.step() }
            XCTAssertEqual(shown.wrappedValue, opens, opens ? "the press opened nothing" : "the press opened it again")
            XCTAssertEqual(try WebBrowser.truth(open, on: 0), opens)
        }
    }

    /// One coming with a sheet that rises stands by its anchor where the sheet comes to rest.
    func testAPopoverStandsByItsAnchorAsItsSheetRises() throws {
        let shown = State(wrappedValue: false)
        let host = WebRuntime.running(reducesMotion: false) {
            Text("Under").sheet(isPresented: shown.projectedValue) {
                Text("Draft").id("draft").popover(isPresented: State(wrappedValue: true).projectedValue) { Text("New") }
            }
        }
        defer { host.finish() }
        // The rise of a sheet on a page as narrow as a phone's, on this one.
        try WebBrowser.run("""
            const rise = document.head.appendChild(document.createElement('style'));
            rise.id = 'rise';
            rise.textContent = 'dialog.stateui-sheet[open] { animation: stateui-rise-whole 0.35s !important; }';
            """)
        defer { try? WebBrowser.run("document.getElementById('rise').remove()") }
        shown.wrappedValue = true
        let panel = "document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth("!!\(panel)", on: 0)) == true }
        host.settle { (try? WebBrowser.truth("document.getAnimations().length === 0", on: 0)) == true }

        let anchor = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("draft"))?.native as? WebElement)?.view)
        let (top, under) = (
            try XCTUnwrap(WebBrowser.number("\(panel).getBoundingClientRect().top", on: 0)),
            try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().bottom + 6", on: anchor.node)))
        XCTAssertEqual(top, under, accuracy: 2, "it stands where its anchor was as the sheet came")
    }

    /// A popover coming with a page that slides in stands by its anchor where the slide ends.
    func testAPopoverStandsByItsAnchorAsItsPageArrives() throws {
        let path = State(wrappedValue: [Int]())
        let host = WebRuntime.running(reducesMotion: false) {
            NavigationStack(path.projectedValue) {
                Text("Inbox")
            } destination: { _ in
                VStack {
                    Text("Sort").id("sort").popover(isPresented: State(wrappedValue: true).projectedValue) { Text("New") }
                }
            }
        }
        defer { host.finish() }
        // The slide of a page as narrow as a phone's, on this one.
        try WebBrowser.run("""
            const slide = document.head.appendChild(document.createElement('style'));
            slide.id = 'slide';
            slide.textContent = '.stateui-stack > [data-arriving] { animation: stateui-slide-in 0.35s !important; }';
            """)
        defer { try? WebBrowser.run("document.getElementById('slide').remove()") }
        path.wrappedValue = [1]
        let panel = "document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth("!!\(panel)", on: 0)) == true }
        host.settle { (try? WebBrowser.truth("document.getAnimations().length === 0", on: 0)) == true }

        let anchor = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("sort"))?.native as? WebElement)?.view)
        let (left, at) = (
            try XCTUnwrap(WebBrowser.number("\(panel).getBoundingClientRect().left", on: 0)),
            try XCTUnwrap(WebBrowser.number("Math.max(8, e.getBoundingClientRect().left)", on: anchor.node)))
        XCTAssertEqual(left, at, accuracy: 2, "it stands where its anchor was as the page came")
    }

    /// A popover on a page another covers waits until the user is back on it.
    func testAPopoverWaitsForItsCoveredPage() throws {
        let (path, hint) = (State(wrappedValue: [1]), State(wrappedValue: true))
        let host = WebRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Inbox").popover(isPresented: hint.projectedValue) { Text("Pull to refresh") }
            } destination: { _ in
                Text("Message")
            }
        }
        defer { host.finish() }
        let open = "!!document.querySelector('.stateui-popover:popover-open')"
        for _ in 0..<5 { host.step() }
        XCTAssertFalse(try WebBrowser.truth(open, on: 0), "the page under the message opened its popover over it")
        XCTAssertTrue(hint.wrappedValue)

        path.wrappedValue = []
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(open, on: 0), "the popover never came with its page")
        XCTAssertTrue(hint.wrappedValue)
    }

    /// A popover on a view of a tab nobody sees waits for that tab.
    func testAPopoverWaitsForItsSelectedTab() throws {
        let selected = State(wrappedValue: 0)
        let hint = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            TabView([0, 1]) { number in
                if number == 0 {
                    Text("Inbox").pageTitle("Inbox")
                } else {
                    Text("Sort")
                        .popover(isPresented: hint.projectedValue) {
                            Text("New sorting options")
                        }
                        .pageTitle("Archive")
                }
            }
            .selection(selected.projectedValue)
        }
        defer { host.finish() }

        let open = "!!document.querySelector('.stateui-popover:popover-open')"
        for _ in 0..<5 { host.step() }
        XCTAssertFalse(try WebBrowser.truth(open, on: 0),
                       "Archive's popover opened over Inbox")
        XCTAssertTrue(hint.wrappedValue)

        selected.wrappedValue = 1
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(open, on: 0),
                      "the popover never followed its tab into sight")
        XCTAssertTrue(hint.wrappedValue)
    }

    /// A press turning the branch a popover shows dismisses it as any other press beside it.
    func testChangingTheBranchOfABooleanPopoverDoesNotReopenIt() throws {
        let shown = State(wrappedValue: true)
        let unread = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Button("Mark read") { unread.wrappedValue = false }
                Text("Inbox").popover(isPresented: shown.projectedValue) {
                    if unread.wrappedValue {
                        Text("Unread")
                    } else {
                        Button("Undo") {}
                    }
                }
            }
        }
        defer { host.finish() }

        let panel = "document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth("!!\(panel)", on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth("!!\(panel)", on: 0))
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        // The browser's dismissal and the click, before the queued toggle.
        try WebBrowser.run("\(panel).hidePopover(); e.click()", on: button.node)
        for _ in 0..<10 { host.step() }

        XCTAssertFalse(unread.wrappedValue)
        XCTAssertFalse(shown.wrappedValue,
                       "changing the branch reopened the dismissed popover")
        XCTAssertFalse(try WebBrowser.truth("!!\(panel)", on: 0))
    }

    /// An open popover goes as a state hides the view it stands by, with no render, and comes back with it.
    func testAnOpenPopoverFollowsItsAnchorsBoundVisibility() throws {
        let visible = State(wrappedValue: true)
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Button("Options") {}
                    .isVisible(visible.projectedValue)
                    .popover(isPresented: shown.projectedValue) { Text("Sort") }
                Text("Other")
            }
        }
        defer { host.finish() }

        let anchor = try XCTUnwrap(host.views(WebButtonView.self).first)
        let open = "!!document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(open, on: 0))

        visible.wrappedValue = false
        host.settle { !anchor.isShown }
        XCTAssertFalse(anchor.isShown)
        XCTAssertFalse(try WebBrowser.truth(open, on: 0),
                       "the popover stayed after its anchor hid")
        XCTAssertTrue(shown.wrappedValue)

        visible.wrappedValue = true
        host.settle { (try? WebBrowser.truth(open, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(open, on: 0))
    }

    /// A press closing one item's popover and asking for another whose view it hides loses neither: the other waits.
    func testTheOldDismissalDoesNotEraseAnItemWaitingForItsAnchor() throws {
        let visible = State(wrappedValue: true)
        let topic = State<String?>(wrappedValue: "Sync")
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Button("Next") {
                    visible.wrappedValue = false
                    topic.wrappedValue = "Backup"
                }
                Text("Terms")
                    .isVisible(visible.wrappedValue)
                    .popover(item: topic.projectedValue) { Text($0) }
            }
        }
        defer { host.finish() }

        let panel = "document.querySelector('.stateui-popover:popover-open')"
        host.settle { (try? WebBrowser.truth("!!\(panel)", on: 0)) == true }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        try WebBrowser.run("\(panel).hidePopover(); e.click()", on: button.node)
        for _ in 0..<10 { host.step() }

        XCTAssertFalse(visible.wrappedValue)
        XCTAssertEqual(topic.wrappedValue, "Backup",
                       "Sync's closing erased the waiting Backup")
        visible.wrappedValue = true
        host.settle { (try? WebBrowser.truth("!!\(panel)", on: 0)) == true }
        XCTAssertEqual(try WebBrowser.evaluate(
            "\(panel)?.textContent.trim()", on: 0), "Backup")
    }

    /// A SHEET'S CLOSE BUTTON STAYS IN REACH while the search on its bar is open: it is the sheet's way out, no action of the page.
    func testAnOpenedSearchLeavesTheSheetsCloseButtonInReach() throws {
        let shown = State(wrappedValue: true)
        let query = State(wrappedValue: "tea")
        let host = WebRuntime.running(reducesMotion: true) {
            Text("Under").sheet(isPresented: shown.projectedValue) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Results").pageTitle("Find").toolbar {
                        SearchField(query.projectedValue).collapses(.always)
                    }
                } destination: { _ in Text("Next") }
            }
        }
        defer { host.finish() }

        let close = """
            document.querySelector(
              'dialog.stateui-sheet[open] > .stateui-bar[data-search=opened] \
            button:has(> [data-glyph=close])')
            """
        host.settle {
            (try? WebBrowser.truth("!!\(close)", on: 0)) == true
        }
        XCTAssertTrue(try WebBrowser.truth("!!\(close)", on: 0))

        let reachable = """
            ((b) => {
              const r = b.getBoundingClientRect();
              return r.width > 0 && r.height > 0 &&
                b.contains(document.elementFromPoint(
                  r.left + r.width / 2, r.top + r.height / 2));
            })(\(close))
            """
        host.settle {
            (try? WebBrowser.truth(reachable, on: 0)) == true
        }
        XCTAssertTrue(try WebBrowser.truth(reachable, on: 0),
                      "the opened search took away the sheet's Close button")
        XCTAssertEqual(query.wrappedValue, "tea")
        try WebBrowser.run("\(close).click()", on: 0)
        host.settle { !shown.wrappedValue }
        XCTAssertFalse(shown.wrappedValue, "it closes the sheet")
    }

    /// A PRESS IN A POPOVER MOVES WHAT IS DRAWN ONCE, and nothing of where the view is laid out.
    func testAPressInAPopoverMovesItsPresentationOnce() throws {
        let open = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            Button("Open") {}.popover(isPresented: open.projectedValue) {
                Rectangle().fill(.red).width(100).height(40)
                    .interaction(.press(values: .translation) { _ in
                        PresentationOffset(translation: Point(x: 16, y: 0))
                    })
                    .id("card")
            }
        }
        defer { host.finish() }

        host.settle {
            host.runtime.tree.root?.first(id: .named("card"))?
                .native.frameNumbers() != nil
        }
        let card = try XCTUnwrap(
            host.runtime.tree.root?.first(id: .named("card")))
        let before = try XCTUnwrap(card.native.frameNumbers())
        let start = try XCTUnwrap(card.native.cornerAsDrawn)

        card.hear(.press(.began, at: Point(x: 50, y: 20),
                         size: Size(width: 100, height: 40),
                         byFinger: false), in: host.runtime)
        host.settle { card.drawingTransform.translationX == 16 }

        let after = try XCTUnwrap(card.native.frameNumbers())
        let drawn = try XCTUnwrap(card.native.cornerAsDrawn)
        let sample = try XCTUnwrap(card.presentationSample)

        XCTAssertEqual(drawn.x - start.x, 16, accuracy: 0.1)
        XCTAssertEqual(after[4], before[4], accuracy: 0.1)
        XCTAssertEqual(after[0], before[0], accuracy: 0.1,
                       "the press entered the parent-relative layout")
        XCTAssertEqual(sample.presentationFrame.x - before[0],
                       16, accuracy: 0.1, "the press was counted twice")
    }
}

/// A page with an action behind More on its window's bar and on the bar at its foot, its application giving the
/// bar's actions one look at the top and another at the bottom.
private struct EdgeLookPage: View {
    @Environment(\.application) private var application

    var body: some View {
        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            Text("Root").pageTitle("Root")
                .toolbar { Button("Top later") {}.placement(at: .overflow) }
                .toolbar(.bottom) { Button("Foot later") {}.placement(at: .overflow) }
        } destination: { _ in Text("Pushed") }
        .onCreated {
            application.styles = StyleSheet {
                Style<Button>(.toolbarButton).background(.green)
                Style<Button>(.toolbarButton(.bottom)).background(.red)
            }
        }
    }
}
