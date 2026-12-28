// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A kept value as the words a platform's store holds, the same on every host: a key's new value kept as the words
/// of its own kind, and read back as the kind of the key that reads it.
/// Design: docs/design/host/runtime.md#kept-values
@_spi(Host) public enum KeptValueWord {
    /// The key's name and the words its new value is kept as, from the act `persistValue`'s arguments - the name,
    /// then the value; nil where they keep nothing.
    public static func kept(_ arguments: [MemberValue]) -> (name: String, word: String)? {
        guard arguments.count >= 2, let name = arguments[0].name, let word = word(of: arguments[1]) else { return nil }
        return (name, word)
    }

    /// Reads a stored word. A missing entry is nil and an unreadable entry is `.nothing`.
    public static func restored(_ word: String?, as kind: PersistentKind) -> MemberValue? {
        guard let word else { return nil }
        switch kind {
        case .bool: return word == "true" ? .bool(true) : word == "false" ? .bool(false) : .nothing
        case .integer: return integer(word)?.persistentValue ?? .nothing
        case .number: return Double(word).map(MemberValue.number) ?? .nothing
        case .string: return .string(word)
        }
    }

    // Earlier stores wrote integral values in decimal or exponent form. Move the point on digits.
    // Design: docs/design/host/runtime.md#kept-values
    private static func integer(_ word: String) -> Int? {
        if let integer = Int(word) { return integer }
        let negative = word.first == "-"
        let body = word.dropFirst(negative || word.first == "+" ? 1 : 0)
        let parts = body.split(maxSplits: 1, omittingEmptySubsequences: false) { $0 == "e" || $0 == "E" }
        guard let exponent = parts.count == 2 ? Int(parts[1]) : 0 else { return nil }
        let decimal = parts[0].split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard decimal.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }) else { return nil }
        let digits = decimal.joined(separator: "").drop(while: { $0 == "0" })
        if digits.isEmpty { return 0 }
        let fraction = decimal.count == 2 ? decimal[1].count : 0
        let (shift, overflow) = exponent.subtractingReportingOverflow(fraction)
        guard !overflow, shift >= -digits.count, shift <= String(Int.max).count - digits.count else { return nil }
        let drop = max(0, -shift)
        guard digits.suffix(drop).allSatisfy({ $0 == "0" }) else { return nil }
        let magnitude = digits.dropLast(drop) + String(repeating: "0", count: max(0, shift))
        return Int((negative ? "-" : "") + magnitude)
    }

    /// A value as the words of its own kind; nil for a value no key keeps.
    static func word(of value: MemberValue) -> String? {
        if let bool = value.bool { return bool ? "true" : "false" }
        if let number = value.number {
            // A whole number is written whole, so a key of either kind reads it back.
            return Int64(exactly: number).map(String.init) ?? String(number)
        }
        return value.string
    }
}
