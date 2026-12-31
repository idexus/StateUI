// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AndroidRegistrations {
    /// A DatePicker and a TimePicker: the day or time, how it is written, the calendar or clock opened and
    /// closed, and the words' look.
    static func dates(_ registry: Registry<AndroidView>) {
        registry.add(DatePickerContract.self, create: { reports in
            let field = AndroidDateFieldView(.date)
            field.onSelectionChanged = { year, month, day in
                reports.report(
                    DatePickerContract.date, LocalDate(year: year, month: month, day: day),
                    as: DatePickerContract.dateChanged)
            }
            field.onOpened = { reports.raise(PopupElementContract.opened) }
            field.onClosed = { reports.raise(PopupElementContract.closed) }
            return field
        }, members: { field in
            field.property(DatePickerContract.date) { view, date in view.setDate(date) }
            // The calendar opens on the range it has by then: the two in one write come in this order.
            field.applies(DatePickerContract.minimum, DatePickerContract.maximum, PopupElementContract.isOpen) { view, values in
                if values.changed(DatePickerContract.minimum) || values.changed(DatePickerContract.maximum) {
                    view.setRange(earliest: values[DatePickerContract.minimum], latest: values[DatePickerContract.maximum])
                }
                if values.changed(PopupElementContract.isOpen) { view.setOpen(values[PopupElementContract.isOpen] ?? false) }
            }
            field.property(DatePickerContract.format) { view, style in view.setFormat(style) }
            field.applies(TextMembers.lookMembers) { view, values in applyFont(view, values) }
            field.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            field.declares(DatePickerContract.dateChanged)
            field.declares(PopupElementContract.opened)
            field.declares(PopupElementContract.closed)
        })

        registry.add(TimePickerContract.self, create: { reports in
            let field = AndroidDateFieldView(.time)
            field.onSelectionChanged = { hour, minute, _ in
                reports.report(
                    TimePickerContract.time, LocalTime(hour: hour, minute: minute), as: TimePickerContract.timeChanged)
            }
            field.onOpened = { reports.raise(PopupElementContract.opened) }
            field.onClosed = { reports.raise(PopupElementContract.closed) }
            return field
        }, members: { field in
            field.property(TimePickerContract.time) { view, time in view.setTime(time) }
            field.property(TimePickerContract.format) { view, format in view.setFormat(format) }
            field.property(PopupElementContract.isOpen) { view, open in view.setOpen(open ?? false) }
            field.applies(TextMembers.lookMembers) { view, values in applyFont(view, values) }
            field.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            field.declares(TimePickerContract.timeChanged)
            field.declares(PopupElementContract.opened)
            field.declares(PopupElementContract.closed)
        })
    }

    private static func applyFont<Realized: ElementContract>(_ view: AndroidTextualView, _ values: ElementValues<Realized>) {
        if let look = TextMembers.look(values) { view.setLook(look) }
    }
}
