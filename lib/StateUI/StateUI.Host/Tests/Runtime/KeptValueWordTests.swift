// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A kept value as the words every host's store holds.
@MainActor
final class KeptValueWordTests: XCTestCase {
    func testAnIntegerSurvivesItsSettingsFileExactly() throws {
        var values = [Int.max, Int.min, -27, 0, 2048]
        if let edge = Int(exactly: Int64(9_007_199_254_740_992)) {
            values += [edge - 1, edge, edge + 1, -edge - 1, -edge, -edge + 1]
        }
        for value in values {
            var file = KeptValuesText("")
            XCTAssertTrue(file.keep([.name("count"), value.persistentValue]))
            XCTAssertEqual(file.text, "count\t\(value)\n")
            let restored = KeptValuesText(file.text).value(named: "count", as: .integer)
            XCTAssertEqual(Int(persistentValue: try XCTUnwrap(restored)), value)
        }
    }

    func testAnIntegerReadsExactLegacyDecimalsButNeverRounds() {
        let cases: [(String, Int)] = [("7", 7), ("-42.000", -42), ("1.20e+2", 120), ("-240E-1", -24), ("0e-500", 0)]
        for (word, expected) in cases {
            XCTAssertEqual(KeptValueWord.restored(word, as: .integer), expected.persistentValue, word)
        }
        if let large = Int(exactly: Int64(9_007_199_254_740_993)) {
            XCTAssertEqual(KeptValueWord.restored("9.007199254740993e15", as: .integer), large.persistentValue)
        }
        for text in ["1.75", "1.0000000000000000001", "1e-500", "NaN", "-inf", "1.2.3", "1e", "1e+",
                     "1e9223372036854775807", "1.2e-9223372036854775808", "9223372036854775808", "-9223372036854775809"] {
            XCTAssertEqual(KeptValueWord.restored(text, as: .integer), .nothing, text)
        }
    }

    func testAnUnreadableEntryDiffersFromAnAbsentKey() {
        let file = KeptValuesText("flag\tperhaps\ncount\t2.5\nscale\tabc\n")
        XCTAssertNil(file.value(named: "missing", as: .integer))
        XCTAssertEqual(file.value(named: "count", as: .integer), .nothing)
        XCTAssertEqual(file.value(named: "flag", as: .bool), .nothing)
        XCTAssertEqual(file.value(named: "scale", as: .number), .nothing)
    }

    /// A value is kept as the words of its own kind - a whole number whole - and read back as the kind of the key
    /// that reads it; a value no key keeps keeps nothing.
    func testAValueIsKeptAsItsOwnKindAndReadAsItsKeys() {
        XCTAssertEqual(KeptValueWord.kept([.name("count"), .number(3)])?.word, "3")
        XCTAssertEqual(KeptValueWord.kept([.name("scale"), .number(1.5)])?.word, "1.5")
        XCTAssertEqual(KeptValueWord.kept([.name("name"), .string("Ada")])?.word, "Ada")
        XCTAssertEqual(KeptValueWord.kept([.name("loud"), .bool(true)])?.word, "true")
        XCTAssertNil(KeptValueWord.kept([.name("points"), .numbers([1, 2])]))

        XCTAssertEqual(KeptValueWord.restored("3", as: .integer), .number(3))
        XCTAssertEqual(KeptValueWord.restored("1.5", as: .number), .number(1.5))
        XCTAssertEqual(KeptValueWord.restored("true", as: .bool), .bool(true))
        XCTAssertEqual(KeptValueWord.restored("true", as: .string), .string("true"), "a text that reads as a word")
        XCTAssertEqual(KeptValueWord.restored("three", as: .integer), .nothing)
    }

    /// Words of another kind under a boolean key - a number an older version kept, text, a case or a suffix - read
    /// as none, so the key's declared value stands: only the two words a boolean is kept as read.
    func testWordsOfAnotherKindUnderABooleanKeyReadAsNone() {
        for word in ["37", "garbage", "", "TRUE", "false suffix"] {
            XCTAssertEqual(KeptValueWord.restored(word, as: .bool), .nothing, "\"\(word)\" is no boolean")
        }
        XCTAssertEqual(KeptValueWord.restored("false", as: .bool), .bool(false))
    }
}
