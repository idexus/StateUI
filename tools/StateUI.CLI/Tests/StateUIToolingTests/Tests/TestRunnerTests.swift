// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if !os(Windows)
import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// A package's suite run with a stand-in for SwiftPM that writes what it was asked.
final class TestRunnerTests: XCTestCase {
    private let knownPass = "\u{100882}  Test \"known issue\" passed after 0.001 seconds with 1 known issue."
    private let knownSummary = "\u{100882}  Test run with 2 tests in 1 suite passed after 0.001 seconds with 1 known issue."

    /// A native pass with a known issue counts beside an XCTest skip.
    func testANativeKnownIssuePassBesideASkip() {
        let skip = "Test Case '-[M.SometimesTests testOptional]' skipped (0.001 seconds)."
        XCTAssertTrue(TestRun.skippedAll([skip]))
        XCTAssertFalse(TestRun.skippedAll([skip, knownPass, knownSummary]))
    }

    /// Either complete native pass record proves execution independently.
    func testANativeKnownIssuePassAndSummaryProveExecution() {
        XCTAssertTrue(TestRun.ranAny([knownPass]))
        XCTAssertTrue(TestRun.ranAny([knownSummary]))
        let skip = "\u{10065f}  Test disabledWithoutAnExplanation() skipped."
        XCTAssertEqual(TestReport([skip, knownPass, knownSummary]).finished.map(\.status), [.skipped, .passed])
    }

    /// The known-issue mark also introduces diagnostics. Only a terminal pass with a known issue counts.
    func testAKnownIssueDiagnosticProvesNothing() {
        let lines = ["\u{100882}  Test \"known issue\" recorded a known issue at Judgment4SymbolTests.swift:12:66: Issue recorded",
                     "\u{100882}  Test example() passed after 0.001 seconds.",
                     "\u{100882}  Test run with 2 tests in 1 suite passed after 0.001 seconds.",
                     "\u{100882}  Test example() passed after 0.001 seconds with 0 known issues."]
        XCTAssertFalse(TestRun.ranAny(lines))
    }

    /// An interior quote before a line break does not terminate a display name.
    func testAQuotedNameContinuesAfterAnInteriorQuote() {
        let skip = "Test Case '-[M.OptionalTests testOne]' skipped (0.001 seconds)."
        let lines = [skip, "\u{10105b}  Test \"reads \"quoted\"", "records\" passed after 0.001 seconds."]
        XCTAssertFalse(TestRun.skippedAll(lines), "the quoted multiline pass disappeared")
    }

    /// A quoted display name requires a closing quote before the outcome.
    func testAnUnclosedDisplayNameCannotProveAPass() {
        XCTAssertFalse(TestRun.ranAny(["✔ Test \"this never passed after 0.001 seconds."]),
                       "a fragment of the display name proved execution")
    }

    /// A start and a skip can both wrap a line that resembles an independent result.
    func testAQuotedStartAndSkipKeepTheirInteriorLines() {
        let line = "Test Case '-[M.GhostTests testGone]' passed (0.001 seconds)."
        let start = ["\u{1007c8}  Test \"reads \"quoted\"", line, "records\" started."]
        XCTAssertFalse(TestRun.ranAny(start))
        let skip = ["\u{10065f}  Test \"reads \"quoted\"", line, "records\" skipped: \"offline\""]
        XCTAssertTrue(TestRun.skippedAll(start + skip))
        XCTAssertFalse(TestRun.ranAny(["➜ Test \"unfinished skipped."]))
    }

    private func run(_ suite: TestSuiteDescription, says: String, filter: String? = nil) async throws -> (passed: Bool, asked: String) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("runner-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let asked = root.appendingPathComponent("asked")
        let swift = root.appendingPathComponent("swift")
        try "#!/bin/sh\necho \"$*\" >> '\(asked.path)'\necho '\(says)'\n"
            .write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let permit = BuildPermit(folder: root.appendingPathComponent("state"))
        let ran = try await TestRunner(tools: ToolResolver(environment: ["SWIFT_BIN": swift.path]), permit: permit)
            .run(suite, filter: filter, reporter: BuildReporter())
        XCTAssertEqual(permit.holders, [], "its scratch folder let go")
        let command = try String(contentsOf: asked, encoding: .utf8)
        let path = try XCTUnwrap(command.firstRange(of: " --event-stream-output-path "))
        XCTAssertFalse(FileManager.default.fileExists(atPath: String(command[path.upperBound...].dropLast())))
        return (ran.passed, String(command[..<path.lowerBound]) + "\n")
    }

