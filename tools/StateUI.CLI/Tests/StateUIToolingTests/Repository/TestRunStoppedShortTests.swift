// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import StateUITooling
import XCTest

/// What the tool says of a parallel run whose runner ended before its last test.
/// Design: docs/design/tooling/tests.md#a-run-its-runner-ended
final class TestRunStoppedShortTests: XCTestCase {
    private let two = ["[1/3] Testing NotesTests.PageTests/testOne", "[2/3] Testing NotesTests.PageTests/testTwo"]

    /// The runner's status, as its system names it, and where the run stood.
    func testARunnerEndedInTheMiddleIsNamedWithItsStatusAndItsPlace() {
        let crashed = ProcessResult(termination: .exited(0xC000_001D))
        XCTAssertEqual(
            TestRun.stoppedShort(crashed, TestReport(two)),
            "swift test ended with status 0xC000001D after 2 of 3 tests: the runner itself ended. "
                + "The 1 left never ran, and it never said whether any of the 2 failed.")
        let status = TestRun.stoppedShort(ProcessResult(termination: .exited(1)), TestReport(two))
        XCTAssertEqual(status?.hasPrefix("swift test ended with status 1 after 2 of 3 tests"), true)
        let signal = TestRun.stoppedShort(ProcessResult(termination: .signaled(4)), TestReport(two))
        XCTAssertEqual(signal?.hasPrefix("swift test ended by signal 4 after 2 of 3 tests"), true)
    }

    /// A status a system hands signed reads as the same number.
    func testASignedStatusReadsAsItsUnsignedNumber() {
        let signed = ProcessResult(termination: .exited(Int(Int32(bitPattern: 0xC000_001D))))
        XCTAssertEqual(
            TestRun.stoppedShort(signed, TestReport(two))?.hasPrefix("swift test ended with status 0xC000001D "), true)
    }

    /// A run that reached its last test says its failures itself, as does a run with no counter.
    func testARunThatReachedItsLastTestIsNotNamed() {
        let failed = ProcessResult(termination: .exited(1))
        XCTAssertNil(TestRun.stoppedShort(failed, TestReport(two + ["[3/3] Testing NotesTests.PageTests/testThree"])))
        XCTAssertNil(TestRun.stoppedShort(failed, TestReport(["Test Case 'PageTests.testOne' failed (0.1 seconds)"])))
    }

    /// The counter that counts is the furthest one, whatever order the lines came in.
    func testTheFurthestCounterIsWhereTheRunStood() {
        let report = TestReport(two.reversed())
        XCTAssertEqual(report.progress?.reached, 2)
        XCTAssertEqual(report.progress?.total, 3)
    }

    /// A run the tool stopped is the tool's own word, said where it stops it.
    func testARunTheToolStoppedIsNotNamed() {
        let stopped = ProcessResult(termination: .signaled(15), stop: .timeout)
        XCTAssertNil(TestRun.stoppedShort(stopped, TestReport(two)))
    }
}
