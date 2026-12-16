// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class BarSearchTests: XCTestCase {
    func testInputAndSubmissionStaySeparateOnThePageBar() async throws {
        let query = State(wrappedValue: "")
        let enabled = State(wrappedValue: true)
        var submitted: [String] = []
        let window = try await TestWindow(motionLaw: .none) {
            Text("Results").accessibilityIdentifier("words").toolbar {
                SearchField(query.projectedValue)
                    .isEnabled(enabled.projectedValue)
                    .onSubmitted { submitted.append(query.wrappedValue) }
                    .accessibilityIdentifier("find")
            }
        }
        let search = try window.element("find")
        try await search.perform(.type("Ada"))
        XCTAssertEqual(query.wrappedValue, "Ada")
        XCTAssertEqual(submitted, [])
        try await search.perform(.submit)
        query.wrappedValue = ""
        enabled.wrappedValue = false
        try await window.flush()
        XCTAssertEqual(try search.value(TextElementContract.text), "")
        XCTAssertThrowsError(try search.send(.type("Ben")))
        XCTAssertThrowsError(try window.element("words").send(.type("Ben")))
        try await window.flush()
        XCTAssertEqual(query.wrappedValue, "")
        XCTAssertEqual(submitted, ["Ada"])
        try await window.close()
    }
}