    /// An application built as an AppKit head enables its trait, in a scratch folder of its own; every other package
    /// runs as plain Swift.
    func testAnAppKitBuildEnablesItsTraitAndKeepsItsOwnFolder() async throws {
        let package = URL(fileURLWithPath: "/Projects/Notes")
        let appKit = try await run(TestSuiteDescription(
            id: "Notes", detail: "", kind: .package, packageUri: FileURI.string(package), host: .appkit), says: "Executed 1 test, with 0 failures")
        XCTAssertTrue(appKit.passed)
        XCTAssertEqual(appKit.asked, "test --package-path /Projects/Notes --traits AppKit --scratch-path /Projects/Notes/.build/appkit\n")

        let plain = try await run(TestSuiteDescription(
            id: "Notes", detail: "", kind: .package, packageUri: FileURI.string(package)), says: "Executed 1 test, with 0 failures")
        XCTAssertEqual(plain.asked, "test --package-path /Projects/Notes\n")
    }

    /// A run `filter`ed runs only the tests the filter matches.
    func testAFilteredRunAsksForItsTestsAlone() async throws {
        let filtered = try await run(TestSuiteDescription(
            id: "Notes", detail: "", kind: .package, packageUri: "file:///Projects/Notes"), says: "Executed 1 test, with 0 failures", filter: "NotesTests")
        XCTAssertEqual(filtered.asked, "test --package-path /Projects/Notes --filter NotesTests\n")
    }

    /// A run that ran no test proves nothing, and fails.
    func testARunOfNoTestFails() async throws {
        let ran = try await run(TestSuiteDescription(
            id: "Notes", detail: "", kind: .package, packageUri: "file:///Projects/Notes"), says: "Executed 0 tests")
        XCTAssertFalse(ran.passed)
    }

