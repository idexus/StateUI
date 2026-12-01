// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import StateUI
import XCTest

/// A window's value written down as text and read back: what a restored window is opened for. A value that does not
/// read back loses its window on restoration.
@MainActor
final class JSONTextTests: XCTestCase {
    /// Every shape a `Codable` value takes comes back as it went: nested values, lists, maps, an absent and a present
    /// optional, whole numbers of every width, fractions, a raw-valued choice, and a subclass with its superclass's
    /// members.
    func testEveryCodableShapeComesBackAsItWent() throws {
        let value = Shapes(
            name: "Ada", count: -3, big: Int64.max, small: 200, ratio: 0.1, rough: 2.5, on: true, missing: nil,
            present: 7, list: [1, 2, 3], nested: [[], [Inner(tag: "a")]], map: ["one": 1, "two": 2],
            choice: .second, inner: Inner(tag: "deep"))

        XCTAssertEqual(JSONText.read(Shapes.self, from: try JSONText.write(value)), value)
        XCTAssertEqual(JSONText.read([Int].self, from: try JSONText.write([Int]())), [], "an empty list")
        XCTAssertEqual(JSONText.read(Double.self, from: try JSONText.write(-1.5e-7)), -1.5e-7)

        let subclass = Derived(base: 4, extra: "more")
        let back = try XCTUnwrap(JSONText.read(Derived.self, from: try JSONText.write(subclass)))
        XCTAssertEqual(back.base, 4, "the superclass's member, under its own key")
        XCTAssertEqual(back.extra, "more")
    }

