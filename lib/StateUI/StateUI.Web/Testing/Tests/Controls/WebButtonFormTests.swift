// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The page's element a button is, by whether it holds an address, and the look it wears, by its form.
/// Design: docs/design/platforms/web/controls.md#a-link
@MainActor
final class WebButtonFormTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// The element's tag, its `href`, the look it wears and the role it says, `-` for none.
    private func shape(of view: WebButtonView) throws -> String? {
        try WebBrowser.evaluate("""
            [e.tagName.toLowerCase(), e.getAttribute('href') ?? '-',
             e.classList.contains('stateui-link') ? 'link' : 'button', e.getAttribute('role') ?? '-',
             e.getAttribute('aria-disabled') ?? '-'].join(' ')
            """, on: view.node)
    }

    /// A BUTTON HOLDING AN ADDRESS IS THE PAGE'S `<a href>` IN EITHER FORM, and one holding none the browser's
    /// `<button>`; the form says the look alone, and a link's form with no address says it is a link.
    func testAnAddressMakesTheAnchorAndTheFormTheLook() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            VStack {
                Link("Docs", address: "https://example.com/docs")
                Link("Source", address: "https://example.com/source").kind(.button)
                Button("Again") {}.kind(.link)
                Button("Save") {}
            }
        }
        for _ in 0..<5 { host.step() }
        let views = host.views(WebButtonView.self)

        XCTAssertEqual(try views.map(shape), [
            "a https://example.com/docs link - -",
            "a https://example.com/source button - -",
            "button - link link -",
            "button - button - -",
        ])
    }

    /// A LINK THAT CANNOT OPEN HOLDS NO ADDRESS: one that cannot be chosen says so and gives the browser nothing to
    /// follow, in either form, and takes its address again once it can; an address the page may not open is never
    /// the element's.
    func testALinkThatCannotOpenHoldsNoAddress() throws {
        WebRuntime.shared?.finish()
        let enabled = State(wrappedValue: false)
        let host = WebRuntime.running {
            VStack {
                Link("Docs", address: "https://example.com/docs").isEnabled(enabled.wrappedValue)
                Link("Source", address: "https://example.com/source").kind(.button).isEnabled(enabled.wrappedValue)
                Link("Script", address: "javascript:alert(1)")
            }
        }
        for _ in 0..<5 { host.step() }
        let views = host.views(WebButtonView.self)

        XCTAssertEqual(try views.map(shape), ["a - link - true", "a - button - true", "a - link - -"])

        enabled.wrappedValue = true
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try views.map(shape), [
            "a https://example.com/docs link - -",
            "a https://example.com/source button - -",
            "a - link - -",
        ])
    }

    /// A LINK WHOSE ADDRESS OPENS NOTHING GIVES THE BROWSER NOTHING TO FOLLOW: one naming no scheme - an empty one, one
    /// with spaces before its scheme - opens nothing as it is chosen (`HostAddress`), and holds no `href` either.
    func testALinkOpeningNothingHoldsNoAddress() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            VStack {
                Link("Padded", address: "  https://example.com/docs")
                Link("Empty", address: "")
                Link("Docs", address: "https://example.com/docs")
            }
        }
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try host.views(WebButtonView.self).map(shape), [
            "a - link - -", "a - link - -", "a https://example.com/docs link - -",
        ])
    }

    /// A LINK WHOSE ADDRESS A STATE HOLDS IS THE PAGE'S `<a>` TOO, its `href` following each write of the state.
    func testALinkFollowsTheAddressItsStateHolds() throws {
        WebRuntime.shared?.finish()
        let page = State(wrappedValue: "https://example.com/one")
        let host = WebRuntime.running {
            VStack {
                Link("Page", address: page.projectedValue)
            }
        }
        for _ in 0..<5 { host.step() }
        let link = try XCTUnwrap(host.views(WebButtonView.self).first)
        XCTAssertEqual(try shape(of: link), "a https://example.com/one link - -")

        page.wrappedValue = "https://example.com/two"
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try shape(of: link), "a https://example.com/two link - -")
    }

    /// A LINK STANDING AS A BUTTON WEARS A BUTTON'S BOX: the browser computes for the `<a>` the ground, the outline,
    /// the corners, the room, the words and the size it computes for the `<button>` beside it.
    func testALinkStandingAsAButtonWearsAButtonsBox() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            VStack {
                Link("Source", address: "https://example.com/source").kind(.button)
                Button("Source") {}
            }
            .horizontalAlignment(.start)
        }
        for _ in 0..<5 { host.step() }
        let views = host.views(WebButtonView.self)
        XCTAssertEqual(views.count, 2)
        let box = """
            (() => { const s = getComputedStyle(e); const r = e.getBoundingClientRect();
              return [s.backgroundColor, s.borderTopWidth, s.borderTopStyle, s.borderTopColor, s.borderTopLeftRadius,
                      s.paddingTop, s.paddingLeft, s.color, s.fontSize, s.fontWeight, s.textDecorationLine,
                      Math.round(r.width), Math.round(r.height)].join(' | '); })()
            """
        let boxes = try views.map { try WebBrowser.evaluate(box, on: $0.node) }
        XCTAssertEqual(boxes.first, boxes.last, "the anchor beside the button")
        XCTAssertNotNil(boxes.first ?? nil, "the box read")
    }
}
