// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// Suites run at once - a plan's, the hosts of a conformance round: as many as the machine carries, each told whole
/// in their order, none stopping another.
/// Design: docs/design/tooling/repository.md#a-plan
enum SuitesAtOnce {
    /// A suite: its id, and its run answering its phases, saying what it does through the reporter it is handed.
    typealias Suite = (id: String, run: @Sendable (BuildReporter) async throws -> [SuiteResult.Phase])

    /// How many suites a machine of `processors` and `memory` bytes runs at once: one for every two processors and
    /// for every four gigabytes, whichever are fewer, and never none.
    static func count(processors: Int, memory: UInt64) -> Int {
        max(1, min(processors / 2, Int(memory >> 32)))
    }

    /// How many suites this machine runs at once.
    static var here: Int {
        count(processors: ProcessInfo.processInfo.activeProcessorCount, memory: ProcessInfo.processInfo.physicalMemory)
    }

    /// Runs `suites`, `atOnce` of them at a time in their order, and answers their phases in that order. A suite that
    /// throws stands as failed, what it threw said; only a cancelled run throws, `CancellationError`.
    static func run(_ suites: [Suite], atOnce: Int, reporter: BuildReporter) async throws -> [SuiteResult.Phase] {
        let report = OrderedReport(count: suites.count, reporter: reporter)
        var phases = [[SuiteResult.Phase]](repeating: [], count: suites.count)
        try await withThrowingTaskGroup(of: (Int, [SuiteResult.Phase]).self) { group in
            var (next, running) = (0, 0)
            while next < suites.count || running > 0 {
                if next < suites.count, running < max(1, atOnce) {
                    let (index, suite) = (next, suites[next])
                    (next, running) = (next + 1, running + 1)
                    group.addTask { (index, try await ran(suite, at: index, report)) }
                } else if let (index, ran) = try await group.next() {
                    (phases[index], running) = (ran, running - 1)
                }
            }
        }
        return phases.flatMap { $0 }
    }

    /// The phases of `suite` run to its end, its words said through `report` and its end noticed at once.
    private static func ran(_ suite: Suite, at index: Int, _ report: OrderedReport) async throws -> [SuiteResult.Phase] {
        defer { report.ended(index) }
        let said = report.reporter(of: index)
        let started = ContinuousClock.now
        said.progress("suite \(suite.id)")
        var phases: [SuiteResult.Phase]
        do {
            phases = try await suite.run(said)
            try Task.checkCancellation()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            said.output(ProcessOutput(stream: .standardError, text: "\(suite.id) failed: \((error as? ToolingError)?.message ?? "\(error)")"))
            phases = [SuiteResult.Phase(name: "\(suite.id) failed", passed: false)]
        }
        let seconds = (ContinuousClock.now - started).components.seconds
        let status = SuiteResult(suite: suite.id, phases: phases).status
        report.notice("\(suite.id) \(status.label) in \(seconds) s")
        return phases
    }
}
