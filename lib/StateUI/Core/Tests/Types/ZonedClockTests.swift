// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@_spi(Host) @testable import StateUI
import XCTest

/// The arithmetic of a zone's clock, held to Foundation's own: what it shows at a moment, and the moments it shows a time at.
@MainActor
final class ZonedClockTests: XCTestCase {
    private func clock(_ name: String) throws -> (clock: ZonedClock, calendar: Calendar) {
        let zone = try XCTUnwrap(TimeZone(identifier: name))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return (ZonedClock { zone.secondsFromGMT(for: Date(timeIntervalSince1970: Double($0))) }, calendar)
    }

    private func second(_ text: String) throws -> Int64 {
        Int64(try Date(text, strategy: .iso8601).timeIntervalSince1970)
    }

    /// Across two centuries, in zones east and west, at a quarter past the hour and over the date line: the day and the second
    /// of it are the calendar's, and the moment is among those the clock shows them at.
    func testTheClockShowsWhatTheCalendarSays() throws {
        for name in ["Europe/Warsaw", "America/New_York", "Asia/Kathmandu", "Pacific/Apia", "Australia/Lord_Howe", "UTC"] {
            let (clock, calendar) = try clock(name)
            var wrong: [Int64] = []
            for step in 0..<4_000 {
                let second = -2_000_000_000 + Int64(step) * 1_763_321
                let parts = calendar.dateComponents(
                    [.year, .month, .day, .hour, .minute, .second], from: Date(timeIntervalSince1970: Double(second)))
                let day = LocalDate(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
                let within = (parts.hour ?? 0) * 3_600 + (parts.minute ?? 0) * 60 + (parts.second ?? 0)
                guard let shown = clock.shown(at: second), shown == (day, within),
                      clock.moments(on: day, second: within).contains(second) else {
                    wrong.append(second)
                    continue
                }
            }
            XCTAssertEqual(wrong, [], name)
        }
    }

    /// A clock put on skips an hour, one put back shows it twice, and a day a country crossed out was never shown at all.
    func testASkippedARepeatedAndACrossedOutTime() throws {
        let (warsaw, _) = try clock("Europe/Warsaw")
        XCTAssertEqual(warsaw.moments(on: LocalDate(year: 2026, month: 3, day: 29), second: 9_000), [])
        XCTAssertEqual(
            warsaw.moments(on: LocalDate(year: 2026, month: 10, day: 25), second: 9_000),
            [try second("2026-10-25T00:30:00Z"), try second("2026-10-25T01:30:00Z")])
        let (apia, _) = try clock("Pacific/Apia")
        XCTAssertEqual(apia.moments(on: LocalDate(year: 2011, month: 12, day: 30), second: 43_200), [])
        // Half an hour is what Lord Howe turns its clocks by.
        let (howe, _) = try clock("Australia/Lord_Howe")
        XCTAssertEqual(howe.moments(on: LocalDate(year: 2026, month: 10, day: 4), second: 2 * 3_600 + 900), [])
        XCTAssertEqual(howe.moments(on: LocalDate(year: 2026, month: 4, day: 5), second: 1 * 3_600 + 2_700).count, 2)
    }

    /// The years a host's calendar holds, and nothing past them; a platform with no answer shows nothing.
    func testTheYearsAHostHoldsAndNoFurther() throws {
        let (utc, _) = try clock("UTC")
        let last = try second("9999-12-31T23:59:59Z")
        XCTAssertEqual(utc.shown(at: last)?.day, LocalDate(year: 9_999, month: 12, day: 31))
        XCTAssertNil(utc.shown(at: last + 1))
        XCTAssertNil(utc.shown(at: .max))
        XCTAssertNil(utc.shown(at: .min))
        XCTAssertEqual(utc.moments(on: LocalDate(year: 0, month: 1, day: 1), second: 0), [])
        XCTAssertNil(ZonedClock { _ in nil }.shown(at: 0))
        XCTAssertNil(ZonedClock { _ in nil }.edited(0, second: 60))
    }

    /// The last instant of a day two decades away, moved where a `Date` is coarser: the day and the second picked stand.
    func testThePartOfASecondNeverLeavesTheSecondPicked() throws {
        DeviceMoment.clock = HostLocalClock { _ in 0 }
        defer { DeviceMoment.clock = nil }
        let days = [LocalDate(year: 2026, month: 6, day: 2), LocalDate(year: 9_999, month: 12, day: 31), LocalDate(year: 1, month: 1, day: 1)]
        for source in [Double(86_400).nextDown, 0.0.nextDown, 0.0, 86_399.999_999_9] {
            let moment = Date(timeIntervalSinceReferenceDate: source)
            let time = try XCTUnwrap(DeviceMoment.time(at: moment))
            for day in days {
                let moved = try XCTUnwrap(DeviceMoment.moment(moment, on: day))
                XCTAssertEqual(DeviceMoment.day(at: moved), day, "\(source)")
                XCTAssertEqual(DeviceMoment.time(at: moved), time, "\(source)")
            }
        }
        // Numbers no clock has make no moment, whatever a host says it picked.
        XCTAssertNil(DeviceMoment.moment(Date(timeIntervalSinceReferenceDate: 0), at: LocalTime(hour: .max, minute: 0)))
        XCTAssertNil(DeviceMoment.moment(Date(timeIntervalSinceReferenceDate: 0), at: LocalTime(hour: 1, minute: -1)))
    }

    /// Each of the model's four values by each road that keeps it: as text, as a dictionary's key, on a scene restored, and
    /// as the value a window is for, whose text stands.
    func testTheFourValuesSurviveTheRoadsThatKeepThem() throws {
        func check<V: Codable & Hashable>(_ value: V, over other: V) throws {
            let text = try JSONText.write(value)
            XCTAssertEqual(JSONText.read(V.self, from: text), value)
            XCTAssertEqual(JSONText.read([V: Int].self, from: try JSONText.write([value: 7])), [value: 7])

            let scene = OpenScene(id: "saved", declaration: 0)
            scene.restore(["v": .string(text)])
            let held = State(wrappedValue: other, sceneKey: SceneKey<V>("v"))
            held.claimScene(scene)
            XCTAssertEqual(held.wrappedValue, value)

            let opened = OpenWindow(kind: nil, serial: 1, value: AnyHashable(value), text: text)
            let windows = OpenScene(id: "windows", declaration: 0, windows: [opened])
            XCTAssertEqual(windows.windowValue(opened, as: V.self).wrappedValue, value)
            XCTAssertEqual(windows.windows[0].text, text)
        }
        let (day, time) = (LocalDate(year: -5, month: 3, day: 1), LocalTime(hour: 7, minute: 30, second: 15, millisecond: 237))
        try check(day, over: LocalDate(year: 2026, month: 1, day: 1))
        try check(time, over: LocalTime(hour: 0, minute: 0))
        try check(LocalDateTime(date: day, time: time), over: LocalDateTime(date: day, time: LocalTime(hour: 0, minute: 0)))
        try check(TimeZoneName("Mars/Base"), over: "UTC")
    }

    /// A picker handed a time leaves it whole: a scene's and a window's keep the millisecond no field shows.
    func testAPickerLeavesTheMillisecondOfItsTime() throws {
        let value = LocalTime(hour: 14, minute: 30, second: 15, millisecond: 237)
        let scene = OpenScene(id: "clock", declaration: 0)
        scene.restore(["alarm": .string(try JSONText.write(value))])
        let alarm = State(wrappedValue: LocalTime(hour: 0, minute: 0), sceneKey: SceneKey<LocalTime>("alarm"))
        alarm.claimScene(scene)
        let field = TimePicker(alarm.projectedValue)
        XCTAssertEqual(alarm.wrappedValue, value)

        let opened = OpenWindow(kind: nil, serial: 1, value: AnyHashable(value), text: try JSONText.write(value))
        let windows = OpenScene(id: "time", declaration: 0, windows: [opened])
        let state = windows.windowValue(opened, as: LocalTime.self)
        let picker = TimePicker(state.projectedValue)
        XCTAssertEqual(windows.windows[0].value, AnyHashable(state.wrappedValue), "the window and what it is for")
        withExtendedLifetime((field, picker)) {}
    }

    /// A window made about a value that says nothing of itself stands, and says it will not come back.
    func testAWindowOfAValueThatDoesNotEncodeSaysSo() throws {
        let opened = OpenWindow(kind: nil, serial: 1, value: AnyHashable(LocalTime(hour: 8, minute: 0)), text: "\"08:00:00\"")
        let scene = OpenScene(id: "odd", declaration: 0, windows: [opened])
        scene.retarget(1, to: LocalTime(hour: -1, minute: 0))
        XCTAssertNil(scene.windows[0].text)
        XCTAssertTrue(hasComplained("a value that does not encode"))
    }

    /// The model's values keep their text where a window or a scene keeps them, the millisecond with it.
    func testAKeptValueComesBackToTheMillisecond() throws {
        let value = LocalDateTime(
            date: LocalDate(year: 2026, month: 12, day: 24), time: LocalTime(hour: 14, minute: 30, second: 15, millisecond: 7))
        XCTAssertEqual(try JSONText.write([value]), #"["2026-12-24T14:30:15.007"]"#)
        XCTAssertEqual(JSONText.read([LocalDateTime].self, from: try JSONText.write([value])), [value])
        XCTAssertEqual(
            JSONText.read([TimeZoneName].self, from: try JSONText.write([TimeZoneName("Mars/Base")])), ["Mars/Base"])
        XCTAssertNil(JSONText.read([LocalTime].self, from: #"["half past nine"]"#))
    }
}
