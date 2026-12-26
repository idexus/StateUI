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
