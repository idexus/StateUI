// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if !os(Windows)
import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// A package's suite run with a stand-in for SwiftPM that writes what it was asked.
final class TestRunnerTests: XCTestCase {
    /// A failed record ends after its known-issue subtotal, before the next start.
    func testAMixedIssueFailureLeavesTheFollowingPassIntact() {
        let lines = [
            "\u{1007c8}  Test run started.",
            "\u{100135}  Testing Library Version: 2084",
            "\u{100135}  Target Platform: arm64e-apple-macos14.0",
            "\u{1007c8}  Suite Judgment6MixedProducerTests started.",
            "\u{1007c8}  Test \"mixed results\" started.",
            "\u{1007c8}  Test case passing 1 argument value → 1 to \"mixed results\" started.",
            "\u{100882}  Test \"mixed results\" recorded a known issue with 1 argument value → 1 at Judgment6MixedProducerTests.swift:11:54: Issue recorded",
            "\u{100135}  expected",
            "\u{100135}  expected",
            "\u{1007c8}  Test case passing 1 argument value → 2 to \"mixed results\" started.",
            "\u{100884}  Test \"mixed results\" recorded an issue with 1 argument value → 2 at Judgment6MixedProducerTests.swift:13:25: Issue recorded",
            "\u{100135}  unexpected",
            "\u{100884}  Test \"mixed results\" with 2 test cases failed after 0.001 seconds with 2 issues (including 1 known issue).",
            "\u{1007c8}  Test \"later\" started.",
            "\u{10105b}  Test \"later\" passed after 0.001 seconds.",
            "\u{100884}  Suite Judgment6MixedProducerTests failed after 0.001 seconds with 2 issues (including 1 known issue).",
            "\u{100884}  Test run with 2 tests in 1 suite failed after 0.001 seconds with 2 issues (including 1 known issue).",
        ]
        XCTAssertEqual(TestReport(lines).finished.map(\.status.rawValue), ["failed", "passed"])
        var reader = SwiftTestTranscript()
        _ = lines.map { reader.read($0) }
        XCTAssertNil(reader.read("outside the run"), "the failed summary ends the Swift Testing phase")
        XCTAssertTrue(TestRun.ranAny(lines), "a mixed failure consumed the next result")
        XCTAssertEqual(TestReport(Array(lines[13...14])).finished.map(\.status.rawValue), ["passed"])
    }

    /// A single-line reason leaves the next ordinary result and its summary intact.
    func testAnInteriorWordDoesNotEndTheNameBeforeAnOrdinaryPass() {
        let lines = ["\u{1007c8}  Test run started.",
                     "\u{10065f}  Test \"renders skipped: \"two\" in red\" skipped: \"offline\"",
                     "\u{1007c8}  Test \"later\" started.",
                     "\u{10105b}  Test \"later\" passed after 0.001 seconds.",
                     "\u{10105b}  Test run with 2 tests in 1 suite passed after 0.001 seconds."]
        XCTAssertEqual(TestReport(lines).finished.map(\.status.rawValue), ["skipped", "passed"])
        XCTAssertTrue(TestRun.ranAny(lines), "both the result and summary were lost")
    }

    /// Both forms of name take the same singular or plural case count.
    func testACaseCountHasTheSameGrammarForBothNames() {
        for name in ["\"positive\"", "positive(_:)"] {
            let record = "✔ Test \(name) with 1 test cases passed after 0.001 seconds."
            XCTAssertFalse(TestRun.ranAny([record]), record)
            let known = "\u{100882}  Test \(name) with x test cases passed after 0.001 seconds with 1 known issue."
            XCTAssertFalse(TestRun.ranAny([known]), known)
            let valid = "✔ Test \(name) with 1 test case passed after 0.001 seconds."
            XCTAssertEqual(TestReport([valid]).finished.map(\.status.rawValue), ["passed"])
        }
    }

    /// A skip delimiter follows the closing quote, even when the name contains the same words.
    func testASkipEndsBeforeTheNextParameterizedPass() {
        let next = ["\u{1007c8}  Test \"one\" started.",
                    "\u{1007c8}  Test case passing 1 argument value → 1 to \"one\" started.",
                    "\u{10105b}  Test \"one\" with 1 test case passed after 0.001 seconds."]
        for skip in [
            ["\u{10065f}  Test \"renders skipped: \"two\" in red\" skipped: \"offline\""],
            ["\u{10065f}  Test \"counts skipped: \"zero\" by default\" skipped: \"no network", "try later\""]
        ] {
            let lines = [start] + skip + next
            XCTAssertEqual(TestReport(lines).finished.map(\.status), [.skipped, .passed], skip[0])
            XCTAssertFalse(TestRun.skippedAll([skipped] + lines), skip[0])
        }
    }

