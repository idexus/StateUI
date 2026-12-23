// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A `LocalTime` on its way to a picker and back: four numbers each way, the millisecond too, which no picker shows.
// Design: docs/design/types/dates-and-time.md#whole-seconds

extension LocalTime: HostRepresentable {
    /// The time back from the four numbers a picker reports - hour, minute,
    /// second, millisecond, each the whole number nearest its number. Nil for
    /// anything else, so a report that does not read leaves the handler alone.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard let numbers = memberValue.numbers, numbers.count == Self.lanes,
              let hour = Int(nearest: numbers[0]),
              let minute = Int(nearest: numbers[1]),
              let second = Int(nearest: numbers[2]),
              let millisecond = Int(nearest: numbers[3])
        else { return nil }

        self.init(hour: hour, minute: minute, second: second, millisecond: millisecond)
    }

    /// The same, for a payload's value that may be missing.
    init?(_ value: MemberValue?) {
        guard let value else { return nil }
        self.init(memberValue: value)
    }

    /// Hour, minute, second and millisecond as four numbers, the order a picker
    /// reports them; one picked has a millisecond of 0.
    public var memberValue: MemberValue {
        .numbers([Double(hour), Double(minute), Double(second), Double(millisecond)])
    }
}

extension LocalTime: LaneValue {
    /// Hour, minute, second and millisecond as four lanes: a state a picker
    /// shows keeps the time it holds whole.
    public var carried: CarriedForm {
        .lanes([Double(hour), Double(minute), Double(second), Double(millisecond)])
    }

    /// A time from those four lanes. Nil for any other count, so a report
    /// that does not read leaves the state alone.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried else { return nil }
        self.init(memberValue: .numbers(lanes))
    }

    /// Four.
    public static var lanes: Int { 4 }
}
