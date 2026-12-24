// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A DatePicker: UIKit's own, compact, a day held within its range by the host layer's rule (`CalendarArithmetic`).
/// The user's pick is reported; the program's is only shown.
@MainActor
final class UIKitDatePickerView: UIKitCompactPickerView {
    /// What the picker does as the user picks a day.
    var onSelectionChanged: ((LocalDate) -> Void)?

    /// The day the picker holds and its range.
    private var held = HeldDay()

    init() {
        super.init(.date)
        held = HeldDay(day)
        addAction(UIAction { [weak self] _ in
            guard let self else { return }
            onSelectionChanged?(held.pick(day))
        }, for: .valueChanged)
    }

    /// The day the picker shows.
    var day: LocalDate { Self.day(of: date) }

    /// The day shown, held within the range; one not in the calendar, or none, leaves the day shown.
    func setDay(_ day: LocalDate?) {
        held.ask(day)
        show()
    }

    private func show() {
        if let instant = held.shown.flatMap(Self.instant(of:)) { date = instant }
    }

    /// The earliest and the latest day the picker holds; the day shown moves within them.
    func setRange(earliest: LocalDate?, latest: LocalDate?) {
        held.bound(earliest: earliest, latest: latest)
        minimumDate = held.earliest.flatMap(Self.instant(of:))
        maximumDate = held.latest.flatMap(Self.instant(of:))
        show()
    }
}
#endif
