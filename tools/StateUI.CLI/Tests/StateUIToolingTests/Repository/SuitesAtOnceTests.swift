// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import Synchronization
import XCTest

/// A plan's suites run at once: as many as the machine carries, each told whole in the plan's order, none stopping
/// another.
final class SuitesAtOnceTests: XCTestCase {
    private typealias Phase = SuiteResult.Phase

    /// ONE RULE READ FROM THE MACHINE: a suite at once for every two processors and for every four gigabytes of
    /// memory, whichever are fewer, and never none - a suite's build and tests took some 3.5 GB where three ran at
    /// once on six processors.
    func testTheMachineSaysHowManySuitesRunAtOnce() {
        let gigabyte: UInt64 = 1 << 30
        XCTAssertEqual(SuitesAtOnce.count(processors: 10, memory: 64 * gigabyte), 5)
        XCTAssertEqual(SuitesAtOnce.count(processors: 6, memory: 16 * gigabyte), 3)
        XCTAssertEqual(SuitesAtOnce.count(processors: 6, memory: 7397 << 20), 1, "a guest of 8 GB runs them in turn, not into its swap")
        XCTAssertEqual(SuitesAtOnce.count(processors: 6, memory: 11800 << 20), 2, "and of 12 GB two")
        XCTAssertEqual(SuitesAtOnce.count(processors: 4, memory: 16 * gigabyte), 2)
        XCTAssertEqual(SuitesAtOnce.count(processors: 2, memory: 4 * gigabyte), 1)
        XCTAssertEqual(SuitesAtOnce.count(processors: 16, memory: 8 * gigabyte), 2, "memory bounds it")
        XCTAssertEqual(SuitesAtOnce.count(processors: 1, memory: gigabyte), 1, "never none")
    }

    /// AS MANY AT ONCE AS THE BOUND, NO MORE: of five suites under a bound of three, three stand running together -
    /// each stays until two more stand beside it, or a moment where none comes - and their phases keep their order.
    func testSuitesRunAtOnceUpToTheBound() async throws {
        let running = Mutex((now: 0, most: 0))
        let suites: [SuitesAtOnce.Suite] = (0..<5).map { index in
            ("s\(index)", { _ in
                running.withLock { $0.now += 1; $0.most = max($0.most, $0.now) }
                let deadline = ContinuousClock.now + .milliseconds(500)
                while running.withLock({ $0.now }) < 3, ContinuousClock.now < deadline {
                    try await Task.sleep(for: .milliseconds(2))
                }
                try await Task.sleep(for: .milliseconds(20))
                running.withLock { $0.now -= 1 }
                return [Phase(name: "s\(index)", passed: true)]
            })
        }

        let phases = try await SuitesAtOnce.run(suites, atOnce: 3, reporter: BuildReporter())

        XCTAssertEqual(running.withLock { $0.most }, 3)
        XCTAssertEqual(phases.map(\.name), ["s0", "s1", "s2", "s3", "s4"])
    }

    /// EACH SUITE IS TOLD WHOLE, IN THE PLAN'S ORDER: the first still running speaks as it goes; one after it is kept
    /// until those before it have ended - only that it ended, and how, is said at once.
    func testEachSuiteIsToldWholeInItsOrder() async throws {
        let told = Mutex<[String]>([])
        let reporter = BuildReporter(
            progress: { line in told.withLock { $0.append("stateui: \(line)") } },
            output: { line in told.withLock { $0.append(line.text) } })
        let suites: [SuitesAtOnce.Suite] = [
            ("first", { said in
                said.output(ProcessOutput(stream: .standardOutput, text: "first 1"))
                // Until the second has said its line and ended, or a moment where it never runs beside this one.
                let deadline = ContinuousClock.now + .seconds(2)
                while !told.withLock({ $0.contains { $0.hasPrefix("stateui: second passed") } }), ContinuousClock.now < deadline {
                    try await Task.sleep(for: .milliseconds(2))
                }
                said.output(ProcessOutput(stream: .standardOutput, text: "first 2"))
                return [Phase(name: "first", passed: true)]
            }),
            ("second", { said in
                // It ends once the first has said its first line: the order told is then the plan's alone, whichever
                // the machine started first.
                let deadline = ContinuousClock.now + .seconds(10)
                while !told.withLock({ $0.contains("first 1") }), ContinuousClock.now < deadline {
                    try await Task.sleep(for: .milliseconds(2))
                }
                said.output(ProcessOutput(stream: .standardOutput, text: "second 1"))
                return [Phase(name: "second", passed: true)]
            }),
        ]

        _ = try await SuitesAtOnce.run(suites, atOnce: 2, reporter: reporter)

        XCTAssertEqual(
            told.withLock { $0 }.map { $0.replacing(#/ in [0-9]+ s$/#, with: "") },
            ["stateui: suite first", "first 1", "stateui: second passed", "first 2", "stateui: first passed",
             "stateui: suite second", "second 1"])
    }

    /// A SUITE THAT FAILS OR THROWS STOPS NO OTHER, one at a time and at once alike: the one that threw stands as
    /// failed, what it threw said, and the suites after it run.
    func testASuiteThatFailsOrThrowsStopsNoOther() async throws {
        let said = Gathered()
        let suites: [SuitesAtOnce.Suite] = [
            ("fails", { _ in [Phase(name: "fails", passed: false)] }),
            ("throws", { _ in throw ToolingError(.toolFailed, "the compiler stopped") }),
            ("passes", { _ in [Phase(name: "passes", passed: true)] }),
        ]
        for atOnce in [1, 3] {
            let phases = try await SuitesAtOnce.run(suites, atOnce: atOnce, reporter: BuildReporter(output: said.add))
            XCTAssertEqual(
                phases,
                [Phase(name: "fails", passed: false), Phase(name: "throws failed", passed: false), Phase(name: "passes", passed: true)],
                "\(atOnce) at once")
        }
        XCTAssertEqual(said.lines(of: .standardError).filter { $0.contains("the compiler stopped") }.count, 2)
    }

    /// A SUITE ANSWERING NO PHASE LEAVES ITS PLACE: the suite after it runs, under a bound of one too.
    func testASuiteAnsweringNoPhaseLeavesItsPlace() async throws {
        let suites: [SuitesAtOnce.Suite] = [("none", { _ in [] }), ("one", { _ in [Phase(name: "one", passed: true)] })]

        let phases = try await SuitesAtOnce.run(suites, atOnce: 1, reporter: BuildReporter())

        XCTAssertEqual(phases.map(\.name), ["one"])
    }

    /// A PLAN CANCELLED STOPS ITS SUITES: the run throws `CancellationError`, and no suite goes on.
    func testACancelledPlanStopsItsSuites() async throws {
        let ended = Mutex(0)
        let suites: [SuitesAtOnce.Suite] = (0..<3).map { index in
            ("s\(index)", { _ in
                defer { ended.withLock { $0 += 1 } }
                try await Task.sleep(for: .seconds(30))
                return []
            })
        }
        let plan = Task { try await SuitesAtOnce.run(suites, atOnce: 2, reporter: BuildReporter()) }
        try await Task.sleep(for: .milliseconds(100))
        plan.cancel()
        let started = ContinuousClock.now
        do {
            _ = try await plan.value
            XCTFail("the plan ran on")
        } catch {
            XCTAssertTrue(error is CancellationError, "\(error)")
        }
        XCTAssertLessThan(ContinuousClock.now - started, .seconds(5))
        XCTAssertEqual(ended.withLock { $0 }, 2, "the two that had begun ended; the third never began")
    }
}
