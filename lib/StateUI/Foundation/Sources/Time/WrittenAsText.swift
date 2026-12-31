// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A value encoded as one string and read back from it: the same text in every language, whatever its fields are named.
/// Design: docs/design/types/dates-and-time.md#one-string-where-it-is-kept
protocol WrittenAsText: Codable, Equatable {
    /// What a text of it looks like, as a failed reading says.
    static var shape: String { get }

    /// The value `written` says; nil for any other text.
    init?(written: String)

    /// The value as its one string.
    var written: String { get }
}

extension WrittenAsText {
    static func read(from decoder: any Decoder) throws -> Self {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let value = Self(written: text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "\"\(text)\" is not \(shape)")
        }
        return value
    }

    /// Writes the string alone where it reads back as this very value: nothing is rounded or folded on the way.
    func write(to encoder: any Encoder) throws {
        guard Self(written: written) == self else {
            throw EncodingError.invalidValue(self, EncodingError.Context(
                codingPath: encoder.codingPath, debugDescription: "\(written) would not be read back: \(Self.shape) is"))
        }
        var container = encoder.singleValueContainer()
        try container.encode(written)
    }
}

/// A whole number in a written date or time: digits alone, padded by hand, with no formatter.
enum WrittenNumber {
    static func isDigits(_ part: Substring) -> Bool {
        !part.isEmpty && part.allSatisfy { ("0"..."9").contains($0) }
    }

    /// The number `part` writes, digits alone and at least one; nil for anything else.
    static func read(_ part: Substring) -> Int? { isDigits(part) ? Int(part) : nil }

    /// `value` in `width` digits at least, a minus before the zeros.
    static func padded(_ value: Int, _ width: Int) -> String {
        let digits = String(value.magnitude)
        return (value < 0 ? "-" : "") + String(repeating: "0", count: max(0, width - digits.count)) + digits
    }
}
