// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A calendar date without a time of day or time zone. Its year, month, and day stay the same when the device's time
/// zone changes.
///
///     LocalDate(year: 2026, month: 8, day: 2)
///
/// A birthday, a day off, the day a contract ends. StateUI's `DatePicker` shows and reports one. `LocalTime` is a time of
/// day, `LocalDateTime` both; a moment the same for everybody is Foundation's `Date`.
///
/// It is encoded as one string, `"2026-08-02"`.
///
/// Design: docs/design/types/dates-and-time.md#three-integers-each-way
public struct LocalDate: Hashable, Comparable, Sendable {
    /// The year, in full: 2026, not 26.
    public var year: Int

    /// The month, 1 to 12 - January is 1, not 0.
    public var month: Int

    /// The day of the month, from 1.
    public var day: Int

    /// A day. Nothing checks that it exists: a `DatePicker` given February
    /// 31st goes on showing the date it had.
    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Reads `2026-08-02` - year, month and day, hyphen-separated, with or
    /// without the leading zeros, and a minus before a year before the first.
    ///
    ///     guard let due = LocalDate(row.dueDate) else { return }
    ///
    /// Nil for any other shape, so text that is not a date shows up at the
    /// point it is read instead of becoming a silent 0-0-0.
    public init?(_ text: String) {
        var parts = text.split(separator: "-", omittingEmptySubsequences: false)
        // A minus before the year is an empty part before it; the year is read with its sign, as the year
        // furthest before the first has no magnitude of its own.
        let before = parts.count == 4 && parts[0].isEmpty
        if before { parts.removeFirst() }

        guard parts.count == 3, parts.allSatisfy(WrittenNumber.isDigits),
              let year = Int((before ? "-" : "") + parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2])
        else {
            return nil
        }

        self.init(year: year, month: month, day: day)
    }

    /// `2026-08-02` - the day as a line of text, for putting one in a label:
    /// `Text("Due \(due.text)")`. A year before the first is written with a
    /// minus, `-0005-03-01`, and reads back.
    ///
    /// One fixed shape, never a display format: a `DatePicker` writes a date
    /// for the user with `.format(…)`, against the user's locale.
    public var text: String {
        "\(WrittenNumber.padded(year, 4))-\(WrittenNumber.padded(month, 2))-\(WrittenNumber.padded(day, 2))"
    }

    /// Earlier than. Compares the three numbers in order, which is what makes a
    /// date range a matter of `<` rather than of a calendar.
    public static func < (left: LocalDate, right: LocalDate) -> Bool {
        (left.year, left.month, left.day) < (right.year, right.month, right.day)
    }
}

extension LocalDate: Codable, WrittenAsText {
    static let shape = "a date written as 2026-08-02"

    init?(written: String) { self.init(written) }

    var written: String { text }

    /// Reads the date from one string, as `init(_:)` does; any other text or value fails the decoding.
    public init(from decoder: any Decoder) throws { self = try Self.read(from: decoder) }

    /// Writes the date as one string, `text`; a date that string would not read back as fails the encoding.
    public func encode(to encoder: any Encoder) throws { try write(to: encoder) }
}
