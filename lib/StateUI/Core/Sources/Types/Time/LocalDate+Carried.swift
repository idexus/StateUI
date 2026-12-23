// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A `LocalDate` on its way to a picker and back: three numbers each way.
// Design: docs/design/types/dates-and-time.md#three-integers-each-way

extension LocalDate: HostRepresentable {
    /// The day back from the three numbers a picker reports - year, month,
    /// day, each the whole number nearest its number. Nil for anything else, so a
    /// report that does not read leaves the handler alone.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard let numbers = memberValue.numbers, numbers.count == 3,
              let year = Int(nearest: numbers[0]),
              let month = Int(nearest: numbers[1]),
              let day = Int(nearest: numbers[2])
        else { return nil }

        self.init(year: year, month: month, day: day)
    }

    /// The same, for a payload's value that may be missing.
    init?(_ value: MemberValue?) {
        guard let value else { return nil }
        self.init(memberValue: value)
    }

    /// Year, month and day as three numbers, the order a picker reports them.
    public var memberValue: MemberValue {
        .numbers([Double(year), Double(month), Double(day)])
    }
}

extension LocalDate: LaneValue {
    /// Year, month and day as three lanes, in that order.
    public var carried: CarriedForm { .lanes([Double(year), Double(month), Double(day)]) }

    /// A day from those three lanes. Nil for any other count, so a report that
    /// does not read leaves the state alone.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 3,
              let year = Int(nearest: lanes[0]), let month = Int(nearest: lanes[1]), let day = Int(nearest: lanes[2])
        else { return nil }

        self.init(year: year, month: month, day: day)
    }

    /// Three.
    public static var lanes: Int { 3 }
}
