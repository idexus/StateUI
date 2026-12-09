// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

/// A row of an account: its words, its detail on demand.
private struct AccountPage: View {
    let detail: State<Bool>
    let holds: State<Bool>
    let heard: Received<String>

    var body: some View {
        VStack {
            if holds.wrappedValue {
                Button("My account") { heard.values.append("clicked") }.content {
                    VStack {
                        Text("My account")
                        if detail.wrappedValue { Text("Manage your profile") }
                    }
                }
            } else {
                Button("My account") { heard.values.append("clicked") }
            }
        }
        .horizontalAlignment(.start)
    }
}

/// A button holding content stands it as its own `Content`, in place of its words, measures by it, and takes the
/// pointer on it as its own.
/// Design: docs/design/platforms/winui/controls.md#a-buttons-content
final class WinUIButtonContentTests: XCTestCase {
    /// THE CONTENT STANDS IN THE BUTTON IN PLACE OF ITS WORDS: the button is larger than its content by its own
    /// room, and grows as its content does.
    func testTheContentStandsInTheButtonAndTheButtonMeasuresByIt() throws {
        try onUIThread {
            let (detail, holds, heard) = (State(wrappedValue: false), State(wrappedValue: true), Received<String>())
            let host = WinUIRuntime.running { AccountPage(detail: detail, holds: holds, heard: heard) }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { button.frame.width > 0 }
            let content = try XCTUnwrap(host.views(WinUIStackView.self).last)
            let words = try XCTUnwrap(host.views(WinUITextView.self).first)

            XCTAssertNotNil(button.contentLayout)
            XCTAssertGreaterThan(words.frame.width, 0, "the content's words are laid out")
            XCTAssertGreaterThan(button.frame.width, content.frame.width, "the button's own room round it")
            XCTAssertGreaterThan(button.frame.height, content.frame.height)
            XCTAssertLessThan(button.frame.width, content.frame.width + 40, "and no more than its padding")

            let short = button.frame.height
            detail.wrappedValue = true
            host.settle { button.frame.height > short + 8 }
            XCTAssertGreaterThan(button.frame.height, short + 8, "a second line of content: a taller button")
        }
    }

    /// THE POINTER ON THE CONTENT IS THE BUTTON'S, and its press its action.
    func testThePointerOnTheContentIsTheButtons() throws {
        try onUIThread {
            let (detail, holds, heard) = (State(wrappedValue: false), State(wrappedValue: true), Received<String>())
            let host = WinUIRuntime.running { AccountPage(detail: detail, holds: holds, heard: heard) }
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { button.frame.width > 0 }

            XCTAssertTrue(button.hits(button.frame.width / 2, button.frame.height / 2), "over its content")
            XCTAssertTrue(button.press())
            host.settle { !heard.values.isEmpty }
            XCTAssertEqual(heard.values, ["clicked"])
        }
    }

    /// CONTENT GOING MAKES A BUTTON OF WORDS, another one.
    func testContentGoingMakesAButtonOfWords() throws {
        try onUIThread {
            let (detail, holds, heard) = (State(wrappedValue: false), State(wrappedValue: true), Received<String>())
            let host = WinUIRuntime.running { AccountPage(detail: detail, holds: holds, heard: heard) }
            let made = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            XCTAssertEqual(made.text, "", "no words of its own")

            holds.wrappedValue = false
            host.settle { host.views(WinUIButtonView.self).first?.contentLayout == nil }
            let plain = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            XCTAssertFalse(plain === made, "made anew")
            XCTAssertEqual(plain.text, "My account")
        }
    }
}
