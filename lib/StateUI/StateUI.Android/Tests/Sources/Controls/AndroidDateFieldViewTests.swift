// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import Observation
import XCTest

final class AndroidDateFieldViewTests: XCTestCase {
    static var allTests: [(String, (AndroidDateFieldViewTests) -> () throws -> Void)] {
        [
            ("testAFieldWritesItsDayAndTimeAsItsFormatSays", testAFieldWritesItsDayAndTimeAsItsFormatSays),
            ("testAFieldWritesTheSecondsOfItsTime", testAFieldWritesTheSecondsOfItsTime),
            ("testAnOpenDialogGoesToTheValueThatCame", testAnOpenDialogGoesToTheValueThatCame),
            ("testADialogClosesAsTheFieldShowsAnotherValue", testADialogClosesAsTheFieldShowsAnotherValue),
            ("testTheUsersDayReachesTheStateAndTheHandler", testTheUsersDayReachesTheStateAndTheHandler),
            ("testTheUsersTimeReachesTheStateAndTheHandler", testTheUsersTimeReachesTheStateAndTheHandler),
            ("testAnOpenCalendarCannotCommitADayPastItsNewLimit", testAnOpenCalendarCannotCommitADayPastItsNewLimit),
        ]
    }

    func testAFieldWritesItsDayAndTimeAsItsFormatSays() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    DatePicker(LocalDate(year: 2026, month: 9, day: 24)).format(.short)
                    TimePicker(LocalTime(hour: 7, minute: 5)).format(.short)
                    DatePicker(LocalDate(year: 2026, month: 9, day: 24)).format(.long)
                    DatePicker(LocalDate(year: 2026, month: 9, day: 24)).format(.medium)
                    TimePicker(LocalTime(hour: 7, minute: 5)).format(.medium)
                }
            }
            let fields = host.views(AndroidDateFieldView.self)

            XCTAssertFalse(fields[0].text.isEmpty)
            XCTAssertTrue(fields[1].text.contains(":05"), fields[1].text)
            XCTAssertTrue(fields[2].text.contains("2026"), fields[2].text)
            XCTAssertEqual(Set([fields[0].text, fields[2].text, fields[3].text]).count, 3, "three forms of one day")
            XCTAssertTrue(fields[4].text.contains(":05:00"), "the medium form writes seconds: \(fields[4].text)")
        }
    }

    func testAFieldWritesTheSecondsOfItsTime() throws {
        try onMainActor {
            let host = AndroidRuntime.running { TimePicker(LocalTime(hour: 9, minute: 15, second: 42)).format(.medium) }
            let field = try XCTUnwrap(host.views(AndroidDateFieldView.self).first)
            XCTAssertTrue(field.text.contains(":15:42"), field.text)
        }
    }

    /// The program puts another moment in while the calendar or the clock is open: it goes there, so what the user picks
    /// is laid into the moment they see. A day or an hour come again as it was leaves the user's place alone.
    func testAnOpenDialogGoesToTheValueThatCame() {
        onMainActor {
            let (day, time) = (State(wrappedValue: LocalDate(year: 2026, month: 9, day: 24)), State(wrappedValue: LocalTime(hour: 7, minute: 5)))
            let host = AndroidRuntime.running {
                VStack {
                    DatePicker(day.projectedValue)
                    TimePicker(time.projectedValue)
                }
            }
            @MainActor func offered(_ field: AndroidDateFieldView) -> [Int32] {
                Java.frame { Java.intsOf(Java.callObject(field.reference, TestJava.offered)!) }
            }
            for field in host.views(AndroidDateFieldView.self) {
                field.setOpen(true)
                XCTAssertEqual(offered(field), field.kind == .date ? [2026, 9, 24] : [7, 5])
                day.wrappedValue = LocalDate(year: 2027, month: 1, day: 15)
                time.wrappedValue = LocalTime(hour: 18, minute: 45)
                host.runtime.pump.turn()
                XCTAssertEqual(offered(field), field.kind == .date ? [2027, 1, 15] : [18, 45], "where the state went")
                field.setOpen(false)
                day.wrappedValue = LocalDate(year: 2026, month: 9, day: 24)
                time.wrappedValue = LocalTime(hour: 7, minute: 5)
                host.runtime.pump.turn()
            }
        }
    }

    /// The calendar's choice - its month counted from nought, as Android counts it - lands as the day it is.
    func testTheUsersDayReachesTheStateAndTheHandler() throws {
        try onMainActor {
            let due = State(wrappedValue: LocalDate(year: 2026, month: 9, day: 24))
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                DatePicker(due.projectedValue).format(.long).onDateChanged { heard.values.append($0.text) }
            }
            let field = try XCTUnwrap(host.views(AndroidDateFieldView.self).first)

            Java.call(field.reference, TestJava.onDateSet, .object(nil), .int(2027), .int(0), .int(15))

            XCTAssertEqual(due.wrappedValue, LocalDate(year: 2027, month: 1, day: 15))
            XCTAssertEqual(heard.values, ["2027-01-15"])
            XCTAssertTrue(field.text.contains("2027"), field.text)
        }
    }

    func testTheUsersTimeReachesTheStateAndTheHandler() throws {
        try onMainActor {
            let alarm = State(wrappedValue: LocalTime(hour: 7, minute: 0))
            let heard = Received<Int>()
            let host = AndroidRuntime.running {
                TimePicker(alarm.projectedValue).onTimeChanged { heard.values.append($0.hour * 60 + $0.minute) }
            }
            let field = try XCTUnwrap(host.views(AndroidDateFieldView.self).first)

            Java.call(field.reference, TestJava.onTimeSet, .object(nil), .int(9), .int(30))

            XCTAssertEqual(alarm.wrappedValue, LocalTime(hour: 9, minute: 30))
            XCTAssertEqual(heard.values, [570])
        }
    }

    /// A calendar or a clock keeps the user's choice until they confirm it, and that choice is of the value it was opened for:
    /// it closes as the field comes to show another binding's, or another model's, on the same day and hour, and says so to
    /// whoever hears whether it is open.
    func testADialogClosesAsTheFieldShowsAnotherValue() throws {
        try onMainActor {
            let day = LocalDate(year: 2026, month: 6, day: 1), hour = LocalTime(hour: 7, minute: 0)
            let days = [State(wrappedValue: day), State(wrappedValue: day)]
            let hours = [State(wrappedValue: hour), State(wrappedValue: hour)]
            let visits = [Visit(), Visit()]
            let (second, visit, open) = (State(wrappedValue: false), State(wrappedValue: visits[0]), State(wrappedValue: false))
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                VStack {
                    DatePicker(days[second.wrappedValue ? 1 : 0].projectedValue).isOpen(open.projectedValue)
                    TimePicker(hours[second.wrappedValue ? 1 : 0].projectedValue)
                    DatePicker(visit.projectedValue.day)
                }
            }
            defer { driver.close() }
            let fields = try XCTUnwrap(driver.runtime).views(AndroidDateFieldView.self)
            XCTAssertEqual(fields.count, 3)
            @MainActor func offers(_ field: AndroidDateFieldView) -> Bool {
                Java.frame { !Java.intsOf(Java.callObject(field.reference, TestJava.offered)!).isEmpty }
            }

            for (index, field) in fields.enumerated() {
                if index == 0 { open.wrappedValue = true } else { field.setOpen(true) }
                for _ in 0..<20 { driver.step() }
                XCTAssertTrue(offers(field), "field \(index) opens")

                if index == 2 { visit.wrappedValue = visits[1] } else { second.wrappedValue.toggle() }
                for _ in 0..<20 {
                    guard offers(field) else { break }
                    driver.step()
                }
                XCTAssertFalse(offers(field), "field \(index) still offers a choice for the value before")
            }
            XCTAssertFalse(open.wrappedValue, "whoever keeps it open hears that it closed")
        }
    }

    /// A calendar open as its limit moves cannot choose a day past it.
    func testAnOpenCalendarCannotCommitADayPastItsNewLimit() throws {
        try onMainActor {
            let day = State(wrappedValue: LocalDate(year: 2026, month: 6, day: 5))
            let limit = State(wrappedValue: LocalDate(year: 2026, month: 6, day: 30))
            let heard = Received<LocalDate>()
            let driver = AndroidDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                DatePicker(day.projectedValue)
                    .maximum(limit.projectedValue)
                    .onDateChanged { heard.values.append($0) }
            }
            defer { driver.close() }
            let picker = try XCTUnwrap(tree.root?.first(type: .datePicker))
            try driver.perform(.open, on: picker)
            driver.step()
            XCTAssertEqual(try driver.held(.isOpen, on: picker), .bool(true))

            let last = LocalDate(year: 2026, month: 6, day: 10)
            limit.wrappedValue = last
            driver.turn()
            driver.step()
            if try driver.held(.isOpen, on: picker) == .bool(true) {
                try driver.perform(
                    .pickDate(LocalDate(year: 2026, month: 6, day: 25)),
                    on: picker)
                for _ in 0..<5 { driver.step() }
            }
            XCTAssertLessThanOrEqual(day.wrappedValue, last,
                                     "the old calendar committed a forbidden day")
            XCTAssertTrue(heard.values.allSatisfy { $0 <= last })
        }
    }
}

/// A day another package's model holds.
@MainActor @Observable
private final class Visit {
    var day = LocalDate(year: 2026, month: 6, day: 1)
}
