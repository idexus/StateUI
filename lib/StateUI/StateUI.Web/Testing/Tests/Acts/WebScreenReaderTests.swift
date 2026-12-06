// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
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
                Image(.platform(.home)).accessibilityPresence(.hidden)
                Image(.platform(.share)).accessibilityLabel("Share")
                Image(.platform(.home))
                Image(.platform(.share)).accessibilityLabel("Share").accessibilityPresence(.hidden)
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
        let buttons = host.views(WebButtonView.self)
        XCTAssertEqual(try buttons.map(met), ["button Save", ""])

        let controls: [WebDOMView] = [buttons[1]] + host.views(WebToggleView.self) + host.views(WebTextInputView.self)
            + host.views(WebSliderView.self) + host.views(WebProgressBarView.self) + host.views(WebLinkView.self)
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
}
