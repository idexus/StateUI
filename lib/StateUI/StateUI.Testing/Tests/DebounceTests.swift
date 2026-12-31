// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor
final class DebounceTests: XCTestCase {
    func testOnlyTheLastChangePassesTheQuietInterval() async throws {
        let query = State(wrappedValue: "")
        var local: [String] = []
        var sent: [String] = []
        let window = try await TestWindow {
            Text("Search")
                .onChanged(query.wrappedValue) { _, value in local.append(value) }
                .onChanged(query.wrappedValue, debounce: .milliseconds(150), policy: .cancelPrevious) { _, value in
                    sent.append(value)
                }
        }
        for word in ["G", "Gd", "Gda"] {
            query.wrappedValue = word
            try await window.flush()
        }
        XCTAssertEqual(local, ["G", "Gd", "Gda"])
        XCTAssertTrue(sent.isEmpty)
        let deadline = ContinuousClock.now + .seconds(3)
        while sent.isEmpty && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
        XCTAssertEqual(sent, ["Gda"])
        try await window.close()
    }

    func testClearingTheQueryCancelsWorkBeforeTheNextDelayFinishes() async throws {
        let query = State(wrappedValue: "")
        var requests: [String] = []
        var cancelled = false
        let window = try await TestWindow {
            Text("Search")
                .onChanged(query.wrappedValue, debounce: .milliseconds(40), policy: .cancelPrevious) { _, value in
                    guard !value.isEmpty else { return }
                    requests.append(value)
                    defer { cancelled = Task.isCancelled }
                    try await Task.sleep(for: .seconds(30))
                }
        }
        query.wrappedValue = "Kr"
        try await window.flush()
        let deadline = ContinuousClock.now + .seconds(3)
        while requests.isEmpty && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
        XCTAssertEqual(requests, ["Kr"])
        query.wrappedValue = ""
        try await window.flush()
        while !cancelled && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
        XCTAssertTrue(cancelled)
        XCTAssertEqual(requests, ["Kr"])
        try await window.close()
    }

    func testRemovalCancelsAPendingChange() async throws {
        let query = State(wrappedValue: "")
        var sent = false
        let window = try await TestWindow {
            Text("Search")
                .onChanged(query.wrappedValue, debounce: .seconds(30), policy: .cancelPrevious) { sent = true }
        }
        query.wrappedValue = "stale"
        try await window.flush()
        try await window.close()
        XCTAssertFalse(sent)
    }
}
