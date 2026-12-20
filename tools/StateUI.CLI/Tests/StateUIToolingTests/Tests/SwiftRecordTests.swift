// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Testing

/// SwiftPM runs these records alongside the XCTest cases in a mixed selection.
struct SwiftRecordTests {
    /// A known issue counts as a pass in the event stream.
    @Test("known issue")
    func testAKnownIssuePasses() {
        withKnownIssue("expected in this fixture") { Issue.record("fixture") }
    }

    /// A multiline name may contain quotes.
    @Test("reads \"quoted\"\nrecords")
    func testAQuotedNamePasses() { #expect(1 + 1 == 2) }

    /// A quoted example of XCTest output belongs only to the skipped test.
    @Test("before\nTest Case '-[M.GhostTests testGone]' passed (0.001 seconds).\nafter", .disabled("offline"))
    func testAnExampleIsSkipped() {}
}
