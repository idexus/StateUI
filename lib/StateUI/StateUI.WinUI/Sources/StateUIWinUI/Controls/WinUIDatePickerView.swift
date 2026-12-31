// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A DatePicker: WinUI's `CalendarDatePicker`, its day written in the user's own way, and its calendar, which the
/// user opens, closes and picks from.
/// Design: docs/design/platforms/winui/controls.md#a-day-and-a-time
@MainActor
final class WinUIDatePickerView: WinUIView {
    override var takesDirection: Bool { true }

    /// What the picker does as the user picks a day, opens the calendar and closes it.
    var onSelectionChanged: ((LocalDate) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?

    private var showing = PickerOpening()

    /// The day the picker holds and its range.
    private var held = HeldDay()

    init() {
        super.init { number in stateui_winui_date_make(number) }
    }

    /// The day shown, within the range (`CalendarArithmetic`); nil for none. A day not in the calendar leaves the
    /// day shown.
    func setDate(_ date: LocalDate?) {
        guard let date else {
            held.clear()
            return stateui_winui_date_set(handle, false, 0, 0, 0)
        }
        held.ask(date)
        show()
    }

    private func show() {
        guard let day = held.shown else { return }
        ProgramWrite.perform {
            stateui_winui_date_set(
                handle, true, Int32(clamping: day.year), Int32(clamping: day.month), Int32(clamping: day.day))
        }
    }

    /// The earliest and the latest day the calendar offers; nil for WinUI's own.
    func setRange(earliest: LocalDate?, latest: LocalDate?) {
        func parts(_ date: LocalDate?) -> [Int32]? {
            date.map { [Int32(clamping: $0.year), Int32(clamping: $0.month), Int32(clamping: $0.day)] }
        }
        held.bound(earliest: earliest, latest: latest)
        let first = parts(held.earliest), last = parts(held.latest)
        ProgramWrite.perform {
            first.withOptionalBuffer { first in
                last.withOptionalBuffer { last in stateui_winui_date_set_range(handle, first, last) }
            }
        }
        show()
    }

    /// How much of the day is written out: the long form, else the short.
    func setFormat(_ style: DateFormat?) {
        stateui_winui_date_set_format(handle, style == .long)
    }

    /// Opens or closes the calendar; neither is the user's, so neither is reported.
    func setOpen(_ open: Bool) {
        if showing.programAsks(open: open, shown: isOpen) { stateui_winui_date_set_open(handle, open) }
    }

    /// Whether the calendar shows.
    var isOpen: Bool { stateui_winui_date_is_open(handle) }

    /// The day WinUI shows; nil for none.
    var date: LocalDate? {
        var parts: [Int32] = [0, 0, 0]
        guard stateui_winui_date(handle, &parts) else { return nil }
        return LocalDate(year: Int(parts[0]), month: Int(parts[1]), day: Int(parts[2]))
    }

    override func picked(_ first: Int32, _ second: Int32, _ third: Int32) {
        // WinUI says every change of its day, the one it makes as a new range pushes the day in included.
        guard !ProgramWrite.isWriting else { return }
        onSelectionChanged?(held.pick(LocalDate(year: Int(first), month: Int(second), day: Int(third))))
    }

    override func presented(_ open: Bool) {
        guard showing.heard(open: open) else { return }
        if open { onOpened?() } else { onClosed?() }
    }

    override func detach() {
        super.detach()
        onSelectionChanged = nil
        onOpened = nil
        onClosed = nil
    }
}

private extension Optional where Wrapped == [Int32] {
    /// The numbers' first address for the call, or null where there are none.
    func withOptionalBuffer<Result>(_ body: (UnsafePointer<Int32>?) -> Result) -> Result {
        guard let numbers = self else { return body(nil) }
        return numbers.withUnsafeBufferPointer { body($0.baseAddress) }
    }
}
