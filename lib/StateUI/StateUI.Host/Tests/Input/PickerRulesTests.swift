// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A day and a time a picker holds, and who opened what it shows, the same on every host.
@MainActor
final class PickerRulesTests: XCTestCase {
    /// A day that is not in the calendar is refused; one past the range stands at its end; the ends stand in order.
    func testADayStandsInTheCalendarAndInItsRange() {
        let day = { (year: Int, month: Int, day: Int) in LocalDate(year: year, month: month, day: day) }
        XCTAssertNil(CalendarArithmetic.held(day(2026, 2, 31), earliest: nil, latest: nil), "February 31st")
        XCTAssertNil(CalendarArithmetic.held(day(2026, 13, 1), earliest: nil, latest: nil), "a thirteenth month")
        XCTAssertNil(CalendarArithmetic.held(day(2026, 2, 29), earliest: nil, latest: nil), "no leap year")
        XCTAssertEqual(CalendarArithmetic.held(day(2024, 2, 29), earliest: nil, latest: nil), day(2024, 2, 29))
        XCTAssertNil(CalendarArithmetic.held(day(1900, 2, 29), earliest: nil, latest: nil), "a century")
        XCTAssertEqual(CalendarArithmetic.held(day(2000, 2, 29), earliest: nil, latest: nil), day(2000, 2, 29))

        let june = day(2026, 6, 1), october = day(2026, 10, 1)
        XCTAssertEqual(CalendarArithmetic.held(day(2026, 1, 5), earliest: june, latest: october), june)
        XCTAssertEqual(CalendarArithmetic.held(day(2026, 12, 5), earliest: june, latest: october), october)
        XCTAssertEqual(CalendarArithmetic.held(day(2026, 9, 25), earliest: october, latest: june), day(2026, 9, 25))
        XCTAssertTrue(CalendarArithmetic.range(october, june) == (june, october))
        XCTAssertTrue(CalendarArithmetic.range(nil, june) == (nil, june))
        XCTAssertTrue(CalendarArithmetic.range(day(2026, 2, 30), june) == (nil, june), "an end not in the calendar")
    }

    /// The day asked for stays as the range moves over it, the tree's and the user's alike; one not in the calendar, or none,
    /// asks for nothing.
    func testTheDayAskedForComesBackAsTheRangeOpens() {
        let day = { LocalDate(year: 2026, month: 6, day: $0) }
        var held = HeldDay()
        XCTAssertNil(held.shown, "nothing asked for yet")
        held.ask(day(24))
        XCTAssertTrue(held.bound(earliest: nil, latest: day(10)))
        XCTAssertEqual(held.shown, day(10), "held at the range's end")
        XCTAssertFalse(held.bound(earliest: nil, latest: day(10)), "the same range")
        held.bound(earliest: day(30), latest: day(12))
        XCTAssertEqual(held.shown, day(24), "within the ends in order")
        held.ask(nil)
        held.ask(LocalDate(year: 2026, month: 6, day: 31))
        XCTAssertEqual(held.shown, day(24), "none and no day of the calendar ask for nothing")

        XCTAssertEqual(held.pick(day(14)), day(14))
        held.bound(earliest: day(20), latest: nil)
        XCTAssertEqual(held.shown, day(20))
        held.bound(earliest: nil, latest: nil)
        XCTAssertEqual(held.shown, day(14), "the user's day, not the tree's before it")

        held.bound(earliest: nil, latest: day(10))
        XCTAssertEqual(held.pick(day(25)), day(10), "a day picked past the range is held at its end")
        held.bound(earliest: nil, latest: nil)
        XCTAssertEqual(held.shown, day(10), "which is what the user was told")
        held.clear()
        XCTAssertNil(held.shown)
        XCTAssertEqual(HeldDay(day(3)).shown, day(3), "a field showing a day of its own")
    }

    /// A time is added up from midnight and stands within the day: past it from the next one, before it from the
    /// last.
    func testATimeStandsWithinTheDay() {
        XCTAssertEqual(CalendarArithmetic.clock(LocalTime(hour: 7, minute: 30)), LocalTime(hour: 7, minute: 30))
        XCTAssertEqual(CalendarArithmetic.clock(LocalTime(hour: 25, minute: 99)), LocalTime(hour: 2, minute: 39))
        XCTAssertEqual(
            CalendarArithmetic.clock(LocalTime(hour: 0, minute: 0, second: -1)), LocalTime(hour: 23, minute: 59, second: 59))
        XCTAssertEqual(CalendarArithmetic.clock(LocalTime(hour: 24, minute: 0, millisecond: 500)), LocalTime(hour: 0, minute: 0))
    }

    /// A time of any size stands within the day: its parts add up without overflowing.
    func testATimeOfAnySizeStandsWithinTheDay() {
        XCTAssertEqual(
            CalendarArithmetic.clock(LocalTime(hour: .max, minute: .max, second: .max)),
            LocalTime(hour: 16, minute: 37, second: 7))
        XCTAssertEqual(
            CalendarArithmetic.clock(LocalTime(hour: .min, minute: .min, second: .min)),
            LocalTime(hour: 6, minute: 21, second: 52))
    }

    /// What the program opens or closes is heard by nobody; what the user does is, the closing of what the program
    /// opened included.
    /// Segments made of radio buttons stand in a row while their own widths fit the room the picker is given, one
    /// above another where they would not - the room between them counted - and in a row where nothing bounds it.
    func testSegmentsStandInARowOnlyWhereTheyFit() {
        XCTAssertTrue(PickerSegments.standInARow([60, 60, 60], room: 180), "a row as wide as the room")
        XCTAssertFalse(PickerSegments.standInARow([60, 60, 61], room: 180), "a pixel more: one above another")
        XCTAssertFalse(PickerSegments.standInARow([60, 60], spacing: 8, room: 120), "the room between them counts")
        XCTAssertTrue(PickerSegments.standInARow([60, 60], spacing: 8, room: 128))
        XCTAssertTrue(PickerSegments.standInARow([600, 600], room: nil), "nothing bounds it")
        XCTAssertTrue(PickerSegments.standInARow([], room: 0), "no segments")
    }

    func testOnlyTheUsersOpeningAndClosingAreHeard() {
        var opening = PickerOpening()
        XCTAssertTrue(opening.heard(open: true), "the user opens")
        XCTAssertTrue(opening.heard(open: false), "the user closes")

        XCTAssertTrue(opening.programAsks(open: true, shown: false), "the program opens")
        XCTAssertFalse(opening.heard(open: true), "heard by nobody")
        XCTAssertTrue(opening.heard(open: false), "the user closes what the program opened")

        XCTAssertFalse(opening.programAsks(open: false, shown: false), "nothing to close")
        XCTAssertTrue(opening.heard(open: true), "so the user's opening is heard")
        XCTAssertTrue(opening.programAsks(open: false, shown: true), "the program closes")
        XCTAssertFalse(opening.heard(open: false), "heard by nobody")
    }
}
