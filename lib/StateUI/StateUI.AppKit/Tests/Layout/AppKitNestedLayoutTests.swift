// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit

/// A layout's program measuring another layout.
@MainActor
final class AppKitNestedLayoutTests: XCTestCase {
    /// The outer follows the inner as its words change, and what follows the outer moves with it.
    func testAnOuterLayoutFollowsTheInnerAsItsWordsChange() throws {
        let words = State(wrappedValue: "Words")
        @ViewBuilder func measuring(_ content: some View) -> some View {
            Layout([0]) { _ in content } placements: { context in [Placement(context.bounds)] }
                .measure { context in context.subviews[0].sizeThatFits() }
        }
        let host = AppKitRuntime.running(reducesMotion: true) {
            VStack {
                measuring(measuring(Text(words.wrappedValue).width(60)).id("inner")).id("outer")
                Text("After").id("after")
            }
            .width(300).height(400).id("page")
        }
        defer { host.finish() }
        let page = try XCTUnwrap(host.viewForTesting(id: .named("page")))
        page.frame = NSRect(x: 0, y: 0, width: 300, height: 400)
        func settle() {
            for _ in 0..<10 {
                host.runtime.pump.turn()
                page.layoutSubtreeIfNeeded()
                _ = host.runtime.frames.reportLaidOut()
                host.advanceAnimationsForTesting()
            }
        }
        let height = { (id: String) in try XCTUnwrap(host.viewForTesting(id: .named(id))).frame.height }
        settle()
        let line = try height("inner")
        XCTAssertEqual(try height("outer"), line, "the outer as tall as the inner")

        words.wrappedValue = "Words and many more words"
        settle()
        XCTAssertGreaterThan(try height("inner"), line * 1.5, "words wrapped over lines")
        XCTAssertEqual(try height("outer"), try height("inner"), "the outer follows")
        XCTAssertEqual(try XCTUnwrap(host.viewForTesting(id: .named("after"))).frame.minY, try height("outer"), "and what follows it")
    }
}
#endif