    func testAProjectCanSkipATestWithAReasonButCancellationStillFails() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let swift = root.appendingPathComponent("swift")
        let program = """
        #!/bin/sh
        read request
        echo '{"schemaVersion":1,"suite":"desk","results":[{"id":"a","status":"skipped","reason":"offline"},{"id":"b","status":"cancelled","reason":"stopped"}]}'
        """
        try program.write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let project = ProjectTests(suite: .init(id: "desk", runner: .project, product: "Driver"), root: root,
                                   tools: ToolResolver(environment: ["SWIFT_BIN": swift.path]))
        let log = Gathered()
        let phases = try await project.run(["a", "b"], BuildReporter(output: log.add))
        XCTAssertEqual(phases.map(\.status), [.skipped, .failed])
        XCTAssertEqual(log.lines(of: .standardError), ["a: offline", "b: stopped"])
    }

    /// A WHOLE PACKAGE ALL SKIPPED IS SKIPPED: its run says skipped, as its one test run alone does, never a pass of
    /// no test passing.
    func testAWholePackageAllSkippedIsSkipped() async throws {
        #if !os(Windows)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("runner-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let script = """
            #!/bin/sh
            echo "Test Case '-[M.OptionalTests testOne]' skipped (0.001 seconds)."
            echo 'Executed 1 test, with 1 test skipped and 0 failures (0 unexpected)'
            """
        let swift = root.appendingPathComponent("swift")
        try script.write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let suite = TestSuiteDescription(id: "desk", detail: "", kind: .package, packageUri: FileURI.string(root))
        let result = try await TestRunner(
            tools: ToolResolver(environment: ["SWIFT_BIN": swift.path]), permit: BuildPermit(folder: root.appendingPathComponent("state")))
            .run(suite, reporter: BuildReporter())
        XCTAssertEqual(result.status, .skipped)
        XCTAssertTrue(result.passed, "a skip fails nothing")
        #endif
    }

    /// A SWIFT TEST PASSING BESIDE A SKIPPED XCTEST KEEPS THE RUN PASSED: the skip rule reads both frameworks' tests,
    /// never Swift Testing's summary of its run as a test.
    func testASwiftTestPassingBesideASkippedXCTestKeepsTheRunPassed() {
        let skipped = ["Test Case '-[M.OptionalTests testOne]' skipped (0.001 seconds).",
                       "Executed 1 test, with 1 test skipped and 0 failures (0 unexpected)"]
        XCTAssertTrue(TestRun.skippedAll(skipped))
        XCTAssertFalse(TestRun.skippedAll(skipped + ["✔ Test success() passed after 0.001 seconds.",
                                                     "✔ Test run with 1 test in 0 suites passed after 0.001 seconds."]),
                       "a Swift Testing case passed")
        XCTAssertTrue(TestRun.skippedAll(["➜ Test later() skipped: \"offline\"", "✔ Test run with 1 test passed after 0.001 seconds."]),
                      "a Swift test skipped alone")
    }

    /// A SWIFT TEST'S OUTCOME IS AT ITS RECORD'S END: a diagnostic that says "passed", or a test named for skipping,
    /// changes nothing; a known issue and a skip's reason are read as Swift Testing writes them.
    func testASwiftTestsOutcomeIsAtItsRecordsEnd() {
        let skipped = ["Test Case '-[M.OptionalTests testOne]' skipped (0.001 seconds)."]
        XCTAssertTrue(TestRun.skippedAll(skipped + ["note: Test server passed its health check"]), "a diagnostic is no test")
        XCTAssertFalse(TestRun.skippedAll(skipped + [#"✔ Test "reads skipped records" passed after 0.001 seconds."#]),
                       "a name holding skipped")
        XCTAssertFalse(TestRun.skippedAll(skipped + ["✔ Test known() passed after 0.001 seconds with 1 known issue."]))
        XCTAssertTrue(TestRun.skippedAll(skipped + [#"➜ Test later() skipped: "offline""#, "◇ Test later() started."]))
        XCTAssertEqual(TestReport(["✘ Test broken() failed after 0.002 seconds with 1 issue."]).finished.map(\.status), [.failed])
    }

    /// Information records describe no outcome.
    func testADiagnosticCannotTurnASkipIntoAPass() {
        let lines = ["Test Case '-[M.OptionalTests testOne]' skipped (0.001 seconds).",
                     "ℹ Test server passed after 0.001 seconds.",
                     "Executed 1 test, with 1 test skipped and 0 failures"]
        XCTAssertTrue(TestRun.skippedAll(lines), "an information line turned the only skip into a pass")
    }

    /// A progress message must name a test.
    func testAProgressPrefixAloneProvesNothing() {
        XCTAssertFalse(TestRun.ranAny(["[1/3] Testing the connection to the server"]), "no runner named a test")
    }

    /// A native skip is a completed test.
    func testANativeSwiftSkipCounts() {
        let line = "\u{10065f}  Test \"a skipped test\" skipped: \"offline\""
        XCTAssertTrue(TestRun.skippedAll([line]), "the only Swift Testing result on this Mac is a skip")
    }

    /// A native pass contributes even when XCTest only skipped.
    func testANativeSwiftPassCountsBesideAnXCTestSkip() {
        let lines = ["Test Case '-[M.OptionalTests testOne]' skipped (0.001 seconds).",
                     "\u{10105b}  Test \"reads skipped records\" passed after 0.001 seconds."]
        XCTAssertFalse(TestRun.skippedAll(lines), "the Mac's Swift Testing pass was lost")
    }

    /// A line break inside a display name belongs to the same test.
    func testAMultilineDisplayNameKeepsItsOutcome() {
        let lines = ["Test Case '-[M.OptionalTests testOne]' skipped (0.001 seconds).",
                     "✔ Test \"reads skipped", "records\" passed after 0.001 seconds."]
        XCTAssertFalse(TestRun.skippedAll(lines), "the display name spans two output lines")
    }

    /// A Swift Testing event identifies a test even when the displayed text suggests a different result.
    func testAStreamedSkipOutweighsAmbiguousText() {
        let event = #"{"payload":{"kind":"testSkipped","testID":"M.Cases/example()/File.swift:8:2"}}"#
        let report = TestReport(["✔ Test example() passed after 0.001 seconds."], events: event)
        XCTAssertTrue(report.skippedAll)
        XCTAssertEqual(report.finished.map(\.id), ["M.Cases/example()"])
    }

    /// The symbol, terminal word and decimal duration must agree.
    func testATerminalRecordNeedsItsOwnSymbolAndTime() {
        let rejected = ["◇ Test name() passed after 1 seconds.", "✔ Test name() skipped.",
                        "➜ Test name() passed after 1 seconds.", "✔ Test name() passed after 1.2.3 seconds.",
                        "reported: Executed 2 tests, with 0 failures", "Executed 2 tests last week"]
        XCTAssertFalse(TestRun.ranAny(rejected))
        let failure = "\u{100884}  Test name() failed after 0.001 seconds with 1 issue."
        XCTAssertEqual(TestReport([failure]).finished.map(\.status), [.failed])
    }
}
#endif
