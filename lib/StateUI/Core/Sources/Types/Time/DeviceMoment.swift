// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A moment in the hands of two pickers: `Date` as the device's clock shows it, its day or its time of day edited back
// into the moment that stands. The one place the library names Foundation, and `Date` is all it takes of it.
// Design: docs/design/types/dates-and-time.md#one-moment-in-two-pickers
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

extension Date {
    /// The whole second since 1970 the moment stands in; nil for one no calendar holds.
    fileprivate var second: Int64? {
        let since2001 = timeIntervalSinceReferenceDate.rounded(.down)
        return abs(since2001) < 1e12 ? Int64(since2001) + Self.year2001 : nil
    }

    /// The moment `second` whole seconds since 1970 stand for, with this one's part of a second - as near to it as a
    /// `Date` so far from 2001 tells, and never out of that second.
    fileprivate func moved(from: Int64, to second: Int64) -> Date {
        guard second != from else { return self }
        let start = Double(second - Self.year2001)
        let moved = timeIntervalSinceReferenceDate + Double(second - from)
        return Date(timeIntervalSinceReferenceDate: min(max(moved, start), (start + 1).nextDown))
    }

    /// 1 January 2001 in seconds since 1970: what `Date` counts from.
    fileprivate static let year2001: Int64 = 978_307_200
}

/// `Date` in the device's own zone, as its pickers read and write it.
@MainActor
enum DeviceMoment {
    /// The clock of the device's zone as its host answers it; nil before a host has said.
    static var clock: HostLocalClock?

    private static var zoned: ZonedClock? { clock.map { ZonedClock(offset: $0.utcOffset) } }

    /// The day the device's clock shows at `moment`; nil where it shows none, which is said once.
    static func day(at moment: Date) -> LocalDate? { shown(at: moment)?.day }

    /// The time of day it shows there, to the second.
    static func time(at moment: Date) -> LocalTime? {
        shown(at: moment).map { LocalTime(hour: $0.second / 3_600, minute: $0.second % 3_600 / 60, second: $0.second % 60) }
    }

    private static func shown(at moment: Date) -> (day: LocalDate, second: Int)? {
        if let second = moment.second, let shown = zoned?.shown(at: second) { return shown }
        complain("A picker was given a `Date` the device's calendar shows no day for; it goes on showing the one it had.")
        return nil
    }

    /// `moment` on another day, its time of day as it stands; nil where the clock never showed that time there.
    static func moment(_ moment: Date, on day: LocalDate) -> Date? {
        guard let from = moment.second, let to = zoned?.edited(from, day: day) else { return nil }
        return moment.moved(from: from, to: to)
    }

    /// `moment` at another time of its day: the hour and the minute picked, and the second where the field sets them.
    static func moment(_ moment: Date, at time: LocalTime) -> Date? {
        guard (0..<24).contains(time.hour), (0..<60).contains(time.minute), (0..<60).contains(time.second),
              let from = moment.second, let zoned, let shown = zoned.shown(at: from) else { return nil }
        let second = time.hour * 3_600 + time.minute * 60 + (clock?.setsSeconds == true ? time.second : shown.second % 60)
        return zoned.edited(from, second: second).map { moment.moved(from: from, to: $0) }
    }
}

extension Binding where Value == Date {
    /// The moment as `part` of what the device's clock shows, kept on the state under `name`: worked out again as the
    /// moment or the device's zone turns, a picked one laid into the moment that stands then.
    /// Design: docs/design/types/dates-and-time.md#one-moment-in-two-pickers
    func edited<Part: CarriedValue>(
        _ name: StaticString, unshown: Part, read: @escaping (Date) -> Part?, lay: @escaping (Date, Part) -> Date?
    ) -> Binding<Part> {
        let reach = reach
        let derived = storage.derived(Part.self, at: PathNumber().appending(name)) { [storage] in
            ConversionScope.run { read(storage.value) ?? unshown }
        }
        let conversion = derived.conversion ?? Conversion()
        conversion.declare(
            derived, from: [anyReach, StandardEnvironment.locale.zone.anyReach],
            upstream: storage.conversion.map { [$0] } ?? []
        ) { reach().flatMap { read($0.value) } }
        conversion.declareBack { value in
            guard let part = value as? Part, let source = reach() else { return nil }
            guard let moment = lay(source.value, part) else {
                return [BackCandidate(source, source.value, impossible: "the device's clock never shows the \(name) picked "
                    + "there; the moment stands as it was")]
            }
            return [BackCandidate(source, moment)]
        }
        return Binding<Part>(over: derived)
    }
}
