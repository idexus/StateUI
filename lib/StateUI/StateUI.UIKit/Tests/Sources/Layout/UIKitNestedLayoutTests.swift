// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

/// A layout's program measuring another layout.
@MainActor
final class UIKitNestedLayoutTests: XCTestCase {
    /// The outer follows the inner as its words change, and what follows the outer moves with it.
    func testAnOuterLayoutFollowsTheInnerAsItsWordsChange() throws {
        let words = State(wrappedValue: "Words")
        @ViewBuilder func measuring(_ content: some View) -> some View {
            Layout([0]) { _ in content } placements: { context in [Placement(context.bounds)] }
                .measure { context in context.subviews[0].sizeThatFits() }
        }
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                measuring(measuring(Text(words.wrappedValue).width(60)).id("inner")).id("outer")
                Text("After").id("after")
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        func view(_ id: String) -> UIView? {
            func find(_ element: MountedElement) -> MountedElement? {
                element.id == .named(id) ? element : element.children.lazy.compactMap(find).first
            }
            return host.runtime.tree.root.flatMap(find).flatMap { ($0.native as? UIKitElement)?.view }
        }
        let height = { (id: String) in view(id)?.frame.height ?? 0 }
        host.settle { host.frame(); return height("inner") > 0 && height("outer") == height("inner") }
        let line = height("inner")
        XCTAssertGreaterThan(line, 0)
        XCTAssertEqual(height("outer"), line, "the outer as tall as the inner")

        words.wrappedValue = "Words and many more words"
        host.settle { host.frame(); return height("inner") > line * 1.5 && height("outer") == height("inner") }
        XCTAssertGreaterThan(height("inner"), line * 1.5, "words wrapped over lines")
        XCTAssertEqual(height("outer"), height("inner"), "the outer follows")
        let after = try XCTUnwrap(view("after")).convert(CGPoint.zero, to: try XCTUnwrap(view("outer")).superview)
        XCTAssertEqual(after.y, try XCTUnwrap(view("outer")).frame.maxY, accuracy: 0.5, "and what follows it")
    }
}