    /// A map keyed by a type that says itself as a key comes back as it went, written as its keys; one keyed by
    /// anything else, as its pairs.
    func testAMapComesBackWhateverItsKeys() throws {
        let named: [Side: Int] = [.left: 1, .right: 2]
        XCTAssertEqual(JSONText.read([Side: Int].self, from: try JSONText.write(named)), named)
        XCTAssertEqual(try JSONText.write(named), #"{"left":1,"right":2}"#)

        let paired: [Inner: Int] = [Inner(tag: "a"): 1, Inner(tag: "b"): 2]
        XCTAssertEqual(JSONText.read([Inner: Int].self, from: try JSONText.write(paired)), paired)
    }

    /// Equal values are written as one text: an object's members by their keys, whatever order its own
    /// `encode(to:)` - a dictionary's, by its hash - hands them over in.
    func testEqualValuesAreWrittenAsOneText() throws {
        var few: [String: Int] = [:]
        var many = [String: Int](minimumCapacity: 512)
        for index in 0..<20 {
            few["key\(index)"] = index
            many["key\(19 - index)"] = 19 - index
        }

        XCTAssertEqual(few, many)
        XCTAssertEqual(try JSONText.write(few), try JSONText.write(many))
        XCTAssertEqual(try JSONText.write(["b": 1, "a": 2]), #"{"a":2,"b":1}"#)
    }

    /// A set and a map keyed by other than words are written in their own order - their hash's - by their own
    /// `encode(to:)`; equal ones are still one text, and read back equal.
    func testEqualSetsAndMapsAreWrittenAsOneText() throws {
        var few = Set<Int>()
        var many = Set<Int>(minimumCapacity: 512)
        var fewMap: [Double: String] = [:]
        var manyMap = [Double: String](minimumCapacity: 512)
        for index in 0..<20 {
            few.insert(index)
            many.insert(19 - index)
            fewMap[Double(index) / 2] = "\(index)"
            manyMap[Double(19 - index) / 2] = "\(19 - index)"
        }

        XCTAssertEqual(try JSONText.write(few), try JSONText.write(many))
        XCTAssertEqual(try JSONText.write(fewMap), try JSONText.write(manyMap))
        XCTAssertEqual(JSONText.read(Set<Int>.self, from: try JSONText.write(few)), few)
        XCTAssertEqual(JSONText.read([Double: String].self, from: try JSONText.write(fewMap)), fewMap)
    }

    /// Words come back whole: a quote, a backslash, a line's end, a tab, a control with no letter, a letter past the
    /// first plane; and a pair of halves written by another hand reads as the one letter it stands for.
    func testEscapedWordsComeBackWhole() throws {
        for words in ["say \"hi\"", "a\\b", "one\ntwo\r", "a\tb", "bell \u{07}", "zażółć 😀", "", "/"] {
            XCTAssertEqual(JSONText.read(String.self, from: try JSONText.write(words)), words, words)
        }
        XCTAssertEqual(JSONText.read(String.self, from: "\"\\ud83d\\ude00 \\u0041\\/\""), "😀 A/")
    }

    /// Text that is no JSON, or no value of the type asked, reads as nothing - never as a value half read; and a
    /// number JSON cannot say is refused as it is written.
    func testTextThatIsNoJSONReadsAsNothing() {
        for text in ["", "{", "[1,", "\"open", "\"\\x\"", "\"\\ud83d\"", "\"\\u12\"", "1 2", "1-2", "tru", "{\"a\" 1}"] {
            XCTAssertNil(JSONText.read(Int.self, from: text) as Int?, text)
            XCTAssertNil(JSONText.read(String.self, from: text) as String?, text)
        }
        XCTAssertNil(JSONText.read(Int.self, from: "\"7\""), "words are no number")
        XCTAssertNil(JSONText.read(Inner.self, from: "{}"), "a member missing")
        XCTAssertThrowsError(try JSONText.write(Double.infinity))
        XCTAssertThrowsError(try JSONText.write([Double.nan]))
    }

    /// A number is read as JSON writes it - a sign only before, no nought leading, digits on both sides of a point -
    /// and one its type cannot hold reads as nothing, as `write` would refuse it; words hold no raw control.
    func testWhatJSONWouldNotWriteReadsAsNothing() {
        for text in ["+1", "01", "-01", ".5", "1.", "-", "1e", "1e+", "--1", "0x1"] {
            XCTAssertNil(JSONText.read(Double.self, from: text), text)
            XCTAssertNil(JSONText.read(Int.self, from: text), text)
        }
        for (text, value) in [("0", 0.0), ("-0", 0.0), ("0.5", 0.5), ("-1.25e-3", -0.00125), ("1E5", 1e5), ("2e+2", 200)] {
            XCTAssertEqual(JSONText.read(Double.self, from: text), value, text)
        }
        XCTAssertNil(JSONText.read(Double.self, from: "1e999"), "past what a Double holds")
        XCTAssertNil(JSONText.read(Float.self, from: "1e100"), "past what a Float holds")
        XCTAssertNil(JSONText.read(String.self, from: "\"a\nb\""), "a raw line feed")
        XCTAssertNil(JSONText.read(String.self, from: "\"a\u{01}b\""), "a raw control")
        XCTAssertNil(JSONText.read(String.self, from: #""\u+041""#), "four hex digits after a \\u")
        XCTAssertNil(JSONText.read(String.self, from: #""\u-041""#))
        XCTAssertEqual(JSONText.read(String.self, from: #""\u0041""#), "A")
        XCTAssertNil(JSONText.read(Int.self, from: "1234567890123456789012345"), "past what an Int holds")
    }

    /// Text nested deeper than any value a window keeps reads as nothing, open or closed, and stops nothing: a link
    /// anyone writes is read by it.
    func testTextNestedPastAnyValueReadsAsNothing() {
        let deep = 100_000
        XCTAssertNil(JSONText.read([Int].self, from: String(repeating: "[", count: deep)))
        XCTAssertNil(JSONText.read([Int].self, from: String(repeating: "[", count: deep) + String(repeating: "]", count: deep)))
        XCTAssertNil(JSONText.read(Inner.self, from: String(repeating: #"{"a":"#, count: deep) + "1" + String(repeating: "}", count: deep)))
        func nested(_ depth: Int) -> String { String(repeating: "[", count: depth) + String(repeating: "]", count: depth) }
        XCTAssertNotNil(JSONText.read(Nested.self, from: nested(256)), "a value nested as deep as a value goes reads whole")
        XCTAssertNil(JSONText.read(Nested.self, from: nested(257)))
    }
}

/// Lists in lists, as deep as a text holds them.
private indirect enum Nested: Decodable {
    case list([Nested])

    init(from decoder: any Decoder) throws {
        self = .list(try [Nested](from: decoder))
    }
}

private struct Inner: Codable, Hashable {
    let tag: String
}

private enum Choice: String, Codable {
    case first, second
}

/// A key that says itself as a key's word.
private enum Side: String, Codable, CodingKeyRepresentable {
    case left, right
}

private struct Shapes: Codable, Equatable {
    let name: String
    let count: Int
    let big: Int64
    let small: UInt8
    let ratio: Double
    let rough: Float
    let on: Bool
    let missing: Int?
    let present: Int?
    let list: [Int]
    let nested: [[Inner]]
    let map: [String: Int]
    let choice: Choice
    let inner: Inner
}

private class Base: Codable {
    let base: Int

    init(base: Int) {
        self.base = base
    }
}

private final class Derived: Base {
    let extra: String

    private enum Keys: String, CodingKey {
        case extra
    }

    init(base: Int, extra: String) {
        self.extra = extra
        super.init(base: base)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        extra = try container.decode(String.self, forKey: .extra)
        try super.init(from: container.superDecoder())
    }

    override func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: Keys.self)
        try container.encode(extra, forKey: .extra)
        try super.encode(to: container.superEncoder())
    }
}
