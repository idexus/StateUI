// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

final class AndroidDateFieldViewTests: XCTestCase {
    static var allTests: [(String, (AndroidDateFieldViewTests) -> () throws -> Void)] {
        [
            ("testAFieldWritesItsDayAndTimeAsItsFormatSays", testAFieldWritesItsDayAndTimeAsItsFormatSays),
            ("testAFieldWritesTheSecondsOfItsTime", testAFieldWritesTheSecondsOfItsTime),
            ("testAnOpenDialogGoesToTheValueThatCame", testAnOpenDialogGoesToTheValueThatCame),
            ("testTheUsersDayReachesTheStateAndTheHandler", testTheUsersDayReachesTheStateAndTheHandler),
            ("testTheUsersTimeReachesTheStateAndTheHandler", testTheUsersTimeReachesTheStateAndTheHandler),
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
    func testAnOpenDialogGoesToTheValueThatCame() throws {
        try onMainActor {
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
}
