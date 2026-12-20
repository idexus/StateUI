// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Swift tokens for the Android suite's declarations and literal lists.
/// Design: docs/design/tooling/repository.md#the-android-hosts-suite
struct SwiftSourceTokens {
    enum Token {
        case code(String), literal(String), group(Unicode.Scalar, [Token])

        var word: String? {
            guard case .code(let text) = self else { return nil }
            return text
        }

        func contents(_ opening: Unicode.Scalar) -> [Token]? {
            guard case .group(opening, let tokens) = self else { return nil }
            return tokens
        }
    }

    private var input: Substring.UnicodeScalarView

    static func read(_ source: String) -> [Token] {
        var reader = Self(input: source[...].unicodeScalars)
        return reader.tokens()
    }

    private mutating func take(_ text: String) -> Bool {
        guard input.starts(with: text.unicodeScalars) else { return false }
        input = input.dropFirst(text.unicodeScalars.count)
        return true
    }

    private mutating func tokens(until end: Unicode.Scalar? = nil) -> [Token] {
        var result: [Token] = []
        while let first = input.first {
            if first == end { input.removeFirst(); break }
            if first.properties.isWhitespace { input.removeFirst(); continue }
            if take("//") {
                input = input.drop { $0 != "\n" && $0 != "\r" }
            } else if take("/*") {
                var depth = 1
                while depth > 0 && !input.isEmpty {
                    if take("/*") { depth += 1 }
                    else if take("*/") { depth -= 1 }
                    else { input.removeFirst() }
                }
            } else if first == "#" || first == "\"" {
                let pounds = String(input.prefix { $0 == "#" })
                _ = take(pounds)
                if input.first == "\"" {
                    result.append(.literal(string(pounds: pounds)))
                } else {
                    result.append(.code(pounds))
                }
            } else if first == "(" || first == "[" || first == "{" {
                input.removeFirst()
                result.append(.group(first, tokens(until: first == "(" ? ")" : first == "[" ? "]" : "}")))
            } else if take("`") {
                let name = input.prefix { $0 != "`" }
                input = input[name.endIndex...]
                _ = take("`")
                result.append(.code(String(name)))
            } else {
                let name = input.prefix(while: SwiftIdentifier.continuation)
                if name.isEmpty {
                    result.append(.code(String(input.removeFirst())))
                } else {
                    input = input[name.endIndex...]
                    result.append(.code(String(name)))
                }
            }
        }
        return result
    }

    private mutating func string(pounds: String) -> String {
        let quote = take("\"\"\"") ? "\"\"\"" : String(input.removeFirst())
        let close = quote + pounds
        let escape = "\\" + pounds
        let original = input
        while !input.isEmpty {
            let end = input.startIndex
            if input.starts(with: close.unicodeScalars) {
                let value = String(original[..<end])
                _ = take(close)
                return value
            }
            if take(escape) {
                if take("(") { _ = tokens(until: ")") }
                else if !input.isEmpty { input.removeFirst() }
            } else {
                input.removeFirst()
            }
        }
        return ""
    }
}
