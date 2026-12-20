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
        case start, pass, known, fail, skip

        init?(_ character: Character?) {
            switch character {
            case "◇", "◊", "\u{1007c8}": self = .start
            case "✔", "√", "\u{10105b}": self = .pass
            case "━", "-", "\u{100882}": self = .known
            case "✘", "×", "\u{100884}": self = .fail
            case "➜", "\u{10065f}": self = .skip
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
        switch continuation {
        case .name(let mark): return displayName(text[...], mark: mark)
        case .reason: return finishReason(text[...])
        case nil: break
        }
        guard let mark = Mark(text.first), let prefix = text.dropFirst().prefixMatch(of: /[ ]{1,2}Test[ ]/) else {
            return running ? .other : nil
        }
        let body = text[prefix.range.upperBound...]
        if mark == .start, body == "run started." {
            running = true
            return .other
        }
        if body.first == "\"" {
            continuation = .name(mark)
            return displayName(body.dropFirst(), mark: mark)
        }
        if let summary = body.prefixMatch(of: /run with ([0-9]+) test(s?)(?: in ([0-9]+) suite(s?))?/),
           let tests = count(summary.1, plural: summary.2),
           summary.3.map({ count($0, plural: summary.4 ?? "") != nil }) ?? true,
           let status = timed(body[summary.range.upperBound...], mark: mark) {
            running = false
            return status == .passed && tests > 0 ? .summary : .other
        }
        let function = /(?:`[^`]+`|[^\s"()`:]+)\((?:(?:`[^`]+`|[^\s"()`:]+):)*\)/
        guard let name = body.prefixMatch(of: function) else { return .other }
        return ending(body[name.range.upperBound...], mark: mark) ?? .other
    }

    private func count(_ digits: Substring, plural: Substring) -> Int? {
        guard digits == "0" || digits.first != "0", let value = Int(digits),
              (value == 1) == plural.isEmpty else { return nil }
        return value
    }

    private mutating func displayName(_ body: Substring, mark: Mark) -> Record {
        for quote in body.indices where body[quote] == "\"" {
            if let record = ending(body[body.index(after: quote)...], mark: mark) { return record }
        }
        return .other
    }

    private mutating func finishReason(_ text: Substring) -> Record {
        guard text.hasSuffix("\"") || text.hasSuffix("\".") else {
            continuation = .reason
            return .other
        }
        continuation = nil
        return .outcome(.skipped)
    }

    /// The same suffix follows a closing display quote or the function's parameter list.
    private mutating func ending(_ text: Substring, mark: Mark) -> Record? {
        let record: Record
        switch mark {
        case .start:
            guard text == " started." else { return nil }
            record = .other
        case .skip:
            let prefix = " skipped: \""
            if text.hasPrefix(prefix) { return finishReason(text.dropFirst(prefix.count)) }
            guard text == " skipped" || text == " skipped." else { return nil }
            record = .outcome(.skipped)
        case .pass, .known, .fail:
            if mark != .pass, text.prefixMatch(of: /[ ]recorded (?:a known|an) issue(?: |$)/) != nil {
                record = .other
            } else {
                var suffix = text
                if let cases = text.prefixMatch(of: /[ ]with ([0-9]+) test case(s?)/) {
                    guard let total = count(cases.1, plural: cases.2), total > 0 else { return nil }
                    suffix = text[cases.range.upperBound...]
                }
                guard let status = timed(suffix, mark: mark) else { return nil }
                record = .outcome(status)
            }
        }
        continuation = nil
        return record
    }

    private func timed(_ text: Substring, mark: Mark) -> SuiteResult.Status? {
        guard let result = text.wholeMatch(of: /[ ](passed|failed) after [0-9]+(?:\.[0-9]+)? seconds(?: with ([1-9][0-9]*) (known )?issue(s?)(?: \(including ([1-9][0-9]*) known issue(s?)\))?)?\./) else {
            return nil
        }
        if let total = result.2 {
            guard let all = count(total, plural: result.4 ?? ""), all > 0 else { return nil }
            if let known = result.5 {
                guard mark == .fail, let part = count(known, plural: result.6 ?? ""), part > 0, part < all else { return nil }
            }
        }
        switch (mark, result.1) {
        case (.pass, "passed") where result.2 == nil || result.3 != nil: return .passed
        case (.known, "passed") where result.3 != nil: return .passed
        case (.fail, "failed") where result.3 == nil: return .failed
        default: return nil
        }
    }
}
