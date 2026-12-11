// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// What the link's handlers heard, in order.
private final class Heard: @unchecked Sendable {
    var values: [String] = []
}

/// A link holding content: its words and its address.
private struct DocumentationPage: View {
    let heard: Heard
    var enabled = true

    var body: some View {
        VStack {
            Link("Documentation", address: "https://example.com/docs").onClicked { heard.values.append("opened") }
                .isEnabled(enabled).content {
                    VStack {
                        Text("Documentation")
                        Text("example.com")
                    }
                }
        }
        .horizontalAlignment(.start)
    }
}

/// A link holding content stands it inside its `<a>`, deaf to the pointer, so a click there is the link's.
/// Design: docs/design/host/tree.md#a-controls-content
@MainActor
final class WebLinkContentTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A LINK STANDS ITS CONTENT IN PLACE OF ITS WORDS, which name it, and the browser hands a click on it to the
    /// link, which opens once.
    func testALinkStandsItsContentAndTakesTheClick() throws {
        WebRuntime.shared?.finish()
        let heard = Heard()
        let host = WebRuntime.running { DocumentationPage(heard: heard) }
        for _ in 0..<5 { host.step() }
        let link = try XCTUnwrap(host.views(WebButtonView.self).first)
        let layout = try XCTUnwrap(link.contentLayout)

        XCTAssertEqual(try WebBrowser.evaluate("e.getAttribute('aria-label') ?? ''", on: link.node), "Documentation")
        XCTAssertEqual(try WebBrowser.evaluate("""
            (() => { const r = e.getBoundingClientRect();
              const h = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
              return h ? h.tagName.toLowerCase() : 'none'; })()
            """, on: layout.node), "a", "the hand on its content is the link's")
        _ = try WebBrowser.evaluate("(() => { e.click(); return ''; })()", on: link.node)
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(heard.values, ["opened"])
    }

    /// A CLICK ON A DISABLED LINK'S CONTENT OPENS NOTHING, wherever the browser hands it.
    func testAClickOnADisabledLinksContentOpensNothing() throws {
        WebRuntime.shared?.finish()
        let heard = Heard()
        let host = WebRuntime.running { DocumentationPage(heard: heard, enabled: false) }
        for _ in 0..<5 { host.step() }
        let layout = try XCTUnwrap(host.views(WebButtonView.self).first?.contentLayout)
        _ = try WebBrowser.evaluate("""
            (() => { const r = e.getBoundingClientRect();
              const h = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
              if (h) h.click(); return ''; })()
            """, on: layout.node)
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(heard.values, [], "a disabled link opens not")
    }
}
