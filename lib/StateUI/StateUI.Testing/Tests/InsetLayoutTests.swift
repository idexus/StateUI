// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

/// A window with no toolkit stands a view's insets as every host does: each measured, its content in what it leaves.
@MainActor
final class InsetLayoutTests: XCTestCase {
    private var layout: TestLayout {
        var layout = TestLayout(size: Size(width: 300, height: 180))
        layout.measure("rail") { TestMeasure(size: Size(width: 100, height: $0.height ?? 180)) }
        layout.measure("heading") { TestMeasure(size: Size(width: $0.width ?? 300, height: 20)) }
        layout.measure("body") { proposal in
            let width = proposal.width ?? 300
            return TestMeasure(size: Size(width: width, height: proposal.height ?? (width < 250 ? 40 : 20)))
        }
        return layout
    }

    /// A HEADING OVER A RAIL, THE WORDS BESIDE THE RAIL: the heading runs the whole top, the rail stands under it,
    /// the words in what both leave.
    func testAHeadingOverARailStandsTheWordsInWhatTheyLeave() async throws {
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            Text("Body").accessibilityIdentifier("body")
                .safeAreaInset(edge: .start, spacing: 0) { Text("Rail").accessibilityIdentifier("rail") }
                .safeAreaInset(edge: .top, spacing: 0) { Text("Heading").accessibilityIdentifier("heading") }
        }
        XCTAssertEqual(try window.element("heading").frame(), Rect(x: 0, y: 0, width: 300, height: 20))
        XCTAssertEqual(try window.element("rail").frame(), Rect(x: 0, y: 20, width: 100, height: 160))
        XCTAssertEqual(try window.element("body").frame(), Rect(x: 100, y: 20, width: 200, height: 160))
        try await window.close()
    }

    /// A VIEW IN AN INSET TAKES ITS MARGINS ONCE: the inset as deep as the view and its margins, the view its own size
    /// at the end it is aligned to, its end margin kept.
    func testAViewInAnInsetTakesItsMarginsOnce() async throws {
        var layout = TestLayout(size: Size(width: 300, height: 180))
        layout.measure("badge") { _ in TestMeasure(size: Size(width: 80, height: 20)) }
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            Text("Body").accessibilityIdentifier("body")
                .safeAreaInset(edge: .top, spacing: 0) {
                    Text("Badge").accessibilityIdentifier("badge")
                        .margin(start: 4, top: 3, end: 6, bottom: 5).alignment(horizontal: .end)
                }
        }
        XCTAssertEqual(try window.element("badge").frame(), Rect(x: 214, y: 3, width: 80, height: 20))
        XCTAssertEqual(try window.element("body").frame().y, 28, "as deep as the badge and its margins")
        try await window.close()
    }

    /// A SCOPE BETWEEN TWO INSETS PASSES THE WHOLE ROOM ON: the outer band at the top, the inner under it, the body
    /// ignoring the top reaching the window's top under both.
    func testAScopeBetweenInsetsPassesTheWholeRoomOn() async throws {
        let window = try await TestWindow(configuration: .init(layout: plain), motionLaw: .none) {
            VStack { Text("Body") }.ignoresSafeArea(.top).accessibilityIdentifier("body")
                .safeAreaInset(edge: .top, spacing: 0) { Text("Inner").accessibilityIdentifier("inner").height(20) }
                .identityScope(keeping: [1])
                .safeAreaInset(edge: .top, spacing: 0) { Text("Outer").accessibilityIdentifier("outer").height(30) }
        }
        XCTAssertEqual(try window.element("outer").frame().y, 0)
        XCTAssertEqual(try window.element("inner").frame().y, 30)
        XCTAssertEqual(try window.element("body").frame(), Rect(x: 0, y: 0, width: 300, height: 180))
        try await window.close()
    }

    /// AN ANCHOR BETWEEN TWO INSETS PASSES WHAT THE OUTER LEFT: the inner band stands under the outer.
    func testAnAnchorBetweenInsetsPassesWhatTheOuterLeft() async throws {
        let other = false
        let window = try await TestWindow(configuration: .init(layout: plain), motionLaw: .none) {
            ViewScope {
                if other { Text("Other") } else {
                    Text("Body").accessibilityIdentifier("body")
                        .safeAreaInset(edge: .top, spacing: 0) { Text("Inner").accessibilityIdentifier("inner").height(20) }
                }
            }
            .onCreated {}
            .safeAreaInset(edge: .top, spacing: 0) { Text("Outer").accessibilityIdentifier("outer").height(30) }
        }
        XCTAssertEqual(try window.element("inner").frame().y, 30)
        XCTAssertEqual(try window.element("body").frame().y, 50)
        try await window.close()
    }

    /// AN INSET'S CONTENT STANDS BY ITS OWN SIZE, MARGINS AND ALIGNMENT in the room the inset leaves it.
    func testAnInsetsContentStandsByItsOwnSizeAndAlignment() async throws {
        let window = try await TestWindow(configuration: .init(layout: plain), motionLaw: .none) {
            Text("Body").accessibilityIdentifier("body").width(80).height(20)
                .margin(start: 4, top: 3, end: 6, bottom: 5).alignment(horizontal: .end, vertical: .top)
                .safeAreaInset(edge: .top, spacing: 0) { Text("Header").height(30) }
        }
        XCTAssertEqual(try window.element("body").frame(), Rect(x: 214, y: 33, width: 80, height: 20))
        try await window.close()
    }

    /// A window 300 by 180 measuring nothing by name.
    private var plain: TestLayout { TestLayout(size: Size(width: 300, height: 180)) }
}
