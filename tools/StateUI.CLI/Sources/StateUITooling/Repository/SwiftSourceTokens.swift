// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUIToolingProtocol

/// Swift tokens for the Android suite's declarations and literal lists.
/// Design: docs/design/tooling/repository.md#the-android-hosts-suite
struct SwiftSourceTokens {
    enum Token {
        case code(String), literal(String), regex, group(Unicode.Scalar, [Token])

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

    static func read(_ source: String) throws -> [Token] {
        var reader = Self(input: source[...].unicodeScalars)
        return try reader.tokens()
    }

    private mutating func take(_ text: String) -> Bool {
        guard input.starts(with: text.unicodeScalars) else { return false }
        input = input.dropFirst(text.unicodeScalars.count)
        return true
    }

    private mutating func tokens(until end: Unicode.Scalar? = nil) throws -> [Token] {
        var result: [Token] = []
        var separated = true
        while let first = input.first {
            if first == end { input.removeFirst(); return result }
            if first == ")" || first == "]" || first == "}" { throw unreadable("unexpected \(first)") }
            if first.properties.isWhitespace { input.removeFirst(); separated = true; continue }
            let startsToken = separated
            separated = false
            if take("//") {
                input = input.drop { $0 != "\n" && $0 != "\r" }
            } else if take("/*") {
                var depth = 1
                while depth > 0 && !input.isEmpty {
                    if take("/*") { depth += 1 }
                    else if take("*/") { depth -= 1 }
                    else { input.removeFirst() }
                }
                separated = true
                guard depth == 0 else { throw unreadable("unterminated block comment") }
            } else if first == "/", input.dropFirst().first?.properties.isWhitespace == false,
                      startsToken || canStartRegex(after: result.last) {
                try regex(pounds: "")
                result.append(.regex)
            } else if first == "#" || first == "\"" {
                let pounds = String(input.prefix { $0 == "#" })
                _ = take(pounds)
                if input.first == "\"" {
                    result.append(.literal(try string(pounds: pounds)))
                } else if input.first == "/" {
                    try regex(pounds: pounds)
                    result.append(.regex)
                } else if input.starts(with: "if".unicodeScalars), input.dropFirst(2).first.map(SwiftIdentifier.continuation) != true {
                    _ = take("if")
                    result.append(.code("#if"))
                } else {
                    result.append(.code(pounds))
                }
            } else if first == "(" || first == "[" || first == "{" {
                input.removeFirst()
                result.append(.group(first, try tokens(until: first == "(" ? ")" : first == "[" ? "]" : "}")))
            } else if take("`") {
                let name = input.prefix { $0 != "`" }
                input = input[name.endIndex...]
                guard take("`") else { throw unreadable("unterminated identifier") }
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
        if let end { throw unreadable("missing \(end)") }
        return result
    }

    private func unreadable(_ detail: String) -> ToolingError {
        ToolingError(.invalidConfiguration, "Cannot read Android test source: " + detail + ".")
    }

    private func canStartRegex(after previous: Token?) -> Bool {
        guard let previous else { return true }
        guard let word = previous.word else { return false }
        return ["return", "throw", "case", "yield", "try", "await", "in", "where", "if", "guard", "while",
                ":", ";", ",", "=", "!", "?", "&", "|", "+", "-", "*", "%", "<", ">", "~", "^"].contains(word)
    }

    private mutating func regex(pounds: String) throws {
        input.removeFirst()
        let close = "/" + pounds
        let multiline = !pounds.isEmpty && input.drop(while: { $0 == " " || $0 == "\t" }).first.map {
            $0 == "\n" || $0 == "\r"
        } == true
        while let first = input.first {
            if take(close) { return }
            if !multiline && (first == "\n" || first == "\r") { break }
            if input.removeFirst() == "\\", !input.isEmpty { input.removeFirst() }
        }
        throw unreadable("unterminated regex, use #/…/# for ambiguous slashes")
    }

    private mutating func string(pounds: String) throws -> String {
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
            if quote == "\"", input.first == "\n" || input.first == "\r" { break }
            if take(escape) {
                if take("(") { _ = try tokens(until: ")") }
                else if !input.isEmpty { input.removeFirst() }
            } else {
                input.removeFirst()
            }
        }
        throw unreadable("unterminated string")
    }
}
