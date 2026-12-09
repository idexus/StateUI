// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A row of an account: its words, its detail on demand.
private struct AccountPage: View {
    let detail: State<Bool>
    let holds: State<Bool>
    let padded: Bool

    var body: some View {
        VStack {
            if holds.wrappedValue {
                Button("My account") {}.id("row").padding(padded ? 10 : 4).content {
                    VStack {
                        Text("My account")
                        if detail.wrappedValue { Text("Manage your profile") }
                    }
                }
            } else {
                Button("My account") {}.id("row")
            }
        }
        .horizontalAlignment(.start)
    }
}

/// A row choosing a sorting: a menu's button, or a button with a tap of its own and the menu apart.
private struct SortPage: View {
    let splits: Bool

    var body: some View {
        VStack {
            if splits {
                Button("Sort") {}.id("row").width(240).menu { Button("By name") {} }.content { self.parts }
            } else {
                Menu("Sort") { Button("By name") {} }.id("row").width(240).content { self.parts }
            }
        }
        .horizontalAlignment(.start)
    }

    private var parts: Stack {
        HStack {
            Text("Sort")
            Spacer()
            Text("By name")
        }
    }
}

/// A button holding content stands it inside its padding in place of its words, is as large as it asks, and takes
/// the hand on it as its own.
/// Design: docs/design/platforms/uikit/controls.md#a-buttons-content
@MainActor
final class UIKitButtonContentTests: XCTestCase {
    private func running(
        detail: Bool = false, holds: Bool = true, padded: Bool = false
    ) -> (host: UIKitRuntime, detail: State<Bool>, holds: State<Bool>) {
        let (detail, holds) = (State(wrappedValue: detail), State(wrappedValue: holds))
        return (UIKitRuntime.running { AccountPage(detail: detail, holds: holds, padded: padded) }, detail, holds)
    }

    /// THE CONTENT STANDS IN THE BUTTON IN PLACE OF ITS WORDS, which name it to VoiceOver still.
    func testTheContentStandsInTheButtonInPlaceOfItsWords() throws {
        let (host, _, _) = running()
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let words = try XCTUnwrap(host.views(UIKitTextView.self).first)

        XCTAssertTrue(words.isDescendant(of: button), "the content's words stand inside the button")
        XCTAssertFalse(button.showsWordsForTesting, "the button draws no words of its own")
        XCTAssertNil(button.configuration?.image)
        XCTAssertEqual(button.accessibilityLabel, "My account")
        XCTAssertTrue(button.bounds.contains(button.convert(words.bounds, from: words)), "inside its bounds")
    }

    /// THE BUTTON IS AS LARGE AS ITS CONTENT AND ITS PADDING ASK, and taller as its content grows.
    func testTheButtonIsAsLargeAsItsContentAndItsPaddingAsk() throws {
        let (host, detail, _) = running()
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let layout = try XCTUnwrap(button.contentLayout)
        let content = layout.measuredSize(width: nil)

        XCTAssertEqual(button.frame.width, content.width + 8, accuracy: 1, "its content and four points a side")
        XCTAssertEqual(button.frame.height, content.height + 8, accuracy: 1)
        XCTAssertEqual(layout.frame.minX, 4, accuracy: 1, "the content inside the padding")

        let short = button.frame.height
        detail.wrappedValue = true
        host.runtime.pump.turn()
        host.layOut()
        XCTAssertGreaterThan(button.frame.height, short + 8, "a second line of content: a taller button")

        let (padded, _, _) = running(padded: true)
        defer { padded.finish() }
        let roomy = try XCTUnwrap(padded.views(UIKitButtonView.self).first)
        XCTAssertEqual(roomy.frame.width, content.width + 20, accuracy: 1, "ten points a side")
    }

    /// THE HAND ON THE CONTENT IS THE BUTTON'S: UIKit's own hit test answers the button.
    func testTheHandOnTheContentIsTheButtons() throws {
        let (host, _, _) = running()
        defer { host.finish() }
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let words = try XCTUnwrap(host.views(UIKitTextView.self).first)
        let onWords = button.convert(CGPoint(x: words.bounds.midX, y: words.bounds.midY), from: words)

        XCTAssertTrue(button.hitTest(onWords, with: nil) === button)
    }

    /// CONTENT GOING MAKES A BUTTON OF WORDS, another one.
    func testContentGoingMakesAButtonOfWords() throws {
        let (host, _, holds) = running()
        defer { host.finish() }
        let made = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        XCTAssertNotNil(made.contentLayout)

        holds.wrappedValue = false
        host.runtime.pump.turn()
        host.layOut()
        let plain = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        XCTAssertFalse(plain === made, "made anew")
        XCTAssertNil(plain.contentLayout)
        XCTAssertTrue(plain.showsWordsForTesting)
    }
    /// A MENU'S MARK AND A SPLIT'S ARROW STAND AT THE BUTTON'S FAR EDGE, ITS CONTENT CLEAR OF THEM: the content
    /// takes the rest of the button's inside, and the menu stays the button's own.
    func testAMenusMarkAndASplitsArrowStandClearOfTheContent() throws {
        for splits in [false, true] {
            let host = UIKitRuntime.running { SortPage(splits: splits) }
            defer { host.finish() }
            host.layOut()
            let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
            let layout = try XCTUnwrap(button.contentLayout)
            let arrow = try XCTUnwrap(button.subviews.compactMap { $0 as? UIButton }.first, "the arrow (splits: \(splits))")

            XCTAssertEqual(button.frame.width, 240, accuracy: 1)
            XCTAssertEqual(button.showsMenuMark, !splits)
            XCTAssertNotNil(button.offeredMenu, "its menu its own")
            XCTAssertLessThanOrEqual(layout.frame.maxX, arrow.frame.minX + 0.5, "the content clear of the arrow (splits: \(splits))")
            XCTAssertLessThanOrEqual(arrow.frame.maxX, button.bounds.maxX + 0.5, "the arrow inside the button")
            XCTAssertGreaterThan(layout.frame.width, 150, "the content across the button's inside")
        }
    }
}
