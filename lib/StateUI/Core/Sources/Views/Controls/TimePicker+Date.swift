// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if canImport(FoundationEssentials)
public import FoundationEssentials
#else
public import Foundation
#endif

extension TimePicker {
    /// A picker showing the time of day `moment` falls at in the device's time zone. One-way: what is chosen goes nowhere
    /// without `.onTimeChanged`, which hands on the `LocalTime`.
    ///
    ///     TimePicker(appointment.startsAt)
    public init(_ moment: Date) {
        self.init()
        // The zone is read, so the picker is written again as it changes.
        _ = StandardEnvironment.locale.timeZone
        if let time = DeviceMoment.time(at: moment) { node.write(TimePickerContract.time, time) }
    }

    /// Two-way: shows the time of day a moment falls at in the device's time zone, and moves the moment to the time
    /// chosen on its local day. What the field does not set is kept: the fraction of a second everywhere, the second too
    /// where the field sets hours and minutes.
    ///
    ///     DatePicker($appointment.startsAt)
    ///     TimePicker($appointment.startsAt)
    ///
    /// A time the device's clock skips that day is refused: the picker goes back to the time it showed, `.onTimeChanged`
    /// is not called, and the log says so. A time it shows twice, as the clock goes back, is the one at the same distance
    /// from UTC as before, else the earlier.
    public init(_ state: Binding<Date>) {
        self = TimePicker().time(state.edited(
            "time", unshown: LocalTime(hour: 0, minute: 0), read: DeviceMoment.time, lay: DeviceMoment.moment(_:at:)))
        // A moment gone, or one the calendar cannot show, takes no choice, not even of what the picker showed before.
        node.addAdmission(.timeChanged, binding: TimePickerContract.time.token) { _ in
            state.reaches() && DeviceMoment.time(at: state.standing) != nil
        }
    }
}
