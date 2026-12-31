// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A DatePicker: its day written on its button in the user's own way, a `GtkCalendar` in its popover. The calendar
/// offers every day; one the user picks past the range stands at its end (`CalendarArithmetic`).
/// Design: docs/design/platforms/gtk/controls.md#a-day-and-a-time
@MainActor
final class GTKDatePickerView: GTKPopoverPickerView {
    /// What the picker does as the user picks a day.
    var onSelectionChanged: ((LocalDate) -> Void)?

    /// The calendar.
    let calendar: GTKWidget

    /// The day the picker holds and its range.
    private(set) var held = HeldDay()

    /// Whether the day is written in its long form.
    private var isLong = false

    init() {
        calendar = gtk_calendar_new()!
        super.init(face: calendar)
        // An arrow of the month or the year takes the calendar's own day with it, and a click on that day then says nothing.
        // Design: docs/design/platforms/gtk/controls.md#a-day-and-a-time
        for moved in ["day-selected", "next-month", "prev-month", "next-year", "prev-year"] {
            connectSignal(UnsafeMutableRawPointer(calendar), moved, number: number) {
                (_: UnsafeMutableRawPointer?, data: gpointer?) in
                MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKDatePickerView)?.picked() }
            }
        }
        held = HeldDay(date)
        write()
    }

    /// The day the calendar holds.
    var date: LocalDate {
        let day = gtk_calendar_get_date(calendar.opaque)!
        defer { g_date_time_unref(day) }
        return LocalDate(
            year: Int(g_date_time_get_year(day)), month: Int(g_date_time_get_month(day)),
            day: Int(g_date_time_get_day_of_month(day)))
    }

    /// The day shown, held within the range; one not in the calendar, or none, leaves the day shown.
    func setDate(_ date: LocalDate?) {
        held.ask(date)
        show()
    }

    private func show() {
        if let day = held.shown { ProgramWrite.perform { select(day) } }
    }

    /// The earliest and the latest day the picker holds; the day shown moves within them.
    func setRange(earliest: LocalDate?, latest: LocalDate?) {
        held.bound(earliest: earliest, latest: latest)
        show()
    }

    /// How much of the day is written out: the long form, else the short.
    func setFormat(_ style: DateFormat?) {
        isLong = style == .long
        write()
    }

    private func select(_ day: LocalDate) {
        guard day != date, let native = g_date_time_new_utc(Int32(day.year), Int32(day.month), Int32(day.day), 12, 0, 0)
        else { return }
        defer { g_date_time_unref(native) }
        gtk_calendar_set_date(calendar.opaque, native)
        write()
    }

    /// The day the user picked: held within the range, then told.
    private func picked() {
        guard !ProgramWrite.isWriting else { return }
        let picked = date
        let day = held.pick(picked)
        if day != picked { ProgramWrite.perform { select(day) } }
        write()
        onSelectionChanged?(day)
    }

    /// Writes the day on the button.
    private func write() {
        let day = gtk_calendar_get_date(calendar.opaque)!
        defer { g_date_time_unref(day) }
        guard let words = g_date_time_format(day, isLong ? "%A, %-e %B %Y" : "%x") else { return }
        defer { g_free(words) }
        setWords(String(cString: words))
    }

    override func detach() {
        super.detach()
        onSelectionChanged = nil
    }
}
