// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A `LocalTime` on its way to a picker and back: three numbers each way, with no millisecond.
// Design: docs/design/types/dates-and-time.md#whole-seconds

extension LocalTime: HostRepresentable {
    /// The time back from the three numbers a picker reports - hour, minute,
    /// second, each the whole number nearest its number, and no millisecond. Nil for
    /// anything else, so a report that does not read leaves the handler alone.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard let numbers = memberValue.numbers, numbers.count == 3,
              let hour = Int(nearest: numbers[0]),
              let minute = Int(nearest: numbers[1]),
              let second = Int(nearest: numbers[2])
        else { return nil }

        self.init(hour: hour, minute: minute, second: second)
    }

    /// The same, for a payload's value that may be missing.
    init?(_ value: MemberValue?) {
        guard let value else { return nil }
        self.init(memberValue: value)
    }

    /// Hour, minute and second as three numbers, the order a picker reports
    /// them; the millisecond is not sent.
    public var memberValue: MemberValue {
        .numbers([Double(hour), Double(minute), Double(second)])
    }
}

extension LocalTime: LaneValue {
    /// Hour, minute and second as three lanes; the millisecond is not carried
    /// and comes back as 0.
    public var carried: CarriedForm { .lanes([Double(hour), Double(minute), Double(second)]) }

    /// A time from those three lanes. Nil for any other count, so a report
    /// that does not read leaves the state alone.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 3,
              let hour = Int(nearest: lanes[0]), let minute = Int(nearest: lanes[1]), let second = Int(nearest: lanes[2])
        else { return nil }

        self.init(hour: hour, minute: minute, second: second)
    }

    /// Three.
    public static var lanes: Int { 3 }
}
