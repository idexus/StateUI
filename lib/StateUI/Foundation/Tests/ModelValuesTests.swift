// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIFoundation
import XCTest

/// The model's days, times and zone names as data: one string each, and the value read back the value written.
final class ModelValuesTests: XCTestCase {
    private struct Office: Codable, Equatable {
        var openedOn: LocalDate
        var opensAt: LocalTime
        var closesAt: LocalTime
        var timeZone: TimeZoneName
    }

    private struct Visit: Codable, Hashable {
        var startsAt: LocalDateTime
        var timeZone: TimeZoneName
        var moved: LocalDate?
    }

    private func written(_ value: some Encodable) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    private func read<Value: Decodable>(_ type: Value.Type, _ text: String) throws -> Value {
        try JSONDecoder().decode(type, from: Data(text.utf8))
    }

    /// The form the data has, whatever the fields are named in Swift.
    func testAModelIsWrittenAsStrings() throws {
        let office = Office(
            openedOn: LocalDate(year: 2020, month: 5, day: 1), opensAt: LocalTime(hour: 8, minute: 0),
            closesAt: LocalTime(hour: 16, minute: 30, second: 15, millisecond: 237), timeZone: "Europe/Warsaw")
        let text = #"{"closesAt":"16:30:15.237","openedOn":"2020-05-01","opensAt":"08:00:00","timeZone":"Europe/Warsaw"}"#
        XCTAssertEqual(try written(office), text)
        XCTAssertEqual(try read(Office.self, text), office)

        let visit = Visit(
            startsAt: LocalDateTime(
                date: LocalDate(year: 2026, month: 12, day: 24),
                time: LocalTime(hour: 14, minute: 30, second: 15, millisecond: 237)), timeZone: "Mars/Base")
        let said = #"{"startsAt":"2026-12-24T14:30:15.237","timeZone":"Mars/Base"}"#
        XCTAssertEqual(try written(visit), said, "a zone nobody knows is kept as it was named")
        XCTAssertEqual(try read(Visit.self, said), visit)
    }

    /// Whatever is written reads back as itself: every part of a second, years before the first and past the fourth digit,
    /// the furthest an `Int` holds.
    func testWhatIsWrittenReadsBackAsItself() throws {
        for millisecond in [0, 1, 7, 100, 237, 999] {
            let time = LocalTime(hour: 7, minute: 30, second: 15, millisecond: millisecond)
            XCTAssertEqual(try read([LocalTime].self, written([time])), [time])
        }
        for year in [0, -5, 7, 12_026, Int.max, Int.min] {
            let day = LocalDate(year: year, month: 3, day: 1)
            XCTAssertEqual(try read([LocalDate].self, written([day])), [day], "\(year)")
        }
        XCTAssertEqual(try written([LocalDate(year: -5, month: 3, day: 1)]), #"["-0005-03-01"]"#)
        XCTAssertEqual(try written([LocalTime(hour: 7, minute: 30, second: 15, millisecond: 7)]), #"["07:30:15.007"]"#)
        XCTAssertEqual(try read([LocalTime?].self, #"["09:30",null]"#), [LocalTime(hour: 9, minute: 30), nil])
        XCTAssertEqual(try read([LocalDate].self, #"["2026-8-2"]"#), [LocalDate(year: 2026, month: 8, day: 2)])
    }

    /// Another shape is refused with the field it stood in: no midnight, no today, no nought in its place.
    func testAnotherShapeIsRefusedWithItsPlace() throws {
        let bad = [
            #""2026-12-24T14:30:15Z""#, #""2026-12-24T14:30:15+01:00""#, #""2026-12-24T14:30-01:00""#, #""2026-12-24""#,
            #""T14:30""#, #""2026-12-24T""#, #""2026-12-24TT14:30""#, #""2026-12-24 14:30""#, #""2026-12-24t14:30""#,
            #""2026-12-24T09:30:05.12""#, "12", "null", "{}",
        ]
        for value in bad {
            XCTAssertThrowsError(try read(Visit.self, #"{"startsAt":\#(value),"timeZone":"UTC"}"#), value) { error in
                let path: [any CodingKey] = switch error as? DecodingError {
                case .dataCorrupted(let context), .typeMismatch(_, let context), .valueNotFound(_, let context): context.codingPath
                default: []
                }
                XCTAssertEqual(path.map(\.stringValue), ["startsAt"], value)
            }
        }
        for value in [#""09:30:05.12""#, #""9""#, #""""#, #""-1:00""#, "930"] {
            XCTAssertThrowsError(try read([LocalTime].self, "[\(value)]"), value)
        }
    }

    /// What no text says is refused at the writing, not read back as another time.
    func testAValueNoTextSaysIsRefusedAtTheWriting() {
        let times = [
            LocalTime(hour: -1, minute: 0), LocalTime(hour: 1, minute: 0, millisecond: 1_000),
            LocalTime(hour: 1, minute: 0, millisecond: -1),
        ]
        for time in times {
            XCTAssertThrowsError(try written([time]), "\(time)") { XCTAssertTrue($0 is EncodingError, "\($0)") }
        }
        XCTAssertThrowsError(try written([LocalDate(year: 2026, month: -1, day: 1)]))
        XCTAssertEqual(try written([LocalDate(year: 2026, month: 2, day: 31)]), #"["2026-02-31"]"#, "no calendar stands here")
    }

    /// Two are compared as written: over midnight, and by one millisecond.
    func testTwoAreComparedAsWritten() {
        let eve = LocalDate(year: 2026, month: 12, day: 24), day = LocalDate(year: 2026, month: 12, day: 25)
        let late = LocalDateTime(date: eve, time: LocalTime(hour: 23, minute: 59, second: 59, millisecond: 999))
        let early = LocalDateTime(date: day, time: LocalTime(hour: 0, minute: 0))
        XCTAssertLessThan(late, early)
        var next = early
        next.time.millisecond = 1
        XCTAssertLessThan(early, next)
        XCTAssertEqual(Set([early, next, early]).count, 2)
        XCTAssertEqual([next, late, early].sorted(), [late, early, next])
    }
}
