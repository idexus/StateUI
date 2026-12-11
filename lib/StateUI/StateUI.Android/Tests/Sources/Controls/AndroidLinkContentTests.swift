// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIAndroid
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAndroid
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

/// A link holding content stands it over the link inside its padding, and a touch on it reaches the link.
/// Design: docs/design/platforms/android/controls.md#a-controls-content
final class AndroidLinkContentTests: XCTestCase {
    static var allTests: [(String, (AndroidLinkContentTests) -> () throws -> Void)] {
        [
            ("testALinkStandsItsContentAndTakesTheTouch", testALinkStandsItsContentAndTakesTheTouch),
            ("testATouchOnADisabledLinksContentOpensNothing", testATouchOnADisabledLinksContentOpensNothing),
        ]
    }

    /// A LINK STANDS ITS CONTENT INSIDE ITS PADDING, writing no words of its own; a finger on the content presses the
    /// link under it, and its click opens it once.
    func testALinkStandsItsContentAndTakesTheTouch() throws {
        try onMainActor {
            let heard = Heard()
            let host = AndroidRuntime.running(reducesMotion: true) { DocumentationPage(heard: heard) }
            host.layOut()
            let link = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let holder = try XCTUnwrap(link.contentHolder)
            let content = try XCTUnwrap(host.views(AndroidStackView.self).last)

            XCTAssertEqual(Java.callInt(link.reference, TestJava.getTextLength), 0, "no words of its own")
            XCTAssertEqual(content.frame.x, Java.callInt(link.reference, JavaAPI.getPaddingLeft), accuracy: 1)
            let (x, y) = (Float(content.frame.x + content.frame.width / 2), Float(content.frame.y + content.frame.height / 2))
            holder.touch(0, x: x, y: y)
            XCTAssertTrue(Java.callBool(link.reference, TestJava.isPressed), "the finger on the content presses it")
            holder.touch(1, x: x, y: y, at: 50)
            _ = Java.callBool(link.reference, JavaAPI.performClick)
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["opened"])
        }
    }

    /// A TOUCH ON A DISABLED LINK'S CONTENT OPENS NOTHING: the finger reaches the link under it, which a disabled link
    /// does not stand pressed, and nothing opens once it lifts.
    func testATouchOnADisabledLinksContentOpensNothing() throws {
        try onMainActor {
            let heard = Heard()
            let host = AndroidRuntime.running(reducesMotion: true) { DocumentationPage(heard: heard, enabled: false) }
            host.layOut()
            let link = try XCTUnwrap(host.views(AndroidButtonView.self).first)
            let holder = try XCTUnwrap(link.contentHolder)
            let content = try XCTUnwrap(host.views(AndroidStackView.self).last)
            let (x, y) = (Float(content.frame.x + content.frame.width / 2), Float(content.frame.y + content.frame.height / 2))
            holder.touch(0, x: x, y: y)
            XCTAssertFalse(Java.callBool(link.reference, TestJava.isPressed), "a disabled link is not pressed")
            holder.touch(1, x: x, y: y, at: 50)
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, [], "opened not, its handler unrun")
        }
    }
}
