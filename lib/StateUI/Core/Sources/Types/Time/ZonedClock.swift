// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A moment as the clock of one zone shows it, and that clock's day or time edited into another moment. Only the zone's
/// distance from UTC at a moment is asked of the platform; what a skipped or a repeated hour does is decided here, alike
/// for every host.
/// Design: docs/design/types/dates-and-time.md#one-moment-in-two-pickers
@MainActor
struct ZonedClock {
    /// How many seconds east of UTC the zone's clock stands at a whole second since 1970; nil where nobody can say.
    let offset: @MainActor (_ second: Int64) -> Int?

    /// What the clock shows at `second`: its day, and the second of that day. Nil where the zone is not known there, or the
    /// day is in no calendar a host holds.
    func shown(at second: Int64) -> (day: LocalDate, second: Int)? {
        guard Self.seconds.contains(second), let offset = offset(second) else { return nil }
        let local = second + Int64(offset)
        let days = local.dividedDown(by: Self.day)
        let day = LocalDate(daysSince1970: Int(days))
        return (1...9999).contains(day.year) ? (day, Int(local - days * Self.day)) : nil
    }

    /// The moments at which the clock shows `second` of `day`, the earlier first: none in an hour it skips, two in one it
    /// repeats.
    func moments(on day: LocalDate, second: Int) -> [Int64] {
        guard (1...9999).contains(day.year) else { return [] }
        let asUTC = Int64(day.daysSince1970) * Self.day + Int64(second)
        // The distances in force a day before and a day after: a clock turned in between shows one of them.
        let offsets = Set([asUTC - Self.day, asUTC, asUTC + Self.day].compactMap { offset($0) })
        return offsets.map { asUTC - Int64($0) }.filter { shown(at: $0).map { $0 == (day, second) } == true }.sorted()
    }

    /// `current` with its day, its time of day or both as edited, in a clock turned as it is now where that shows it, else
    /// the first time it does. Nil where the clock shows it at no moment, or shows nothing at `current`.
    func edited(_ current: Int64, day: LocalDate? = nil, second: Int? = nil) -> Int64? {
        guard let shown = shown(at: current), let offset = offset(current) else { return nil }
        let (day, second) = (day ?? shown.day, second ?? shown.second)
        if (day, second) == shown { return current }
        let moments = moments(on: day, second: second)
        return moments.first { self.offset($0) == offset } ?? moments.first
    }

    /// The seconds of a day of 24 hours.
    static let day: Int64 = 86_400

    /// The seconds since 1970 of the years 1 to 9999, a day over at each end.
    private static let seconds: ClosedRange<Int64> = -62_135_683_200...253_402_387_200
}

extension LocalDate {
    /// The day `days` after 1 January 1970, in the Gregorian calendar.
    init(daysSince1970 days: Int) {
        // Counted in eras of 400 years, each starting on 1 March, so a leap day ends a year.
        let since = days + 719_468
        let era = since.dividedDown(by: 146_097)
        let dayOfEra = since - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1_460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let month = (5 * dayOfYear + 2) / 153
        self.init(
            year: yearOfEra + era * 400 + (month >= 10 ? 1 : 0), month: month < 10 ? month + 3 : month - 9,
            day: dayOfYear - (153 * month + 2) / 5 + 1)
    }

    /// How many days after 1 January 1970 the day stands, in the Gregorian calendar.
    var daysSince1970: Int {
        let year = month <= 2 ? year - 1 : year
        let era = year.dividedDown(by: 400)
        let yearOfEra = year - era * 400
        let dayOfYear = (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1
        return era * 146_097 + yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear - 719_468
    }
}

extension BinaryInteger {
    /// This divided by `divisor`, rounded down.
    fileprivate func dividedDown(by divisor: Self) -> Self {
        let (quotient, remainder) = quotientAndRemainder(dividingBy: divisor)
        return remainder < 0 ? quotient - 1 : quotient
    }
}
