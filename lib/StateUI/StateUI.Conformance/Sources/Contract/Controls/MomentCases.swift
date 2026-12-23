// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One `Date` in a day's picker and a time's: what both show and what a pick in either makes of the moment, in the zone the
/// device running the case is in - its distance from UTC in July and in January asked of its clock.
@MainActor
enum MomentCases {
    /// `proves` are the picker's own members, of the family the case stands in.
    static func editedByBothItsPickers(proves: [VerdictSubject], needs: [VerdictSubject]) -> ConformanceCase {
        ConformanceCase("aMomentIsEditedByBothItsPickers", proves: proves, needs: needs
            + [VerdictSubject(ApplicationContract.utcOffset), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let moment = State(wrappedValue: Date(timeIntervalSince1970: 0))
            let offsets = Received<(summer: Int64, winter: Int64)>()
            let (days, times) = (Received<LocalDate>(), Received<LocalTime>())
            s.start {
                WithSessions { _, application in
                    VStack {
                        DatePicker(moment.projectedValue).onDateChanged { days.values.append($0) }.id("day")
                        TimePicker(moment.projectedValue).onTimeChanged { times.values.append($0) }.id("time")
                        Button("July", policy: .ignoreWhileRunning) {
                            let summer = try await application.clock.utcOffset(on: LocalDate(year: 2026, month: 7, day: 15))
                            let winter = try await application.clock.utcOffset(on: LocalDate(year: 2026, month: 1, day: 15))
                            offsets.values.append((summer.components.seconds, winter.components.seconds))
                            // 15 July, a quarter past nine and 42.25 seconds, by the device's clock.
                            moment.wrappedValue = Date(timeIntervalSince1970: 1_784_106_942.25 - Double(summer.components.seconds))
                        }.id("july")
                    }
                }
            }
            let (day, time) = (try s.element("day"), try s.element("time"))
            let shows = { (date: LocalDate, hour: Int, minute: Int) in
                guard let held = try? s.held(TimePickerContract.time, on: time) else { return false }
                return (try? s.held(DatePickerContract.date, on: day)) == date && (held.hour, held.minute) == (hour, minute)
            }

            try s.perform(.activate, on: s.element("july"))
            s.settle { shows(LocalDate(year: 2026, month: 7, day: 15), 9, 15) }
            s.expect(shows(LocalDate(year: 2026, month: 7, day: 15), 9, 15), true, "both show the program's moment")
            let winter = Double(offsets.values.first?.winter ?? 0)

            try s.perform(.pickDate(LocalDate(year: 2026, month: 1, day: 15)), on: day)
            s.settle { !days.values.isEmpty && shows(LocalDate(year: 2026, month: 1, day: 15), 9, 15) }
            s.expect(moment.wrappedValue.timeIntervalSince1970, 1_768_468_542.25 - winter, within: 0.001,
                     "a day in winter, its time of day kept to the fraction of a second")

            // A field that sets seconds is given the ones it shows.
            try s.perform(.pickTime(LocalTime(hour: 10, minute: 30, second: 42)), on: time)
            s.settle { !times.values.isEmpty && shows(LocalDate(year: 2026, month: 1, day: 15), 10, 30) }
            s.expect(moment.wrappedValue.timeIntervalSince1970, 1_768_473_042.25 - winter, within: 0.001,
                     "another time of the day picked")
            s.expect(shows(LocalDate(year: 2026, month: 1, day: 15), 10, 30), true, "both show it")
            s.expect(days.values, [LocalDate(year: 2026, month: 1, day: 15)], "the day heard once, by its own picker")
            s.expect(times.values.map { [$0.hour, $0.minute] }, [[10, 30]], "and the time by its own")
        }
    }
}
