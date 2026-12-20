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
            case "◇", "\u{1007c8}": self = .start
            case "✔", "\u{10105b}": self = .pass
            case "\u{100882}": self = .known
            case "✘", "\u{100884}": self = .fail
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
        case .name(let mark): return finish(text[...], mark: mark)
        case .reason: return finishReason(text[...])
        case nil: break
        }
        guard let mark = Mark(text.first),
              let record = text.dropFirst().wholeMatch(of: /[ ]{1,2}Test (.+)/) else {
            return running ? .other : nil
        }
        let body = record.1
        if mark == .start, body == "run started." {
            running = true
            return .other
        }
        if body.first == "\"" {
            continuation = .name(mark)
            return finish(body.dropFirst(), mark: mark)
        }
        return finish(body, mark: mark)
    }

    private mutating func finishReason(_ text: Substring) -> Record {
        guard text.hasSuffix("\"") || text.hasSuffix("\".") else {
            continuation = .reason
            return .other
        }
        continuation = nil
        return .outcome(.skipped)
    }

    private mutating func finish(_ body: Substring, mark: Mark) -> Record {
        if case .name = continuation {
            for quote in body.indices where body[quote] == "\"" {
                if let record = ending(body[body.index(after: quote)...], mark: mark) { return record }
            }
        } else if let summary = body.wholeMatch(of: /run with ([0-9]+) tests?(?: in [0-9]+ suites?)?( .+)/),
                  let status = timed(summary.2, mark: mark) {
            running = false
            return status == .passed && (Int(summary.1) ?? 0) > 0 ? .summary : .other
        } else if let function = body.prefixMatch(of: /[^\s"(]+\([^()\s]*\)/) {
            return ending(body[function.range.upperBound...], mark: mark) ?? .other
        }
        return .other
    }

    /// The same suffix follows a closing display quote or the function's parameter list.
    private mutating func ending(_ text: Substring, mark: Mark) -> Record? {
        let record: Record
        switch mark {
        case .start:
            guard text == " started." else { return nil }
            record = .other
        case .skip:
            guard let skip = text.wholeMatch(of: /[ ]skipped(?:\.|: "(.*))?/) else { return nil }
            if let reason = skip.1 { return finishReason(reason) }
            record = .outcome(.skipped)
        case .pass, .known, .fail:
            if mark != .pass, text.wholeMatch(of: /[ ]recorded (?:a known|an) issue(?: .*)?/) != nil {
                record = .other
            } else {
                let count = text.prefixMatch(of: /[ ]with (?:1 test case|(?:[2-9]|[1-9][0-9]+) test cases)/)
                let suffix = text[(count?.range.upperBound ?? text.startIndex)...]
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
            guard (total == "1") == (result.4 == "") else { return nil }
            if let known = result.5 {
                guard mark == .fail, (known == "1") == (result.6 == ""),
                      let all = Int(total), let part = Int(known), part < all else { return nil }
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
