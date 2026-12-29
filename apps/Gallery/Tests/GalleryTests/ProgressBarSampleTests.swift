// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

@MainActor
final class ProgressBarSampleTests: XCTestCase {
    func testEachStepMovesTheIndicatorsInOppositeDirections() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { ProgressBarSample() }
        let stepper = try window.element("progressBar.done")
        let completed = try window.element("progressBar.completed")
        let remaining = try window.element("progressBar.remaining")
        for (up, done) in [(true, 0.8), (false, 0.6), (false, 0.4)] {
            #if !APPKIT
            let previous = try XCTUnwrap(completed.value(ProgressBarContract.progress))
            #endif
            try stepper.send(.step(up: up))
            try await window.flush()
            #if !APPKIT
            try await clock.advance(by: .milliseconds(100))
            let current = try XCTUnwrap(completed.value(ProgressBarContract.progress))
            XCTAssertGreaterThan(current, min(previous, done))
            XCTAssertLessThan(current, max(previous, done))
            XCTAssertEqual(try XCTUnwrap(remaining.value(ProgressBarContract.progress)), 1 - current, accuracy: 1e-6)
            try await clock.advance(by: .milliseconds(100))
            #endif
            XCTAssertEqual(try XCTUnwrap(completed.value(ProgressBarContract.progress)), done, accuracy: 1e-6)
            XCTAssertEqual(try XCTUnwrap(remaining.value(ProgressBarContract.progress)), 1 - done, accuracy: 1e-6)
        }
        try await window.close()
    }
}
