// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class PanelQueryTests: XCTestCase {
    func testPanelsResolveAgainAndCountOnlyTheirDescendants() async throws {
        let left = State(wrappedValue: true)
        let open = State(wrappedValue: true)
        let window = try await TestWindow(motionLaw: .none) {
            HStack {
                if open.wrappedValue {
                    VStack {
                        if left.wrappedValue { Text("First").accessibilityIdentifier("note") }
                    }.accessibilityIdentifier("left")
                }
                VStack { Text("Other").accessibilityIdentifier("note") }
                    .isEnabled(false).accessibilityIdentifier("right")
            }
        }
        let panel = try window.element("left")
        let first = try panel.element("note")
        XCTAssertEqual(try first.value(TextElementContract.text), "First")
        XCTAssertEqual(try window.element("right").element("note").value(TextElementContract.text), "Other")
        XCTAssertEqual(try window.count("note"), 2)
        XCTAssertEqual(try window.count("note", activeOnly: true), 1)
        XCTAssertEqual(try panel.count("left"), 0)
        XCTAssertThrowsError(try window.element("note")) { XCTAssertEqual(($0 as? TestFailure)?.code, .ambiguous) }
        left.wrappedValue = false
        try await window.flush()
        XCTAssertEqual(try panel.count("note"), 0)
        XCTAssertThrowsError(try first.presentation()) { XCTAssertEqual(($0 as? TestFailure)?.code, .notFound) }
        open.wrappedValue = false
        try await window.flush()
        XCTAssertThrowsError(try panel.count("note"))
        try await window.close()
        XCTAssertThrowsError(try window.count("note")) { XCTAssertEqual(($0 as? TestFailure)?.code, .windowClosed) }
    }
}
