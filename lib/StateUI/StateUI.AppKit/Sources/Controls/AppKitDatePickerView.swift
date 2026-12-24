// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A DatePicker: AppKit's field and stepper for a day, held within its range by the host layer's rule
/// (`CalendarArithmetic`).
@MainActor
final class AppKitDatePickerView: NSDatePicker {
    /// What the picker does as the user picks a day.
    var onChosen: ((LocalDate) -> Void)?

    /// The day the picker holds and its range.
    private var held = HeldDay()

    init() {
        super.init(frame: .zero)
        dressCivil(.yearMonthDay)
        held = HeldDay(date)
        target = self
        action = #selector(changed(_:))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitDatePickerView is created in code")
    }

    /// The day the picker shows.
    var date: LocalDate { day(of: dateValue) }

    /// The day shown, held within the range; one not in the calendar, or none, leaves the day shown.
    func setDate(_ date: LocalDate?) {
        held.ask(date)
        show()
    }

    private func show() {
        guard let instant = held.shown.flatMap(instant(of:)) else { return }
        ProgramWrite.perform { dateValue = instant }
    }

    /// The earliest and the latest day the picker holds; the day shown moves within them.
    func setRange(earliest: LocalDate?, latest: LocalDate?) {
        held.bound(earliest: earliest, latest: latest)
        ProgramWrite.perform {
            minDate = held.earliest.flatMap(instant(of:))
            maxDate = held.latest.flatMap(instant(of:))
        }
        show()
    }

    @objc private func changed(_ sender: NSDatePicker) {
        guard !ProgramWrite.isWriting else { return }
        onChosen?(held.pick(date))
    }

    /// The earliest and the latest day AppKit's field offers.
    var earliestForTesting: LocalDate? { minDate.map(day(of:)) }
    var latestForTesting: LocalDate? { maxDate.map(day(of:)) }

    /// Picks `day` as the user does, held within the range.
    func chooseForTesting(_ day: LocalDate) {
        guard let day = CalendarArithmetic.held(day, earliest: held.earliest, latest: held.latest),
              let instant = instant(of: day)
        else { return }
        dateValue = instant
        changed(self)
    }
}

#endif
