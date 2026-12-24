// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if canImport(FoundationEssentials)
public import FoundationEssentials
#else
public import Foundation
#endif

extension DatePicker {
    /// A picker showing the day `moment` falls on in the device's time zone. One-way: what is chosen goes nowhere without
    /// `.onDateChanged`, which hands on the `LocalDate`.
    ///
    ///     DatePicker(appointment.startsAt)
    public init(_ moment: Date) {
        self.init()
        // The zone is read, so the picker is written again as it changes.
        _ = StandardEnvironment.locale.timeZone
        if let day = DeviceMoment.day(at: moment) { node.write(DatePickerContract.date, day) }
    }

    /// Two-way: shows the day a moment falls on in the device's time zone, and moves the moment to the day chosen, its
    /// local time of day kept to the fraction of a second.
    ///
    ///     DatePicker($appointment.startsAt)
    ///     TimePicker($appointment.startsAt)
    ///
    /// Two pickers of one `Date` edit one value: each keeps the part it does not show. A day on which the device's clock
    /// skips that time of day is refused: the picker goes back to the day it showed, `.onDateChanged` is not called, and
    /// the log says so.
    public init(_ state: Binding<Date>) {
        self = DatePicker().date(state.edited(
            "date", unshown: LocalDate(year: 0, month: 0, day: 0), read: DeviceMoment.day, lay: DeviceMoment.moment(_:on:)))
        // A moment gone, or one the calendar cannot show, takes no choice, not even of what the picker showed before.
        node.addAdmission(.dateChanged, binding: DatePickerContract.date.token) { _ in
            state.reaches() && DeviceMoment.day(at: state.standing) != nil
        }
    }
}
