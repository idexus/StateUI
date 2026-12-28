// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class BarSearchTests: XCTestCase {
    func testFocusOnTheBarArrivesBeforeTypingAndSurvivesClearing() async throws {
        let focused = State(wrappedValue: false)
        let query = State(wrappedValue: "")
        let handle = Control<SearchField>()
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                TextField("").accessibilityIdentifier("other")
                Button("Focus", policy: .ignoreWhileRunning) { try await handle.focus() }
                    .accessibilityIdentifier("focus")
                Button("Done", policy: .ignoreWhileRunning) { try await handle.unfocus() }
                    .accessibilityIdentifier("done")
            }
            .toolbar {
                SearchField(query.projectedValue)
                    .control(handle).isFocused(into: focused.projectedValue)
                    .accessibilityIdentifier("find")
            }
        }
        let search = try window.element("find")
        try await search.perform(.focus)
        XCTAssertTrue(focused.wrappedValue)
        try await search.perform(.type("Tent"))
        try await search.perform(.type(""))
        XCTAssertTrue(focused.wrappedValue)
        try await window.element("other").perform(.focus)
        XCTAssertFalse(focused.wrappedValue)
        try await window.element("focus").perform(.activate)
        XCTAssertTrue(focused.wrappedValue)
        try await window.element("done").perform(.activate)
        XCTAssertFalse(focused.wrappedValue)
        try await window.close()
    }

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
