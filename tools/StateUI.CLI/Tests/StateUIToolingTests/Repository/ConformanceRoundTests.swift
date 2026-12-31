// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import Synchronization
import XCTest

/// A conformance round over parts that stand in for its hosts: the hosts at once, the documents once.
final class ConformanceRoundTests: XCTestCase {
    private typealias Phase = SuiteResult.Phase
    private typealias Part = ConformanceRun.Part

    /// How often a round asked for the documents.
    private final class Documents: Sendable {
        private let asked = Mutex(0)
        var count: Int { asked.withLock { $0 } }

        func phase(_: BuildReporter) -> Phase {
            asked.withLock { $0 += 1 }
            return Phase(name: "documents rendered", passed: true)
        }
    }

    private func phases(of parts: [Part], atOnce: Int = 4, documents: Documents) async throws -> [Phase] {
        try await ConformanceRun.phases(of: parts, atOnce: atOnce, documents: documents.phase, reporter: BuildReporter())
    }

    /// THE HOSTS RUN AT ONCE AND THE DOCUMENTS ARE WORKED ONCE, AFTER THEM: two hosts stand running together - each
    /// stays until the other stands beside it, or a moment where it never comes - each one's phases under its host.
    func testTheHostsRunAtOnceThenTheDocumentsOnce() async throws {
        let running = Mutex(0)
        let together = Mutex(false)
        let documents = Documents()
        let parts = [HostFamily.appkit, .uikit].map { host in
            Part(host: host) { _ in
                running.withLock { $0 += 1 }
                for _ in 0..<100 where running.withLock({ $0 }) < 2 { try await Task.sleep(for: .milliseconds(20)) }
                if running.withLock({ $0 }) == 2 { together.withLock { $0 = true } }
                XCTAssertEqual(documents.count, 0, "the documents wait for every host")
                return [Phase(name: "tests", passed: true)]
            }
        }
        let phases = try await phases(of: parts, documents: documents)
        XCTAssertTrue(together.withLock { $0 }, "the hosts ran one after another")
        XCTAssertEqual(phases.map(\.name), ["host:appkit tests", "host:uikit tests", "documents rendered"])
        XCTAssertEqual(documents.count, 1)
    }

    /// A HOST THAT FAILS OR THROWS STOPS NONE, AND THE DOCUMENTS ARE STILL WORKED: what the others recorded is in
    /// the marks, and a document left behind them would fail the repository's own tests.
    func testAHostThatFailsOrThrowsStopsNoneAndTheDocumentsAreStillWorked() async throws {
        let documents = Documents()
        let parts = [
            Part(host: .appkit) { _ in throw ToolingError(.toolFailed, "the build broke") },
            Part(host: .uikit) { _ in [Phase(name: "tests", passed: false)] },
            Part(host: .android) { _ in [Phase(name: "tests", passed: true), Phase(name: "marks android recorded", passed: true)] },
        ]
        let phases = try await phases(of: parts, documents: documents)
        XCTAssertEqual(phases.map(\.name), [
            "host:appkit failed", "host:uikit tests", "host:android tests", "host:android marks android recorded", "documents rendered",
        ])
        XCTAssertEqual(phases.map(\.status), [.failed, .failed, .passed, .passed, .passed])
        XCTAssertEqual(documents.count, 1)
    }

    /// WHERE EVERY HOST STANDS FRESH NOTHING IS WORKED, the documents neither; a fresh host beside one that ran is
    /// said in its place, and the documents follow.
    func testAFreshHostRunsNothingAndARoundOfFreshHostsLeavesTheDocuments() async throws {
        let fresh = Documents()
        let none = try await phases(of: [Part(host: .appkit, run: nil), Part(host: .web, run: nil)], documents: fresh)
        XCTAssertEqual(none, [Phase(name: "host:appkit every family fresh", passed: true), Phase(name: "host:web every family fresh", passed: true)])
        XCTAssertEqual(fresh.count, 0)

        let mixed = Documents()
        let some = try await phases(
            of: [Part(host: .appkit, run: nil), Part(host: .uikit) { _ in [Phase(name: "tests", passed: true)] }], documents: mixed)
        XCTAssertEqual(some.map(\.name), ["host:appkit every family fresh", "host:uikit tests", "documents rendered"])
        XCTAssertEqual(mixed.count, 1)
    }

    /// ONE HOST'S ROUND IS THE SAME ROUND: its phases under its host, then the documents.
    func testOneHostsRoundHasTheSamePhases() async throws {
        let documents = Documents()
        let phases = try await phases(of: [Part(host: .web) { _ in [Phase(name: "tests in a browser", passed: true)] }], documents: documents)
        XCTAssertEqual(phases.map(\.name), ["host:web tests in a browser", "documents rendered"])
        XCTAssertEqual(documents.count, 1)
    }

    /// A ROUND WHOSE ASKER KEEPS THE DOCUMENTS WORKS NONE: its hosts' phases alone.
    func testARoundAskedForTheFamiliesAloneWorksNoDocuments() async throws {
        let phases = try await ConformanceRun.phases(
            of: [Part(host: .gtk) { _ in [Phase(name: "tests", passed: true)] }], atOnce: 2, documents: nil, reporter: BuildReporter())
        XCTAssertEqual(phases, [Phase(name: "host:gtk tests", passed: true)])
    }

    /// A CANCELLED ROUND WORKS NO DOCUMENTS: it throws as cancelled.
    func testACancelledRoundLeavesTheDocuments() async throws {
        let documents = Documents()
        let started = Mutex(false)
        let round = Task {
            try await ConformanceRun.phases(
                of: [Part(host: .appkit) { _ in
                    started.withLock { $0 = true }
                    try await Task.sleep(for: .seconds(30))
                    return []
                }], atOnce: 2, documents: documents.phase, reporter: BuildReporter())
        }
        for _ in 0..<200 where !started.withLock({ $0 }) { try await Task.sleep(for: .milliseconds(10)) }
        round.cancel()
        do {
            _ = try await round.value
            XCTFail("a cancelled round answered")
        } catch is CancellationError {}
        XCTAssertEqual(documents.count, 0)
    }

    /// WHAT ANOTHER MACHINE ANSWERED OF A HOST is said under that host: its own phases by their names, what else it
    /// did - the documents of its copy - as its copy's, so the round's own documents are told apart.
    func testAnotherMachinesPhasesAreSaidAsItsCopys() {
        let answered = [Phase(name: "host:gtk tests", status: .skipped), Phase(name: "documents rendered", passed: false)]
        XCTAssertEqual(RemoteWork.phases(answered, of: .gtk, on: "Ubuntu"), [
            Phase(name: "tests", status: .skipped), Phase(name: "documents rendered in Ubuntu's copy", passed: false),
        ])
    }
}