    /// The mark and the issue count agree with the timed outcome.
    func testATimedOutcomeMatchesItsIssueCounts() {
        for name in ["\"positive\"", "positive(_:) with 2 test cases"] {
            for (mark, ending, status) in [
                ("✔", "passed after 0.001 seconds.", "passed"),
                ("\u{100882}", "passed after 0.001 seconds with 1 known issue.", "passed"),
                ("✘", "failed after 0.001 seconds with 3 issues (including 2 known issues).", "failed"),
                ("✘", "failed after 0.001 seconds with 1 issues.", ""),
                ("✔", "passed after 0.001 seconds with 0 known issues.", ""),
                ("\u{100882}", "passed after 0.001 seconds with 2 known issue.", ""),
                ("✘", "failed after 0.001 seconds with 2 issues (including 2 known issues).", "")
            ] {
                let line = "\(mark) Test \(name) \(ending)"
                XCTAssertEqual(TestReport([line]).finished.map(\.status.rawValue), status.isEmpty ? [] : [status], line)
            }
        }
    }

    private let skipped = "Test Case '-[M.OptionalTests testOne]' skipped (0.001 seconds)."
    private let start = "\u{1007c8}  Test run started."
    private let known = "\u{100882}  Test \"multiple values\" with 2 test cases passed after 0.001 seconds with 2 known issues."

    /// A named test reports the number of cases between its name and its result.
    func testANamedParameterizedKnownPassBesideASkip() {
        let diagnostic = "\u{100882}  Test \"multiple values\" recorded a known issue with 1 argument value → 1 at Judgment5NativeTests.swift:16:50: Issue recorded"
        XCTAssertFalse(TestRun.ranAny([diagnostic]))
        XCTAssertFalse(TestRun.ranAny([diagnostic + " passed after 0.001 seconds with 1 known issue."]))
        XCTAssertTrue(TestRun.ranAny([known]), "the parameterized known pass disappeared")
        XCTAssertFalse(TestRun.skippedAll([skipped, start, diagnostic, known]), "only the XCTest skip survived")
        let single = "\u{100882}  Test \"one value\" with 1 test case passed after 0.001 seconds with 1 known issue."
        for pass in [single, known] {
            XCTAssertEqual(TestReport([skipped, start, diagnostic, pass]).finished.map(\.status), [.skipped, .passed])
        }
        let event = #"{"payload":{"kind":"testEnded","testID":"M.Cases/known(_:)/File.swift:16:2"}}"#
        XCTAssertEqual(TestReport([skipped, start, diagnostic, known], events: event).finished.map(\.status), [.skipped, .passed])
    }

    /// The complete native run still proves execution in the text fallback.
    func testAParameterizedPassDoesNotConsumeTheSummary() {
        let lines = [
            start, "\u{100135}  Testing Library Version: 2084", "\u{100135}  Target Platform: arm64e-apple-macos14.0",
            "\u{1007c8}  Suite Judgment5ParameterTests started.",
            "\u{1007c8}  Test \"positive\" started.",
            "\u{1007c8}  Test case passing 1 argument value → 1 to \"positive\" started.",
            "\u{1007c8}  Test case passing 1 argument value → 2 to \"positive\" started.",
            "\u{10105b}  Test \"positive\" with 2 test cases passed after 0.001 seconds.",
            "\u{10105b}  Suite Judgment5ParameterTests passed after 0.001 seconds.",
            "\u{10105b}  Test run with 1 test in 1 suite passed after 0.001 seconds."
        ]
        var reader = SwiftTestTranscript()
        let records = lines.compactMap { reader.read($0) }
        guard case .summary = records.last else { return XCTFail("missing summary") }
        XCTAssertEqual(TestReport(lines).finished.map(\.status), [.passed])
        XCTAssertTrue(TestRun.ranAny(lines), "both the parameterized pass and its summary disappeared")
        XCTAssertFalse(TestRun.skippedAll([skipped] + lines), "a passing run became all skipped")
    }

    /// A skip reason that spans two lines ends before the next test.
    func testAReasonCannotSwallowTheFollowingPass() {
        let lines = [start, "\u{10065f}  Test \"offline\" skipped: \"requires network", "try again later\"",
                     "\u{1007c8}  Test \"an ordinary pass\" started.",
                     "\u{10105b}  Test \"an ordinary pass\" passed after 0.001 seconds."]
        XCTAssertTrue(TestRun.ranAny(lines), "the skip reason swallowed the next pass")
        XCTAssertFalse(TestRun.skippedAll([skipped] + lines), "the next pass was lost beside an XCTest skip")
        XCTAssertEqual(TestReport(lines).finished.map(\.status), [.skipped, .passed])
    }

