// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A row of an account: words at its start, a mark at its end, its detail on demand.
private struct AccountPage: View {
    let detail: State<Bool>
    let holds: State<Bool>
    let padded: Bool

    var body: some View {
        VStack {
            if holds.wrappedValue {
                Button("My account") {}.id("row").padding(padded ? 10 : 0).content {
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

/// A row choosing a sorting: a menu's button, or a button with a click of its own and the menu apart.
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

/// A button holding content stands it inside its bezel in place of its words, is as large as it asks, and takes
/// the hand on it as its own.
/// Design: docs/design/platforms/appkit/views.md#a-buttons-content
@MainActor
final class AppKitButtonContentTests: XCTestCase {
    private func running(
        detail: Bool = false, holds: Bool = true, padded: Bool = false
    ) -> (host: AppKitRuntime, detail: State<Bool>, holds: State<Bool>) {
        let (detail, holds) = (State(wrappedValue: detail), State(wrappedValue: holds))
        let host = autoreleasepool { AppKitRuntime.running { AccountPage(detail: detail, holds: holds, padded: padded) } }
        return (host, detail, holds)
    }

    private func button(_ host: AppKitRuntime) throws -> AppKitButtonView {
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        button.window?.contentView?.layoutSubtreeIfNeeded()
        return button
    }

    /// THE CONTENT STANDS IN THE BUTTON IN PLACE OF ITS WORDS, which name it to assistive technology still.
    func testTheContentStandsInTheButtonInPlaceOfItsWords() throws {
        let (host, _, _) = running()
        defer { host.finish() }
        let button = try button(host)
        let words = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)

        XCTAssertTrue(words.isDescendant(of: button), "the content's words stand inside the button")
        XCTAssertEqual(button.title, "", "the button draws no words of its own")
        XCTAssertNil(button.image)
        XCTAssertEqual(button.accessibilityLabel(), "My account")
        XCTAssertTrue(button.bounds.contains(button.convert(words.bounds, from: words)), "inside its bounds")
    }

    /// THE BUTTON IS AS LARGE AS ITS CONTENT AND THE ROOM ROUND IT ASK: the bezel's own, and the tree's padding
    /// where one is stated; taller as its content grows.
    func testTheButtonIsAsLargeAsItsContentAndItsRoomAsk() throws {
        let (host, detail, _) = running()
        defer { host.finish() }
        let button = try button(host)
        let layout = try XCTUnwrap(button.contentLayout)
        let content = layout.fittingContentSize(width: nil)
        let room = AppKitButtonView.bezelRoom

        XCTAssertEqual(button.frame.width, content.width + 2 * room.width, accuracy: 1)
        XCTAssertEqual(button.frame.height, content.height + 2 * room.height, accuracy: 1)

        let short = button.frame.height
        detail.wrappedValue = true
        host.runtime.pump.turn()
        button.window?.contentView?.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(button.frame.height, short + 8, "a second line of content: a taller button")

        let (padded, _, _) = running(padded: true)
        defer { padded.finish() }
        let roomy = try self.button(padded)
        XCTAssertEqual(roomy.frame.width, content.width + 2 * room.width + 20, accuracy: 1, "the tree's padding round it")
        let inner = try XCTUnwrap(roomy.contentLayout)
        XCTAssertEqual(inner.frame.minX, 10 + room.width, accuracy: 1, "the content inside the padding")
    }

    /// A BUTTON DRAWING A BOX OF ITS OWN TAKES NO BEZEL: its content reaches its edges where the tree keeps no
    /// padding - a flat row.
    func testAFlatButtonsContentReachesItsEdges() throws {
        let host = autoreleasepool {
            AppKitRuntime.running {
                VStack {
                    Button("My account") {}.background(.transparent).lineWidth(0).padding(0).content { Text("My account") }
                }
                .horizontalAlignment(.start)
            }
        }
        defer { host.finish() }
        let button = try button(host)
        let layout = try XCTUnwrap(button.contentLayout)
        let content = layout.fittingContentSize(width: nil)

        XCTAssertFalse(button.isBordered, "no bezel under its own box")
        XCTAssertEqual(button.frame.width, content.width, accuracy: 1)
        XCTAssertEqual(button.frame.height, content.height, accuracy: 1)
        XCTAssertEqual(layout.frame.minX, 0, accuracy: 0.5)
    }

    /// THE HAND ON THE CONTENT IS THE BUTTON'S: AppKit's own hit test answers the button, whose click is its own.
    func testTheHandOnTheContentIsTheButtons() throws {
        let (host, _, _) = running()
        defer { host.finish() }
        let button = try button(host)
        let words = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
        let onWords = button.convert(NSPoint(x: words.bounds.midX, y: words.bounds.midY), from: words)

        let hit = button.hitTest(button.convert(onWords, to: button.superview))
        XCTAssertTrue(hit === button, "\(String(describing: hit))")
    }

    /// CONTENT COMING OR GOING MAKES ANOTHER BUTTON: one of words shows its words again.
    func testContentGoingMakesAButtonOfWords() throws {
        let (host, _, holds) = running()
        defer { host.finish() }
        let made = try button(host)
        XCTAssertNotNil(made.contentLayout)

        holds.wrappedValue = false
        host.runtime.pump.turn()
        let plain = try button(host)
        XCTAssertFalse(plain === made, "made anew")
        XCTAssertNil(plain.contentLayout)
        XCTAssertEqual(plain.title, "My account")
    }

    // MARK: - A button holding a menu

    private func sorting(splits: Bool) throws -> (host: AppKitRuntime, button: AppKitButtonView, layout: NSView) {
        let host = autoreleasepool { AppKitRuntime.running { SortPage(splits: splits) } }
        let button = try button(host)
        return (host, button, try XCTUnwrap(button.contentLayout))
    }

    /// A MENU'S BUTTON STANDS ITS MARK AFTER ITS CONTENT, at its far edge: the content keeps clear of it, and the
    /// mark stands over none of it.
    func testAMenusMarkStandsAfterItsContentAtTheFarEdge() throws {
        let (host, button, layout) = try sorting(splits: false)
        defer { host.finish() }
        let mark = try XCTUnwrap(button.subviews.first { $0 is NSImageView }, "the mark saying its click opens a menu")
        let end = try XCTUnwrap(host.nativeViews(AppKitTextView.self).last)

        XCTAssertTrue(button.showsMenuMark)
        XCTAssertEqual(button.frame.width, 240, accuracy: 1)
        XCTAssertGreaterThanOrEqual(mark.frame.minX, layout.frame.maxX, "after the content")
        XCTAssertLessThanOrEqual(mark.frame.maxX, button.bounds.maxX)
        XCTAssertFalse(mark.frame.intersects(button.convert(end.bounds, from: end)), "over none of its parts")
        XCTAssertGreaterThan(layout.frame.width, 150, "the content across the button's inside")

        // From right to left the far edge is the left one: the mark before the content there.
        button.userInterfaceLayoutDirection = .rightToLeft
        button.needsLayout = true
        button.layoutSubtreeIfNeeded()
        XCTAssertLessThanOrEqual(mark.frame.maxX, layout.frame.minX, "from right to left, at the content's other side")
        XCTAssertGreaterThanOrEqual(mark.frame.minX, button.bounds.minX)
    }

    /// A SPLIT BUTTON'S ARROW PART STANDS BESIDE ITS CONTENT, at its far edge, the content clear of it.
    func testASplitsArrowStandsBesideItsContent() throws {
        let (host, button, layout) = try sorting(splits: true)
        defer { host.finish() }
        let part = try XCTUnwrap(button.subviews.first { $0 is NSButton }, "the arrow's part")

        XCTAssertEqual(part.frame.maxX, button.bounds.maxX, accuracy: 0.5)
        XCTAssertLessThanOrEqual(layout.frame.maxX, part.frame.minX, "the content clear of the arrow")
        XCTAssertGreaterThan(layout.frame.width, 150, "the content across the button's inside")
        XCTAssertTrue(button.hitTest(button.convert(NSPoint(x: layout.frame.midX, y: layout.frame.midY), to: button.superview)) === button,
                      "the hand on its content is the button's")
        XCTAssertTrue(button.hitTest(button.convert(NSPoint(x: part.frame.midX, y: part.frame.midY), to: button.superview)) === part,
                      "the hand on its arrow is the arrow's")
    }
}
#endif
