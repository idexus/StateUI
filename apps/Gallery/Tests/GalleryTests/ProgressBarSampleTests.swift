// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

@MainActor
final class ProgressBarSampleTests: XCTestCase {
    func testEachStepGivesBothIndicatorsTheirFinalFractionImmediately() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { ProgressBarSample() }
        let stepper = try window.element("progressBar.done")
        for (up, done) in [(true, 0.8), (false, 0.6), (false, 0.4)] {
            try stepper.send(.step(up: up))
            try await window.flush()
            for (name, value) in [("completed", done), ("remaining", 1 - done)] {
                let bar = try window.element("progressBar." + name)
                XCTAssertEqual(try XCTUnwrap(bar.value(ProgressBarContract.progress)), value, accuracy: 1e-6)
            }
        }
        try await window.close()
    }
}
