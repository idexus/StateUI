// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

@MainActor
final class AppKitDatePickerViewTests: XCTestCase {
    /// The range is AppKit's field's, and a day past it stands at its end.
    @MainActor
    func testADayPastTheRangeStandsAtItsEnd() {
        let picker = AppKitDatePickerView()

        picker.setRange(earliest: LocalDate(year: 2020, month: 1, day: 1), latest: LocalDate(year: 2026, month: 12, day: 31))
        picker.setDate(LocalDate(year: 2027, month: 1, day: 1))

        XCTAssertEqual(picker.date, LocalDate(year: 2026, month: 12, day: 31))
        XCTAssertEqual(picker.earliestForTesting, LocalDate(year: 2020, month: 1, day: 1))
        XCTAssertEqual(picker.latestForTesting, LocalDate(year: 2026, month: 12, day: 31))
        XCTAssertEqual(picker.datePickerElements, .yearMonthDay)
    }

    /// A range narrowed under the day shown moves the day within it.
    @MainActor
    func testARangeNarrowedMovesTheDayShownWithinIt() {
        let picker = AppKitDatePickerView()
        picker.setDate(LocalDate(year: 2026, month: 9, day: 16))

        picker.setRange(earliest: nil, latest: LocalDate(year: 2026, month: 6, day: 30))

        XCTAssertEqual(picker.date, LocalDate(year: 2026, month: 6, day: 30))
    }

    /// A day not in the calendar leaves the day shown.
    @MainActor
    func testADayNotInTheCalendarLeavesTheDayShown() {
        let picker = AppKitDatePickerView()
        picker.setDate(LocalDate(year: 2026, month: 2, day: 28))

        picker.setDate(LocalDate(year: 2026, month: 2, day: 31))

        XCTAssertEqual(picker.date, LocalDate(year: 2026, month: 2, day: 28))
    }

    /// A day is of no zone: the field counts at UTC, never in the device's own, whose clock may never have shown it - Samoa
    /// left out 30 December 2011, which the field there turned into the 31st.
    @MainActor
    func testADayStandsInNoZone() {
        let picker = AppKitDatePickerView()
        picker.setDate(LocalDate(year: 2011, month: 12, day: 30))
        XCTAssertEqual(picker.date, LocalDate(year: 2011, month: 12, day: 30))
        XCTAssertEqual(picker.timeZone?.secondsFromGMT(), 0)
        XCTAssertEqual(picker.calendar?.timeZone.secondsFromGMT(), 0)
    }

    /// The program's day is heard by nobody; the user's is told once.
    @MainActor
    func testTheProgramsDayIsSilentAndTheUsersToldOnce() {
        let picker = AppKitDatePickerView()
        var told: [LocalDate] = []
        picker.onChosen = { told.append($0) }
        picker.setDate(LocalDate(year: 2026, month: 8, day: 2))

        XCTAssertTrue(told.isEmpty)
        picker.chooseForTesting(LocalDate(year: 2026, month: 9, day: 15))

        XCTAssertEqual(told, [LocalDate(year: 2026, month: 9, day: 15)])
    }

    /// The day a user picks reaches the page's `onDateChanged`.
    @MainActor
    func testADayTheUserPicksReachesTheDateHandler() throws {
        let days = Received<LocalDate>()
        let host = AppKitRuntime.running {
            DatePicker(LocalDate(year: 2026, month: 8, day: 2))
                .onDateChanged { days.values.append($0) }
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.nativeViews(AppKitDatePickerView.self).first)

        picker.chooseForTesting(LocalDate(year: 2026, month: 9, day: 15))

        XCTAssertEqual(days.values, [LocalDate(year: 2026, month: 9, day: 15)])
    }

    /// A date picker's earliest and latest day bound its native field, and the day it shows is held between them.
    @MainActor
    func testADatePickersRangeBoundsItsNativeField() throws {
        let host = AppKitRuntime.running {
            DatePicker(LocalDate(year: 2027, month: 1, day: 1))
                .minimum(LocalDate(year: 2020, month: 1, day: 1))
                .maximum(LocalDate(year: 2026, month: 12, day: 31))
        }
        defer { host.finish() }
        let picker = try XCTUnwrap(host.nativeViews(AppKitDatePickerView.self).first)

        XCTAssertEqual(picker.earliestForTesting, LocalDate(year: 2020, month: 1, day: 1))
        XCTAssertEqual(picker.latestForTesting, LocalDate(year: 2026, month: 12, day: 31))
        XCTAssertEqual(picker.date, LocalDate(year: 2026, month: 12, day: 31))
    }
}

#endif
