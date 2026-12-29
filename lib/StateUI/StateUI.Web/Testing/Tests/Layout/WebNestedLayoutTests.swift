// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// A layout's program measuring another layout: the outer stands as tall as the inner measures its words, from the
/// first frame. The browser measures, so the suite runs it in one (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebNestedLayoutTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
    }

    func testAutomaticGridTracksKeepTheirContentSizeInASpaciousViewport() throws {
        let host = WebRuntime.running {
            ScrollView {
                Grid {
                    Rectangle().minimumWidth(80).minimumHeight(50).accessibilityIdentifier("cover")
                    Rectangle().width(60).height(40).gridRow(1).gridColumn(1)
                }
                .rows(.automatic, .automatic)
                .columns(.automatic, .automatic)
                .rowSpacing(12).columnSpacing(8)
            }
            .width(320).height(400)
        }
        defer { host.finish() }
        host.settle { (try? self.height("cover")) ?? 0 > 0 }
        XCTAssertEqual(try height("cover"), 50, accuracy: 1)
        let width = try XCTUnwrap(WebBrowser.number(
            "document.querySelector('[data-identifier=\"cover\"]').getBoundingClientRect().width", on: 0))
        XCTAssertEqual(width, 80, accuracy: 1)
    }

    func testALayoutMeasuringAnotherStandsAtItsSize() throws {
        let words = "Words"
        @ViewBuilder func measuring(_ content: some View) -> some View {
            Layout([0]) { _ in
                content
            } placements: { context in
                [Placement(context.bounds)]
            }
            .measure { context in context.subviews[0].sizeThatFits() }
        }
        let host = WebRuntime.running {
            VStack {
                measuring(measuring(Text(words).width(60)).accessibilityIdentifier("inner"))
                    .accessibilityIdentifier("outer")
            }
        }
        defer { host.finish() }
        for _ in 0..<3 { host.step(); WebBrowser.pause() }
        let line = try height("inner")
        XCTAssertGreaterThan(line, 0)
        XCTAssertEqual(try height("outer"), line, "the outer as tall as the inner")
    }

    /// The outer follows the inner as its words change: the inner measures them anew, and the outer's program,
    /// which measured the inner, measures it again.
    func testAnOuterLayoutFollowsTheInnerAsItsWordsChange() throws {
        let words = State(wrappedValue: "Words")
        @ViewBuilder func measuring(_ content: some View) -> some View {
            Layout([0]) { _ in
                content
            } placements: { context in
                [Placement(context.bounds)]
            }
            .measure { context in context.subviews[0].sizeThatFits() }
        }
        let host = WebRuntime.running {
            VStack {
                measuring(measuring(Text(words.wrappedValue).width(60)).accessibilityIdentifier("inner"))
                    .accessibilityIdentifier("outer")
            }
        }
        defer { host.finish() }
        for _ in 0..<3 { host.step(); WebBrowser.pause() }
        let line = try height("inner")
        words.wrappedValue = "Words and many more words"
        for _ in 0..<10 { host.step(); WebBrowser.pause() }
        XCTAssertGreaterThan(try height("inner"), line * 1.5, "words wrapped over lines")
        XCTAssertEqual(try height("outer"), try height("inner"), "the outer follows")
    }

    /// The height of the element named `name`, in CSS pixels.
    private func height(_ name: String) throws -> Double {
        try XCTUnwrap(WebBrowser.number(
            "document.querySelector('[data-identifier=\"\(name)\"]').getBoundingClientRect().height", on: 0))
    }
}