    /// A reason on an unnamed test owns its interior lines until the final quote.
    func testASkipReasonEndsBeforeTheNextResult() {
        let pass = "\u{10105b}  Test \"an ordinary pass\" passed after 0.001 seconds."
        let lines = ["\u{10065f}  Test offline() skipped: \"requires network", pass, "try again later\""]
        XCTAssertFalse(TestRun.ranAny(Array(lines.dropLast())))
        XCTAssertEqual(TestReport(lines + [pass]).finished.map(\.status), [.skipped, .passed])
    }

    /// The case count belongs to a complete result after the closing quote.
    func testACaseCountAloneCannotCloseAName() {
        for suffix in ["with 1 test case", "with x test cases passed after 1 seconds.",
                       "with 1 test cases passed after 1 seconds.", "with 2 test case passed after 1 seconds.",
                       "with 2 test cases passed after 1 seconds. tail", "with 2 test cases passed after 1.2.3 seconds."] {
            XCTAssertFalse(TestRun.ranAny(["✔ Test \"positive\" " + suffix]), suffix)
        }
        XCTAssertFalse(TestRun.ranAny(["✔ Test \"positive with 2 test cases passed after 1 seconds."]))
    }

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

    private static let cutShort = "swift test ended with status 132 after 2 of 3 tests: the runner itself ended. "
        + "The 1 left never ran, and it never said whether any of the 2 failed."

    /// A parallel run through a stand-in `swift` whose runner ends in the middle in each of its first `deaths`
    /// runs, and whose last test fails where `failing`: its status, what the tool said, and how often it ran.
    private func parallelRun(deaths: Int, failing: Bool = false) async throws -> (status: SuiteResult.Status, said: [String], runs: Int) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("runner-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let (swift, runs) = (root.appendingPathComponent("swift"), root.appendingPathComponent("runs"))
        try """
        #!/bin/sh
        echo run >> '\(runs.path)'
        echo '[1/3] Testing NotesTests.PageTests/testOne'
        echo '[2/3] Testing NotesTests.PageTests/testTwo'
        if [ "$(wc -l < '\(runs.path)')" -le \(deaths) ]; then exit 132; fi
        echo '[3/3] Testing NotesTests.PageTests/testThree'
        exit \(failing ? 1 : 0)

        """.write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let said = Gathered()
        let status = try await TestRun.status(
            .path(swift.path), ["test", "--package-path", root.path, "--parallel", "--filter", "PageTests"], .inherited,
            BuildReporter(output: said.add), scratch: .leased(BuildPermit(folder: root.appendingPathComponent("state"))),
            names: try TestFilter("PageTests"))
        let ran = try String(contentsOf: runs, encoding: .utf8).split(separator: "\n").count
        return (status, said.lines(of: .standardError), ran)
    }

    /// A parallel run whose runner ends in the middle has no verdict: the tool says where it stood and runs it
    /// again, and the whole run that follows is the verdict.
    /// Design: docs/design/tooling/tests.md#a-run-its-runner-ended
    func testARunItsRunnerEndedIsRunAgain() async throws {
        let ran = try await parallelRun(deaths: 1)
        XCTAssertEqual(ran.status, .passed)
        XCTAssertEqual(ran.runs, 2)
        XCTAssertEqual(ran.said, [Self.cutShort, "Running it again, 1 of 2: a run cut short has no verdict."])
    }

    /// A runner that ends in the middle every time fails the run after its last try, each end said.
    func testARunnerThatEndsEveryTimeFailsTheRun() async throws {
        let ran = try await parallelRun(deaths: 9)
        XCTAssertEqual(ran.status, .failed)
        XCTAssertEqual(ran.runs, 1 + TestRun.runsAgain)
        XCTAssertEqual(ran.said, [
            Self.cutShort, "Running it again, 1 of 2: a run cut short has no verdict.",
            Self.cutShort, "Running it again, 2 of 2: a run cut short has no verdict.",
            Self.cutShort,
        ])
    }

    /// A run that reached its last test and failed is a verdict: no test is run again for being red.
    func testARunThatFailedAtItsEndIsNotRunAgain() async throws {
        let ran = try await parallelRun(deaths: 0, failing: true)
        XCTAssertEqual(ran.status, .failed)
        XCTAssertEqual(ran.runs, 1)
        XCTAssertEqual(ran.said, [])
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
        XCTAssertFalse(TestRun.skippedAll(skipped + ["━ Test known() passed after 0.001 seconds with 1 known issue."]))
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
        XCTAssertEqual(report.finished.map(\.id), ["M.Cases/example()/File.swift:8:2"])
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
