// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUIToolingProtocol

/// Frames Swift Testing output before the caller looks for XCTest cases or progress.
/// Design: docs/design/tooling/tests.md#every-name-matches
struct SwiftTestTranscript {
    enum Record {
        case other, summary, outcome(SuiteResult.Status)
    }

    private enum Mark {
        case start, pass, known, fail, skip, warning

        init?(_ scalar: Unicode.Scalar?) {
            switch scalar {
            case "◇", "◊", "\u{1007c8}": self = .start
            case "✔", "√", "\u{10105b}": self = .pass
            case "━", "-", "\u{100882}": self = .known
            case "✘", "×", "\u{100884}": self = .fail
            case "➜", "\u{10065f}": self = .skip
            case "⚠", "▲", "\u{1001ff}": self = .warning
            default: return nil
            }
        }
    }

    private enum Continuation {
        case name(Mark), reason
    }

    private var running = false
    private var continuation: Continuation?

    /// A nil result leaves the line to another runner. A display name can span several lines.
    mutating func read(_ text: String) -> Record? {
        var body = text[...].unicodeScalars
        switch continuation {
        case .name(let mark): return displayName(body, mark: mark)
        case .reason: return finishReason(body)
        case nil: break
        }
        guard let mark = Mark(body.popFirst()) else { return running ? .other : nil }
        if mark == .warning { _ = body.take("\u{fe0e}") }
        guard body.take(" Test ") || body.take("  Test ") else { return running ? .other : nil }
        if mark == .start, body.take("run started."), body.isEmpty {
            running = true
            return .other
        }
        if body.take("\"") {
            continuation = .name(mark)
            return displayName(body, mark: mark)
        }
        if body.take("run with ") {
            guard let tests = body.countOf("test"), body.take(" in "), body.countOf("suite") != nil,
                  mark != .skip, let status = timed(&body, mark: mark), body.take("."), body.isEmpty else { return .other }
            running = false
            return status == .passed && tests > 0 ? .summary : .other
        }
        guard let parameters = body.functionName() else { return .other }
        return ending(body, mark: mark, parameters: parameters) ?? .other
    }

    private mutating func displayName(_ body: Scalars, mark: Mark) -> Record {
        for quote in body.indices where body[quote] == "\"" {
            var tail = body[body.index(after: quote)...]
            var parameters = Parameters.unknown
            if tail.take(" (aka '") {
                guard let signature = tail.functionName(), tail.take("')") else { continue }
                parameters = signature
            }
            if let record = ending(tail, mark: mark, parameters: parameters) { return record }
        }
        return .other
    }

    private mutating func finishReason(_ text: Scalars) -> Record {
        guard text.last == "\"" else {
            continuation = .reason
            return .other
        }
        continuation = nil
        return .outcome(.skipped)
    }

    private mutating func ending(_ text: Scalars, mark: Mark, parameters: Parameters) -> Record? {
        var tail = text
        if mark == .start {
            guard tail.take(" started") else { return nil }
            if tail.take(" (repetition ") {
                guard parameters != .present, let iteration = tail.number(), iteration > 1, tail.take(")") else { return nil }
            }
            guard tail.take("."), tail.isEmpty else { return nil }
            continuation = nil
            return .other
        }
        if mark == .warning && tail.take(" recorded a warning")
            || mark == .known && tail.take(" recorded a known issue")
            || mark == .fail && tail.take(" recorded an issue") {
            continuation = nil
            return .other
        }
        let status: SuiteResult.Status
        var hasCount = false
        if mark == .skip, tail.take(" skipped") {
            status = .skipped
        } else {
            guard mark != .skip || parameters != .present else { return nil }
            hasCount = tail.take(" with ")
            if hasCount {
                guard mark != .skip, parameters != .empty, let count = tail.countOf("test case"), count > 0 else { return nil }
            }
            guard let result = timed(&tail, mark: mark) else { return nil }
            status = result
        }
        if mark == .skip, tail.take(": \"") { return finishReason(tail) }
        guard tail.take("."), tail.isEmpty else { return nil }
        continuation = nil
        if parameters == .present && status != .skipped && !hasCount { return .other }
        return .outcome(status)
    }

    private func timed(_ tail: inout Scalars, mark: Mark) -> SuiteResult.Status? {
        let status: SuiteResult.Status
        switch mark {
        case .pass, .known: status = .passed
        case .fail: status = .failed
        case .skip: status = .skipped
        default: return nil
        }
        let verb = status == .skipped ? "was cancelled" : status.rawValue
        guard tail.take(" \(verb) after "), tail.number() != nil,
              tail.take("."), tail.digits()?.count == 3, tail.take(" seconds") else { return nil }
        if !tail.take(" with ") { return mark == .fail || mark == .known ? nil : status }
        if mark == .fail {
            guard let total = tail.countOf("issue"), total > 0 else { return nil }
            if tail.take(" (including ") {
                guard let counts = tail.nonfatalCounts(), tail.take(")"),
                      counts.warnings < total, counts.known < total - counts.warnings else { return nil }
            }
        } else {
            guard let counts = tail.nonfatalCounts(), mark == .skip || (mark == .known) == (counts.known > 0) else { return nil }
        }
        return status
    }
}

private enum Parameters { case unknown, empty, present }

private typealias Scalars = Substring.UnicodeScalarView

private extension Scalars {
    mutating func take(_ token: String) -> Bool {
        guard starts(with: token.unicodeScalars) else { return false }
        self = dropFirst(token.unicodeScalars.count)
        return true
    }

    mutating func digits() -> Scalars? {
        let number = prefix { (48...57).contains($0.value) }
        guard !number.isEmpty else { return nil }
        self = self[number.endIndex...]
        return number
    }

    mutating func number() -> Int? {
        guard let digits = digits(), digits.first != "0" || digits.count == 1 else { return nil }
        return Int(String(digits))
    }

    mutating func countOf(_ noun: String) -> Int? {
        var tail = self
        guard let number = tail.number(), tail.take(" " + noun),
              tail.take("s") == (number != 1) else { return nil }
        self = tail
        return number
    }

    mutating func nonfatalCounts() -> (warnings: Int, known: Int)? {
        let warnings = countOf("warning")
        if let warnings {
            guard warnings > 0 else { return nil }
            if !take(" and ") { return (warnings, 0) }
        }
        guard let known = countOf("known issue"), known > 0 else { return nil }
        return (warnings ?? 0, known)
    }

    mutating func functionName() -> Parameters? {
        guard identifier(before: "(") else { return nil }
        if take(")") { return .empty }
        repeat {
            guard identifier(before: ":") else { return nil }
        } while !take(")")
        return .present
    }

    mutating func identifier(before delimiter: Unicode.Scalar) -> Bool {
        if take("`") {
            let raw = prefix { $0 != "`" }
            guard SwiftIdentifier.acceptsRaw(raw) else { return false }
            self = self[raw.endIndex...]
            guard take("`") else { return false }
        } else {
            let name = prefix { $0 != delimiter }
            guard SwiftIdentifier.accepts(name) || delimiter == ":" && name.elementsEqual(["_"]) else { return false }
            self = self[name.endIndex...]
        }
        return popFirst() == delimiter
    }
}
