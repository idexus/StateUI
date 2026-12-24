// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The day a calendar field holds and the range it stands in, the same on every host. The day asked for - the tree's, or
/// the user's choice - stays as the range moves, so a range that opens again shows it.
/// Design: docs/design/host/runtime.md#a-day-and-a-time
@_spi(Host) public struct HeldDay: Sendable {
    /// The day asked for, nil before any was.
    private var asked: LocalDate?

    /// The earliest and the latest day, in order; nil for none.
    public private(set) var earliest: LocalDate?
    public private(set) var latest: LocalDate?

    /// A field showing `day` before any is asked for; nil for one that shows none.
    public init(_ day: LocalDate? = nil) {
        asked = day
    }

    /// The day the field shows: the day asked for, within the range; nil before any was.
    public var shown: LocalDate? {
        asked.flatMap { CalendarArithmetic.held($0, earliest: earliest, latest: latest) }
    }

    /// The tree asks for `day`; one not in the calendar, or none, leaves the day there is.
    public mutating func ask(_ day: LocalDate?) {
        if let day, CalendarArithmetic.exists(day) { asked = day }
    }

    /// The field shows no day.
    public mutating func clear() {
        asked = nil
    }

    /// The range is from `earliest` to `latest`, the earlier first whichever was given first; answers whether it moved.
    @discardableResult
    public mutating func bound(earliest: LocalDate?, latest: LocalDate?) -> Bool {
        let range = CalendarArithmetic.range(earliest, latest)
        guard range != (self.earliest, self.latest) else { return false }

        (self.earliest, self.latest) = range
        return true
    }

    /// The user picks `day`: the day the field holds now, a day past the range held at its end.
    public mutating func pick(_ day: LocalDate) -> LocalDate {
        ask(day)
        if let shown { asked = shown }
        return asked ?? day
    }
}
