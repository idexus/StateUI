// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// What handlers threw uncaught is kept for a test's window once asked, with the run each descends from, and given
/// once to the mark the run began after.
@MainActor
final class HandlerFailuresTests: XCTestCase {
    func testNothingIsKeptBeforeItIsAskedFor() {
        var failures = HandlerFailures()

        failures.heard("the draft could not be saved", from: 4)

        XCTAssertEqual(failures.take(since: 0), [])
    }

    func testAFailureIsGivenOnceToTheMarkItsRunBeganAfter() {
        var failures = HandlerFailures()
        failures.keep()
        failures.heard("begun before", from: 3)
        failures.heard("first", from: 5)
        failures.heard("second", from: 6)

        XCTAssertEqual(failures.take(since: 4), ["first", "second"])
        XCTAssertEqual(failures.take(since: 4), [], "given once")
        XCTAssertEqual(failures.take(since: 0), [], "what a run begun before threw is forgotten with them")
    }

    func testAFailureOutsideEveryRunIsNoActs() {
        var failures = HandlerFailures()
        failures.keep()

        failures.heard("no run's", from: nil)

        XCTAssertEqual(failures.take(since: 0), [])
    }

    /// A handler's error is kept with the origin of the run it threw in: the one a wait after an act counts.
    func testAReportedErrorCarriesTheRunItThrewIn() {
        HostBoundary.keepHandlerFailures()
        let mark = HostBoundary.runsBegun
        let run = HandlerRun()

        HandlerRun.$current.withValue(run) { Renderer.shared.report(Refused()) }
        Renderer.shared.report(Refused())
        _ = Renderer.shared.takeActCalls()

        XCTAssertEqual(run.origin, mark + 1)
        XCTAssertEqual(HostBoundary.takeHandlerFailures(since: mark), ["the draft could not be saved"])
    }
}

private struct Refused: Error, CustomStringConvertible {
    let description = "the draft could not be saved"
}
