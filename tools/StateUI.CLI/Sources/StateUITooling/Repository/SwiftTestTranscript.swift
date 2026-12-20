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

    private var running = false
    private var quoted: Mark?

    /// A nil result leaves the line to another runner. A display name can span several lines.
    mutating func read(_ text: String) -> Record? {
        if let quoted { return finish(text[...], mark: quoted) }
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
            quoted = mark
            return finish(body.dropFirst(), mark: mark)
        }
        return finish(body, mark: mark)
    }

    private mutating func finish(_ body: Substring, mark: Mark) -> Record {
        if mark == .start {
            if body.hasSuffix("\" started.") { quoted = nil }
            return .other
        }
        if mark == .skip {
            guard let skip = body.wholeMatch(of: /(.+) skipped(?:: ".*")?\.?/),
                  quoted == nil || skip.1.last == "\"" else { return .other }
            quoted = nil
            return .outcome(.skipped)
        }
        guard let result = body.wholeMatch(of: /(.+) (passed|failed) after [0-9]+(?:\.[0-9]+)? seconds(?: with ([0-9]+) (known )?issues?)?\./),
              quoted == nil || result.1.last == "\"" else {
            if quoted != nil, mark == .known || mark == .fail,
               body.wholeMatch(of: /.*" recorded (?:a known|an) issue(?: .*)?/) != nil { quoted = nil }
            return .other
        }
        let summary = quoted == nil && result.1.hasPrefix("run with ")
        quoted = nil
        if summary { running = false }
        let status: SuiteResult.Status
        switch (mark, result.2) {
        case (.pass, "passed") where result.3 == nil || result.4 != nil:
            status = .passed
        case (.known, "passed") where result.4 != nil && (result.3.flatMap { Int($0) } ?? 0) > 0:
            status = .passed
        case (.fail, "failed"):
            status = .failed
        default:
            return .other
        }
        if summary {
            guard status == .passed,
                  result.1.wholeMatch(of: /run with [1-9][0-9]* tests?(?: in [0-9]+ suites?)?/) != nil else { return .other }
            return .summary
        }
        return .outcome(status)
    }
}
