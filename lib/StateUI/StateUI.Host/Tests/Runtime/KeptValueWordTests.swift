// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A kept value as the words every host's store holds.
@MainActor
final class KeptValueWordTests: XCTestCase {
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
        XCTAssertNil(KeptValueWord.restored("three", as: .integer))
    }

    /// Words of another kind under a boolean key - a number an older version kept, text, a case or a suffix - read
    /// as none, so the key's declared value stands: only the two words a boolean is kept as read.
    func testWordsOfAnotherKindUnderABooleanKeyReadAsNone() {
        for word in ["37", "garbage", "", "TRUE", "false suffix"] {
            XCTAssertNil(KeptValueWord.restored(word, as: .bool), "\"\(word)\" is no boolean")
        }
        XCTAssertEqual(KeptValueWord.restored("false", as: .bool), .bool(false))
    }
}
