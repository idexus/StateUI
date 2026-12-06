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
        // The role and name the tree holds of a view's element; nothing where it leaves the element out.
        let met = { (view: WebDOMView) throws -> String in
            try WebBrowser.run("e.dataset.stateuiAsked = ''", on: view.node)
            defer { try? WebBrowser.run("delete e.dataset.stateuiAsked", on: view.node) }
            return WebBrowser.ask([("accessible", .words("[data-stateui-asked]"))]) ?? "nothing selected"
        }
        let pictures = host.views(WebImageView.self)
        XCTAssertEqual(pictures.count, 4)

        XCTAssertEqual(try pictures.map(met), ["", "image Share", "", ""])
        XCTAssertEqual(try host.views(WebTextView.self).map(met), ["", ""], "a heading and a hint left out alike")
    }

    /// Tells the screen reader words made here, which go as the function returns.
    private func tell(_ count: Int) {
        WebRelay.announce(String(repeating: "Saved ", count: count) + "\(count)")
    }
}
