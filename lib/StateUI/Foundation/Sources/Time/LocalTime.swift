// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A time of day without a date or time zone. Its hour, minute, second, and millisecond stay the same when the device's
/// time zone changes.
///
///     LocalTime(hour: 9, minute: 30)
///
/// An alarm, the hour a shop opens. StateUI's `TimePicker` shows and reports one, and `application.clock.now()` answers
/// one. A length of time is Swift's `Duration`; a moment the same for everybody is Foundation's `Date`.
///
/// It is encoded as one string, `"09:30:00"`, with its milliseconds where it has some: `"09:30:00.250"`.
///
/// Design: docs/design/types/dates-and-time.md#integers-each-way
public struct LocalTime: Hashable, Comparable, Sendable {
    /// The hour, 0 to 23. Midnight is 0, and one in the afternoon is 13 - there
    /// is no am/pm here, that being a matter of `.format(…)`.
    public var hour: Int

    /// The minute, 0 to 59.
    public var minute: Int

    /// The second, 0 to 59. A `TimePicker` picks hours and minutes; the
    /// seconds are the application's, but where the platform's field steps by
    /// seconds once its time holds some - the Web's - the user picks them too.
    public var second: Int

    /// The millisecond, 0 to 999, filled in by `now()` so a clock can sleep to
    /// the next whole second. No picker shows it: a time handed to one keeps
    /// it, and a time the user picked has 0 here.
    public var millisecond: Int

    /// A time of day. Nothing checks that the numbers make one: the host adds
    /// them up from midnight, so `LocalTime(hour: 25, minute: 99)` reaches a
    /// picker as 26 hours and 39 minutes past midnight.
    public init(hour: Int, minute: Int, second: Int = 0, millisecond: Int = 0) {
        self.hour = hour
        self.minute = minute
        self.second = second
        self.millisecond = millisecond
    }

    /// Reads `09:30`, `09:30:05` and `09:30:05.123` - the fraction exactly
    /// three digits, which are milliseconds.
    ///
    ///     guard let alarm = LocalTime(saved.alarmText) else { return }
    ///
    /// Nil for any other shape, so text that is not a time shows up at the
    /// point it is read instead of becoming a silent midnight.
    public init?(_ text: String) {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)

        guard parts.count == 2 || parts.count == 3,
              let hour = WrittenNumber.read(parts[0]),
              let minute = WrittenNumber.read(parts[1])
        else {
            return nil
        }

        guard parts.count == 2 else {
            let tail = parts[2].split(separator: ".", omittingEmptySubsequences: false)

            guard tail.count <= 2, let second = WrittenNumber.read(tail[0]) else { return nil }

            guard tail.count == 2 else {
                self.init(hour: hour, minute: minute, second: second)
                return
            }

            // Exactly three digits: "05.12" is refused rather than read as 12 ms.
            guard tail[1].count == 3, let millisecond = WrittenNumber.read(tail[1]) else { return nil }

            self.init(hour: hour, minute: minute, second: second, millisecond: millisecond)
            return
        }

        self.init(hour: hour, minute: minute)
    }

    /// `09:30:00` - the time as a line of text, for putting one in a label:
    /// `Text("Alarm at \(alarm.text)")`.
    ///
    /// One fixed shape, 24-hour and without the millisecond, never a display
    /// format: a `TimePicker` writes a time for the user with `.format(…)`,
    /// against the user's locale. The millisecond is kept where the time is
    /// encoded.
    public var text: String {
        "\(WrittenNumber.padded(hour, 2)):\(WrittenNumber.padded(minute, 2)):\(WrittenNumber.padded(second, 2))"
    }

    /// Earlier in the day than. Compares the four numbers in order, which is
    /// what makes a range a matter of `<` rather than of a clock.
    public static func < (left: LocalTime, right: LocalTime) -> Bool {
        (left.hour, left.minute, left.second, left.millisecond)
            < (right.hour, right.minute, right.second, right.millisecond)
    }
}

extension LocalTime: Codable, WrittenAsText {
    static let shape = "a time of day written as 09:30:00 or 09:30:00.250"

    init?(written: String) { self.init(written) }

    /// `text`, and the milliseconds where the time has some.
    var written: String { millisecond == 0 ? text : text + "." + WrittenNumber.padded(millisecond, 3) }

    /// Reads the time from one string, as `init(_:)` does; any other text or value fails the decoding.
    public init(from decoder: any Decoder) throws { self = try Self.read(from: decoder) }

    /// Writes the time as one string: `text`, and its milliseconds where it has some. A time that string would not read
    /// back as - a negative hour, a thousand milliseconds - fails the encoding.
    public func encode(to encoder: any Encoder) throws { try write(to: encoder) }
}
