// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A sheet pulled down by a finger: where it stands under it, and whether its lift closes it.
@MainActor
final class SheetPullTests: XCTestCase {
    /// A SHEET PULLED STANDS UNDER THE FINGER, never above its place: a finger going up past where it went down holds
    /// the sheet there.
    func testASheetPulledStandsUnderTheFingerNeverAboveItsPlace() {
        var pull = SheetPull(height: 800)
        XCTAssertEqual(pull.moved(to: 40, at: 0), 40)
        XCTAssertEqual(pull.moved(to: -30, at: 16), 0, "above its place: held at it")
    }

    /// A SHEET PULLED PAST A QUARTER OF ITS HEIGHT CLOSES, and one let go short of it, slowly, stays.
    func testASheetPulledPastAQuarterOfItsHeightCloses() {
        var far = SheetPull(height: 800)
        for (step, at) in [(80.0, 0.0), (160, 300), (220, 600), (230, 900)] { _ = far.moved(to: step, at: at) }
        XCTAssertTrue(far.closes(at: 1_200), "230 of 800, past a quarter (200)")

        var short = SheetPull(height: 800)
        for (step, at) in [(40.0, 0.0), (80, 300), (100, 600), (100, 900)] { _ = short.moved(to: step, at: at) }
        XCTAssertFalse(short.closes(at: 1_200), "100 of 800, let go still")
    }

    /// A SHEET THROWN DOWN CLOSES short of a quarter, as a view thrown away is let go; a small sheet closes by 80
    /// points at the least.
    func testASheetThrownDownClosesShortOfAQuarter() {
        var thrown = SheetPull(height: 800)
        for (step, at) in [(20.0, 0.0), (60, 16), (100, 32), (140, 48)] { _ = thrown.moved(to: step, at: at) }
        XCTAssertTrue(thrown.closes(at: 48), "thrown at 2,500 points a second")
        XCTAssertEqual(SheetPull(height: 200).rule.threshold, 80)
    }
}
