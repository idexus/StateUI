// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI

/// A day and a time of day held by AppKit's field and stepper: they belong to no zone, so the picker counts in the
/// Gregorian calendar at UTC and shows them there - a day at its noon, a time on 1 January 2001.
extension NSDatePicker {
    /// Dresses the picker as a field and stepper showing `elements` in the user's Gregorian calendar.
    func dressCivil(_ elements: NSDatePicker.ElementFlags) {
        var civil = Calendar(identifier: .gregorian)
        civil.locale = .current
        civil.timeZone = TimeZone(identifier: "UTC")!
        calendar = civil
        locale = .current
        timeZone = civil.timeZone
        datePickerStyle = .textFieldAndStepper
        datePickerElements = elements
    }

    /// The instant `day` stands at; nil where the calendar holds no such day.
    func instant(of day: LocalDate) -> Date? {
        guard let civil = calendar,
              let instant = civil.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12))
        else { return nil }
        return self.day(of: instant) == day ? instant : nil
    }

    /// The instant `time` stands at, its hour and minute; the field shows no seconds.
    func instant(of time: LocalTime) -> Date? {
        calendar?.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: time.hour, minute: time.minute))
    }

    /// The day `instant` falls on.
    func day(of instant: Date) -> LocalDate {
        let parts = (calendar ?? .current).dateComponents([.year, .month, .day], from: instant)
        return LocalDate(year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0)
    }

    /// The hour and minute `instant` shows.
    func time(of instant: Date) -> LocalTime {
        let parts = (calendar ?? .current).dateComponents([.hour, .minute], from: instant)
        return LocalTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    }
}

#endif
