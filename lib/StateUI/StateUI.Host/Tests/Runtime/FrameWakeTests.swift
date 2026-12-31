// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@testable import StateUIHost

/// The one wake a reading held back by its cadence waits by: fired by its own sleep, once, and never once it is
/// let go or armed for another time.
@MainActor
final class FrameWakeTests: XCTestCase {
    /// Waits, a few milliseconds a step and two seconds at most, until `done` holds.
    private func wait(until done: () -> Bool) async throws {
        for _ in 0..<400 {
            guard !done() else { break }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    /// ITS OWN SLEEP FIRES IT: armed for a time some milliseconds on, it runs what it was armed with, once, with
    /// nobody firing it by hand - and stands unarmed after.
    func testItsOwnSleepFiresItOnce() async throws {
        let wake = FrameWake()
        var fired = 0

        wake.arm(at: 1_030, from: 1_000) { fired += 1 }
        XCTAssertEqual(wake.time, 1_030)
        XCTAssertEqual(fired, 0, "it fired as it was armed")

        try await wait { fired > 0 }
        XCTAssertEqual(fired, 1)
        XCTAssertNil(wake.time)

        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(fired, 1, "it fired a second time")
    }

    /// LET GO, IT NEVER FIRES; ARMED FOR ANOTHER TIME, THE FIRST IS FORGOTTEN: only what it is armed with last
    /// runs.
    func testADeadlineLetGoOrArmedAgainForgetsWhatItWaitedFor() async throws {
        let wake = FrameWake()
        var fired: [String] = []

        wake.arm(at: 1_020, from: 1_000) { fired.append("let go") }
        wake.cancel()
        XCTAssertNil(wake.time)

        wake.arm(at: 1_020, from: 1_000) { fired.append("first") }
        wake.arm(at: 1_040, from: 1_000) { fired.append("second") }
        XCTAssertEqual(wake.time, 1_040)

        try await wait { !fired.isEmpty }
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(fired, ["second"])
    }

    /// ARMED AGAIN FOR THE SAME TIME IT GOES ON WAITING: the sleep is not begun again, and it fires once.
    func testArmedAgainForTheSameTimeItGoesOnWaiting() async throws {
        let wake = FrameWake()
        var fired = 0

        wake.arm(at: 1_030, from: 1_000) { fired += 1 }
        wake.arm(at: 1_030, from: 1_025) { fired += 100 }

        try await wait { fired > 0 }
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(fired, 1, "armed again for the same time, it took the later arming's act or fired twice")
    }
}
