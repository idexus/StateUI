// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// What the screen reader is told, as the page's live region says it, and what it meets, as the browser's
/// accessibility tree holds it. The browser says both, so the suite runs it in one (the stateui tool's
/// `WebSuite.inBrowser`).
@MainActor
final class WebScreenReaderTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// The words told are the words asked, though made as the program runs and gone from its memory before the region
    /// says them: short words, which a string holds in itself, and longer ones, which it holds apart.
    func testTheWordsToldAreTheWordsAsked() throws {
        for count in [1, 6] {
            tell(count)
            // The program goes on, writing over the memory the words stood in.
            let written = (0..<64).map { String(repeating: "X", count: $0 % 30 + 1) + "\($0)" }
            XCTAssertEqual(written.count, 64)
            var said = ""
            for _ in 0..<30 {
                guard said.isEmpty else { break }
                WebBrowser.pause()
                said = try WebBrowser.evaluate("document.getElementById('stateui-announcer').textContent", on: 0) ?? ""
            }
            XCTAssertEqual(said, String(repeating: "Saved ", count: count) + "\(count)")
        }
    }

    /// WHAT THE SCREEN READER MEETS, as the browser's accessibility tree holds it: a picture the author names, as an
    /// image by those words; one left to the platform, by none; an element left out, by none - though it has words,
    /// a hint or a heading's level of its own.
    func testAnElementLeftOutIsMetByNone() throws {
        let host = WebRuntime.running {
            VStack {
                Image(.home).accessibilityPresence(.hidden)
                Image(.share).accessibilityLabel("Share")
                Image(.home)
                Image(.share).accessibilityLabel("Share").accessibilityPresence(.hidden)
                Text("Title").accessibilityHeading(.h2).accessibilityPresence(.hidden)
                Text("Saved").accessibilityHint("Saves the draft").accessibilityPresence(.hidden)
            }
        }
        for _ in 0..<5 { host.step() }
        let pictures = host.views(WebImageView.self)
        XCTAssertEqual(pictures.count, 4)

        XCTAssertEqual(try pictures.map(met), ["", "image Share", "", ""])
        XCTAssertEqual(try host.views(WebTextView.self).map(met), ["", ""], "a heading and a hint left out alike")
    }

    /// A CONTROL LEFT OUT IS MET BY NONE: a control of the browser's own takes focus and a role of itself, so the
    /// browser meets it whatever role the page gives it; one left out - alone or with what it holds - is met by none,
    /// its own element and the one naming it alike, and one met as it stands by its words. A view saying a state of
    /// its own - a spinner busy - is left out whole too; a list left out alone stays out as its entries change.
    func testAControlLeftOutIsMetByNone() throws {
        let (entries, listed) = (State(wrappedValue: ["One", "Two"]), State(wrappedValue: true))
        let host = WebRuntime.running {
            VStack {
                Button("Save") {}
                Button("Hidden") {}.accessibilityPresence(.hidden)
                Toggle("Wi-Fi", isOn: true).accessibilityPresence(.hidden)
                TextField("Name").accessibilityPresence(.hidden)
                Slider(0.5).accessibilityPresence(.hidden)
                ProgressBar(0.5).accessibilityPresence(.hidden)
                Link("Docs", address: "https://example.com").accessibilityPresence(.hiddenWithContents)
                Spinner(true).accessibilityPresence(.hidden)
                ItemsView(entries.wrappedValue, id: \.self) { Text($0) }.accessibilityLabel("Entries")
                    .accessibilityPresence(listed.wrappedValue ? .element : .hidden).height(80)
            }
        }
        for _ in 0..<5 { host.step() }
        // The button met, the one left out, and the link, a button in a link's form, left out with what it holds.
        let buttons = host.views(WebButtonView.self)
        XCTAssertEqual(try buttons.map(met), ["button Save", "", ""])

        let controls: [WebDOMView] = [buttons[1]] + host.views(WebToggleView.self) + host.views(WebTextInputView.self)
            + host.views(WebSliderView.self) + host.views(WebProgressBarView.self) + [buttons[2]]
            + host.views(WebSpinnerView.self)
        XCTAssertEqual(controls.count, 7)
        for control in controls {
            XCTAssertEqual(try met(control), "", "\(type(of: control))")
            XCTAssertEqual(try met(control.named), "", "\(type(of: control)) by the element naming it")
        }
        // A list left out alone once it is shown, and after its entries change.
        let list = try XCTUnwrap(host.views(WebItemsView.self).first)
        XCTAssertEqual(try met(list), "list Entries", "a list met")
        listed.wrappedValue = false
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try met(list), "", "a list left out")
        entries.wrappedValue = ["One", "Two", "Three"]
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try met(list), "", "a list left out, its entries changed")
        XCTAssertTrue(try WebBrowser.truth("!e.hasAttribute('tabindex')", on: list.node))
        listed.wrappedValue = true
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try met(list), "list Entries")
        XCTAssertTrue(try WebBrowser.truth("e.tabIndex === 0", on: list.node))
    }

    func testAListLeftOutLosesItsActiveOptionButKeepsItsContents() throws {
        let selected = State<Int?>(wrappedValue: 1)
        let presence = State(wrappedValue: AccessibilityPresence.element)
        let host = WebRuntime.running {
            ItemsView(0..<40) { Button("Item \($0)") {} }.selection(selected.projectedValue)
                .height(180).accessibilityPresence(presence.wrappedValue)
        }
        defer { host.finish() }
        let list = try XCTUnwrap(host.views(WebItemsView.self).first)
        let active = "e.getAttribute('aria-activedescendant')"
        host.settle { (try? WebBrowser.truth("!!e.querySelector('[aria-selected=true]')?.firstChild", on: list.node)) == true }
        let original = try XCTUnwrap(WebBrowser.evaluate(active, on: list.node))
        XCTAssertFalse(original.isEmpty)
        for value in [AccessibilityPresence.hidden, .hiddenWithContents] {
            presence.wrappedValue = value
            for _ in 0..<4 { host.step() }
            let role = try met(list)
            XCTAssertTrue(role.isEmpty || (value == .hidden && role == "generic"), role)
            XCTAssertTrue(try WebBrowser.truth("!e.hasAttribute('tabindex') && !e.hasAttribute('aria-activedescendant')", on: list.node))
            let button = WebBrowser.ask([("accessible", .words(".stateui-item[aria-selected=true] button"))])
            XCTAssertEqual(button, value == .hidden ? "button Item 1" : "")
        }
        presence.wrappedValue = .element
        for _ in 0..<4 { host.step() }
        XCTAssertEqual(try WebBrowser.evaluate(active, on: list.node), original)
    }

    /// A SCREEN READER REACHES A SPLIT'S MENU BY ITS ARROW: a split is two buttons side by side, as a platform's split
    /// is met - the button by its words alone, and its arrow a button of its own, in no other, named by the platform's
    /// word for more: the keyboard reaches it, and Enter on it opens the split's menu. Asked for a menu, the button
    /// opens its context menu where it holds one, else the split's. A role the author gives it leaves both met.
    func testAScreenReaderReachesASplitsMenuByItsArrow() throws {
        let host = WebRuntime.running {
            VStack {
                Button("Save") {}.menu { Button("As PDF") {} }.contextMenu { Button("Copy") {} }
                Button("Share") {}.menu { Button("Mail") {} }.accessibilityRole(.button)
            }
        }
        for _ in 0..<5 { host.step() }
        let buttons = host.views(WebButtonView.self)
        let more = CoreLink().chromeWords.more
        let arrow = "e.querySelector('.stateui-split-arrow')"
        // The entries of the menu open now; nothing where none is.
        let shown = {
            try WebBrowser.evaluate(
                "[...document.querySelectorAll('.stateui-menu:popover-open > button')].map((b) => b.textContent).join(',')",
                on: 0) ?? ""
        }
        let closed = {
            WebBrowser.ask([("key", .words("Escape"))])
            for _ in 0..<3 { host.step() }
        }
        for (button, words) in zip(buttons, ["Save", "Share"]) {
            XCTAssertEqual(try met(button.named), "button \(words)", "\(words), by its words alone")
            try WebBrowser.run("\(arrow).dataset.stateuiAsked = ''", on: button.node)
            let arrowMet = WebBrowser.ask([("accessible", .words("[data-stateui-asked]"))]) ?? "nothing"
            try WebBrowser.run("delete \(arrow).dataset.stateuiAsked", on: button.node)
            XCTAssertEqual(arrowMet, "button \(more)", "\(words)'s arrow, by the platform's word")
            XCTAssertEqual(try WebBrowser.evaluate("\(arrow).tagName", on: button.node), "BUTTON", "a button of its own")
            XCTAssertFalse(try WebBrowser.truth("!!\(arrow).parentElement.closest('button')", on: button.node), "in no other")
        }

        try WebBrowser.run("e.focus()", on: buttons[0].named.node)
        WebBrowser.ask([("key", .words("Tab"))])
        for _ in 0..<3 { host.step() }
        XCTAssertTrue(try WebBrowser.truth("document.activeElement === \(arrow)", on: buttons[0].node), "the keyboard reaches it")
        WebBrowser.ask([("key", .words("Enter"))])
        for _ in 0..<3 { host.step() }
        let opened = try shown()
        XCTAssertTrue(opened.contains("As PDF"), "Enter opens the split's menu: \(opened)")
        closed()

        for (button, entry) in zip(buttons, ["Copy", "Mail"]) {
            try WebBrowser.run("e.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true }))",
                               on: button.named.node)
            for _ in 0..<3 { host.step() }
            let asked = try shown()
            XCTAssertTrue(asked.contains(entry), "asked for a menu, \(entry)'s: \(asked)")
            closed()
        }
    }

    /// A menu's marks - a setting's check, a picker's selected row - are drawn and never said: the reader meets each
    /// entry by its words alone, and hears its state from `aria-checked`.
    func testACheckedEntrysMarkIsDrawnAndNotSaid() throws {
        WebRuntime.shared?.finish()
        let ruler = State(wrappedValue: true)
        let size = State(wrappedValue: "M")
        let host = WebRuntime.running {
            VStack {
                Text("Weekly notes").padding(20).contextMenu {
                    Toggle("Ruler", isOn: ruler.projectedValue)
                    Picker(["S", "M"], selection: size.projectedValue)
                }
            }
        }
        host.step()
        askForMarkedMenu(host, on: "Weekly notes")

        XCTAssertEqual(names(of: "[role=menuitemcheckbox]"), ["Ruler"], "a setting met by its words")
        XCTAssertEqual(names(of: "[role=menuitemradio]"), ["S", "M"], "each row met by its words")
        XCTAssertEqual(marks(of: "[aria-checked=true]"), [true, true], "and the checked ones drawn with their mark")
        host.finish()
    }

    /// The name the browser's accessibility tree gives each entry of the open menu that `selector` selects.
    private func names(of selector: String) -> [String] {
        let count = Int((try? WebBrowser.evaluate(
            "String(document.querySelectorAll('.stateui-menu:popover-open \(selector)').length)", on: 0)) ?? "0") ?? 0
        return (0..<count).map { index in
            try? WebBrowser.run(
                "document.querySelectorAll('.stateui-menu:popover-open \(selector)')[\(index)].dataset.stateuiAsked = ''",
                on: 0)
            defer { try? WebBrowser.run("delete document.querySelector('[data-stateui-asked]').dataset.stateuiAsked", on: 0) }
            let met = WebBrowser.ask([("accessible", .words("[data-stateui-asked]"))]) ?? ""
            return met.split(separator: " ", maxSplits: 1).dropFirst().first.map(String.init) ?? ""
        }
    }

    /// Whether each entry of the open menu that `selector` selects draws a mark before its words.
    private func marks(of selector: String) -> [Bool] {
        let read = try? WebBrowser.evaluate("""
            [...document.querySelectorAll('.stateui-menu:popover-open \(selector)')]
              .map((e) => !['none', 'normal', '""'].includes(getComputedStyle(e, '::before').content)).join(',')
            """, on: 0)
        return (read ?? "").split(separator: ",").map { $0 == "true" }
    }

    /// Whether a menu stands open on the page.
    private var markedMenuShows: Bool {
        (try? WebBrowser.truth("document.querySelector('.stateui-menu:popover-open') !== null", on: 0)) ?? false
    }

    /// The browser's own asking for a menu on the innermost element worded `words` - the other mouse button - then
    /// the page stepped until a menu stands, a few seconds at most.
    private func askForMarkedMenu(_ host: WebRuntime, on words: String) {
        try? WebBrowser.run("""
            const target = [...document.querySelectorAll('*')].reverse()
              .find((e) => e.textContent.trim() === '\(words)' && e.getBoundingClientRect().width > 0);
            const r = target.getBoundingClientRect();
            target.dispatchEvent(new MouseEvent('contextmenu', {
              bubbles: true, cancelable: true, button: 2, clientX: r.x + r.width / 2, clientY: r.y + r.height / 2 }));
            """, on: 0)
        for _ in 0..<20 {
            guard !markedMenuShows else { break }
            host.step()
            WebBrowser.pause()
        }
    }

    /// The role and name the browser's accessibility tree holds of `view`'s element; nothing where it leaves the
    /// element out.
    private func met(_ view: WebDOMView) throws -> String {
        try WebBrowser.run("e.dataset.stateuiAsked = ''", on: view.node)
        defer { try? WebBrowser.run("delete e.dataset.stateuiAsked", on: view.node) }
        return WebBrowser.ask([("accessible", .words("[data-stateui-asked]"))]) ?? "nothing selected"
    }

    /// Tells the screen reader words made here, which go as the function returns.
    private func tell(_ count: Int) {
        WebRelay.announce(String(repeating: "Saved ", count: count) + "\(count)")
    }

    func testNamingAChoiceGroupKeepsItsRole() throws {
        let selected = State(wrappedValue: "Home")
        let host = WebRuntime.running {
            VStack {
                ForEach([PickerKind.tabBar, .segmented, .radio]) { kind in
                    Picker(["Home", "Search"], selection: selected.projectedValue) {
                        Label($0, icon: .home)
                    }
                    .kind(kind)
                    .shows(.iconOnly)
                    .accessibilityLabel("Shelf")
                }
                Toolbar { Button("Save") {} }
                    .accessibilityLabel("Editing")
            }
        }
        defer { host.finish() }

        let groups = host.views(WebChoiceGroupView.self)
        XCTAssertEqual(groups.count, 3)
        for group in groups {
            XCTAssertEqual(try WebBrowser.evaluate(
                "e.getAttribute('role')", on: group.node), "radiogroup",
                "naming a picker removed its group")
            XCTAssertEqual(try WebBrowser.evaluate(
                "e.getAttribute('aria-label')", on: group.node), "Shelf")
        }
        let toolbar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        XCTAssertEqual(try WebBrowser.evaluate(
            "e.getAttribute('role')", on: toolbar.node), "toolbar")
    }
}
