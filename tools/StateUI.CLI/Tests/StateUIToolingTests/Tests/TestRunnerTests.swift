// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if !os(Windows)
import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// A package's suite run with a stand-in for SwiftPM that writes what it was asked.
final class TestRunnerTests: XCTestCase {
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
        return (ran.passed, try String(contentsOf: asked, encoding: .utf8))
    }

    /// An application built as an AppKit head enables its trait, in a scratch folder of its own; every other package
    /// runs as plain Swift.
    func testAnAppKitBuildEnablesItsTraitAndKeepsItsOwnFolder() async throws {
        let package = URL(fileURLWithPath: "/Projects/Notes")
        let appKit = try await run(TestSuiteDescription(
            id: "Notes", detail: "", kind: .package, packageUri: FileURI.string(package), host: .appkit), says: "Executed 1 test")
        XCTAssertTrue(appKit.passed)
        XCTAssertEqual(appKit.asked, "test --package-path /Projects/Notes --traits AppKit --scratch-path /Projects/Notes/.build/appkit\n")

        let plain = try await run(TestSuiteDescription(
            id: "Notes", detail: "", kind: .package, packageUri: FileURI.string(package)), says: "Executed 1 test")
        XCTAssertEqual(plain.asked, "test --package-path /Projects/Notes\n")
    }

    /// A run `filter`ed runs only the tests the filter matches.
    func testAFilteredRunAsksForItsTestsAlone() async throws {
        let filtered = try await run(TestSuiteDescription(
            id: "Notes", detail: "", kind: .package, packageUri: "file:///Projects/Notes"), says: "Executed 1 test", filter: "NotesTests")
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
        XCTAssertEqual(ReportedTest.outcomes(in: ["✘ Test broken() failed after 0.002 seconds with 1 issue."]), ["failed"])
    }
}
#endif
