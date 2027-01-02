// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import StateUIConformance
import XCTest

/// A view's own size as the browser fits it in a proposal of both sides: a height offered reaches the browser.
@MainActor
final class WebRelayFittingTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testFittingLeavesBothAxesAloneWhileTheBrowserBounces() throws {
        let host = WebRuntime.running {
            VStack { ScrollView { Rectangle().height(400) }.height(100) }.id("stack")
        }
        defer { host.finish() }
        let stack = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("stack"))?.native as? WebElement)?.view?.node)
        let scroller = try XCTUnwrap(host.views(WebScrollView.self).first).node
        // Model the transient offsets Safari reports beyond either end. Even a write to the other axis ends the bounce.
        try WebBrowser.run("""
            e.writes = [];
            Object.defineProperties(e, {
                scrollLeft: { get: () => 0, set: () => e.writes.push("left") },
                scrollTop: { get: () => e.bounce, set: () => e.writes.push("top") }
            });
            """, on: scroller)
        for top in [-18, 318] {
            try WebBrowser.run("e.bounce = \(top); e.writes = []", on: scroller)
            _ = WebRelay.fitting(stack, width: 200, height: 100)
            _ = WebRelay.fitting(scroller, width: 200, height: 100)
            XCTAssertEqual(try WebBrowser.number("e.writes.length", on: scroller), 0, "offset \(top)")
        }
    }

    func testFittingRestoresAnOffsetLostWhenTheViewportExpands() throws {
        let host = WebRuntime.running {
            ScrollView { Rectangle().height(400) }.height(100)
        }
        defer { host.finish() }
        let scroller = try XCTUnwrap(host.views(WebScrollView.self).first).node
        try WebBrowser.run("e.scrollTop = 90", on: scroller)
        XCTAssertEqual(try WebBrowser.number("e.scrollTop", on: scroller), 90)
        XCTAssertEqual(WebRelay.fitting(scroller, width: 200).height, 400, accuracy: 0.5)
        XCTAssertEqual(try WebBrowser.number("e.scrollTop", on: scroller), 90)
    }

    /// A VIEW FITTED AT ONE WIDTH AND TWO HEIGHTS ANSWERS EACH: all its content takes, unbounded; the height offered,
    /// where less - a layout holding a tall box, as an inset's layer is measured.
    func testAViewFittedAtTwoHeightsAnswersEach() throws {
        let host = WebRuntime.running {
            VStack { Rectangle().width(80).height(300).id("tall") }.id("stack")
        }
        let node = { (id: String) in
            (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node
        }
        host.settle { node("stack") != nil }
        let stack = try XCTUnwrap(node("stack"))
        XCTAssertEqual(WebRelay.fitting(stack, width: 200).height, 300, accuracy: 0.5, "all its content takes")
        XCTAssertEqual(WebRelay.fitting(stack, width: 200, height: 100).height, 100, accuracy: 0.5, "the height offered")
    }

    /// A VIEW AT A PLACE OF ITS OWN IS AS TALL AS ITS CONTENT, not as what holds it, its lower edge said or not: a foot
    /// under a page is read so.
    func testAViewAtAPlaceOfItsOwnIsAsTallAsItsContent() throws {
        let host = WebRuntime.running {
            ZStack { VStack { Rectangle().width(80).height(30) }.id("foot") }.height(500)
        }
        let foot = { (host.runtime.tree.root?.first(id: .named("foot"))?.native as? WebElement)?.view?.node }
        host.settle { foot() != nil }
        let node = try XCTUnwrap(foot())
        WebRelay.setStyle(node, "position", "absolute")
        WebRelay.setStyle(node, "top", "56px")
        for lower in ["auto", "0px"] {
            WebRelay.setStyle(node, "bottom", lower)
            XCTAssertEqual(WebRelay.fitting(node, width: 200).height, 30, accuracy: 0.5, "its lower edge \(lower)")
        }
    }
}
