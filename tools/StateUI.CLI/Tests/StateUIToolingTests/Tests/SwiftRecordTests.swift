// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Testing

/// SwiftPM runs these records alongside the XCTest cases in a mixed selection.
struct SwiftRecordTests {
    /// Swift Testing supplies a separate result for the named set of cases.
    @Test("positive", arguments: [1, 2])
    func testAPositiveValue(_ value: Int) { #expect(value > 0) }

    /// Each case contributes a known issue to the terminal record.
    @Test("multiple values", arguments: [1, 2])
    func testAKnownIssuePerCase(_ value: Int) {
        withKnownIssue("expected") { Issue.record("value \(value)") }
    }

    /// The reason occupies two physical lines in the Mac transcript.
    @Test("offline", .disabled("requires network\ntry again later"))
    func testAMultilineReasonIsSkipped() {}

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

    /// SwiftPM distinguishes these signatures by source location.
    @Test(arguments: [1])
    func testAnOverload(_ value: Int) { #expect(value == 1) }

    /// The second overload needs its own completion.
    @Test(arguments: ["a"])
    func testAnOverload(_ value: String) { #expect(value == "a") }
}
