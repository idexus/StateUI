// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A DatePicker or a TimePicker: the host's `StateUIDateField`, a field in the user's locale that opens the
/// platform's own calendar or clock. A day and a time stand by the host layer's rule (`CalendarArithmetic`), and
/// only the user's opening and closing are heard (`PickerOpening`).
/// Design: docs/design/platforms/android/controls.md#a-day-and-a-time
@MainActor
final class AndroidDateFieldView: AndroidTextualView {
    /// The view's click is its own - its calendar's opening - which a press on it leaves be.
    override var ownsClick: Bool { true }

    /// What the field holds.
    enum Kind {
        case date
        case time
    }

    /// What the field holds.
    let kind: Kind

    /// What the field does when the user chooses: a year, month and day, or an hour, a minute and 0.
    var onSelectionChanged: ((Int, Int, Int) -> Void)?

    /// What the field does when the user opens its calendar or clock, and when it closes.
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?

    /// The day the field holds and its range; no day until one is given or chosen.
    private var held = HeldDay()

    /// Who opened or closed the calendar or clock - only the user's are heard - and whether one shows.
    private var opening = PickerOpening()
    private var dialogShows = false

    /// Whose day or time the field shows.
    private var value: PickedValue?

    /// The field shows the day or the time of `value` now. A calendar or a clock keeps the user's choice until they
    /// confirm it, and that choice is of the value it was opened for: one open as the field turns to another closes.
    func shows(_ value: PickedValue?) {
        let before = self.value
        self.value = value
        // As the user closes it: whoever hears whether it is open hears this too.
        if dialogShows, before != value { Java.call(reference, JavaAPI.setFieldOpen, .bool(false)) }
    }

    init(_ kind: Kind) {
        self.kind = kind
        super.init { number in
            Java.new(
                JavaAPI.dateField, JavaAPI.newDateField, .object(AndroidRuntime.context), .long(number),
                .bool(kind == .time))
        }
    }

    /// The day the field shows, held within the range; one not in the calendar, or none, keeps the one it has.
    func setDate(_ date: LocalDate?) {
        held.ask(date)
        showDay()
    }

    private func showDay() {
        guard let day = held.shown else { return }
        Java.call(
            reference, JavaAPI.setFieldDate, .int(Int32(clamping: day.year)), .int(Int32(day.month)), .int(Int32(day.day)))
    }

    /// The time the field shows, added up from midnight around the day; nil keeps the one it has.
    func setTime(_ time: LocalTime?) {
        guard let time else { return }
        let clock = CalendarArithmetic.clock(time)
        Java.call(
            reference, JavaAPI.setFieldTime, .int(Int32(clock.hour)), .int(Int32(clock.minute)), .int(Int32(clock.second)))
    }

    /// The earliest and latest days the calendar offers, in order; nil for no bound. The day shown moves within them. A
    /// calendar reads them as it opens, so one open as they move closes.
    func setRange(earliest: LocalDate?, latest: LocalDate?) {
        guard held.bound(earliest: earliest, latest: latest) else { return }
        func day(_ date: LocalDate?) -> [Int32] {
            date.map { [Int32(clamping: $0.year), Int32($0.month), Int32($0.day)] } ?? []
        }
        Java.frame {
            Java.call(
                reference, JavaAPI.setFieldRange, .object(Java.ints(day(held.earliest))),
                .object(Java.ints(day(held.latest))))
        }
        if dialogShows { Java.call(reference, JavaAPI.setFieldOpen, .bool(false)) }
        showDay()
    }

    /// How the day or time is written; nil for the platform's.
    private func setFormat(_ format: String?) {
        Java.frame { Java.call(reference, JavaAPI.setFieldFormat, .object(Java.string(format ?? ""))) }
    }

    /// How much of the day is written out, as the relay's letter for it; nil for the platform's.
    func setFormat(_ style: DateFormat?) {
        setFormat(style.map(Self.letter(of:)))
    }

    /// How much of the time is written out, as the relay's letter for it; nil for the platform's.
    func setFormat(_ style: TimeFormat?) {
        setFormat(style.map(Self.letter(of:)))
    }

    /// The relay's letter for each form of a time: "t" the short, "T" the medium.
    static func letter(of style: TimeFormat) -> String {
        switch style {
        case .short: "t"
        case .medium: "T"
        }
    }

    /// The relay's letter for each form of a day: "d" the short, "M" the medium, "D" the long.
    static func letter(of style: DateFormat) -> String {
        switch style {
        case .short: "d"
        case .medium: "M"
        case .long: "D"
        }
    }

    /// Opens the calendar or clock, or closes it; the program's own change is heard by nobody.
    func setOpen(_ open: Bool) {
        guard opening.programAsks(open: open, shown: dialogShows) else { return }
        Java.call(reference, JavaAPI.setFieldOpen, .bool(open))
    }

    /// The user's choice, as the Java side hands it.
    func chose(_ first: Int, _ second: Int, _ third: Int) {
        guard kind == .date else { onSelectionChanged?(first, second, third); return }
        let picked = LocalDate(year: first, month: second, day: third), day = held.pick(picked)
        if day != picked { showDay() }
        onSelectionChanged?(day.year, day.month, day.day)
    }

    override func opened() {
        dialogShows = true
        if opening.heard(open: true) { onOpened?() }
    }

    override func closed() {
        dialogShows = false
        if opening.heard(open: false) { onClosed?() }
    }

    override func detach() {
        setOpen(false)
        super.detach()
        onSelectionChanged = nil
        onOpened = nil
        onClosed = nil
    }
}
