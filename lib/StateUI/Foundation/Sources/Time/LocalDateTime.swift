// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A calendar date and time of day without a time zone. To identify an instant, supply a time zone and account for
/// skipped or repeated local times.
///
///     LocalDateTime(
///         date: LocalDate(year: 2026, month: 12, day: 24),
///         time: LocalTime(hour: 14, minute: 30))
///
/// A visit written in the surgery's own clock: it says half past two there, whatever zone the patient's phone is in. The
/// zone, where one matters, is a `TimeZoneName` kept beside it. A moment the same for everybody is Foundation's `Date`.
///
/// Two are compared as written, the date first. It is encoded as one string, `"2026-12-24T14:30:00"`.
///
/// Design: docs/design/types/dates-and-time.md#a-day-and-a-time-in-one
public struct LocalDateTime: Hashable, Comparable, Sendable {
    /// The day: `DatePicker($visit.startsAt.date)` edits it and leaves the time.
    public var date: LocalDate

    /// The time of day: `TimePicker($visit.startsAt.time)` edits it and leaves the day.
    public var time: LocalTime

    /// A day and a time of day on it. Nothing checks that the two exist, nor that a zone's clock ever showed them.
    public init(date: LocalDate, time: LocalTime) {
        self.date = date
        self.time = time
    }

    /// Earlier as written: by the date, then by the time of day. Which of two moments in different zones comes first is a
    /// question for `Date`.
    public static func < (left: LocalDateTime, right: LocalDateTime) -> Bool {
        (left.date, left.time) < (right.date, right.time)
    }
}

extension LocalDateTime: Codable, WrittenAsText {
    static let shape = "a date and a time of day written as 2026-12-24T14:30:00, with no zone"

    init?(written: String) {
        let parts = written.split(separator: "T", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, let date = LocalDate(written: parts[0]), let time = LocalTime(written: parts[1])
        else { return nil }
        self.init(date: date, time: time)
    }

    var written: String { date.written + "T" + time.written }

    /// Reads the date and the time from one string, each as it reads alone; a zone's suffix, a part missing or any other
    /// value fails the decoding.
    public init(from decoder: any Decoder) throws { self = try Self.read(from: decoder) }

    /// Writes both as one string: the date, `T`, and the time with its milliseconds where it has some.
    public func encode(to encoder: any Encoder) throws { try write(to: encoder) }
}
