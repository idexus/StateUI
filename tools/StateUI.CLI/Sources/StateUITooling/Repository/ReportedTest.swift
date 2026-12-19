// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// A test as a run reports it: its class, its module left out, and its method, a numbered part's `@1/2` left out.
/// Design: docs/design/tooling/tests.md#every-name-matches
struct ReportedTest: Hashable, Sendable {
    let type: String
    let method: String

    /// The tests `lines` report ran: a test's record (`records(in:)`) naming its class, and SwiftPM's parallel
    /// progress (`[1/9] Testing Module.Class/test`), each a whole line.
    static func reported(in lines: [String]) -> Set<ReportedTest> {
        var found = Set(records(in: lines).compactMap(\.test))
        for line in lines {
            let record = line.trimmingCharacters(in: .whitespaces)
            if let match = record.wholeMatch(of: /\[\d+\/\d+\] Testing (?<type>[\w.]+)\/(?<method>\w+)/) {
                found.insert(ReportedTest(qualified: match.type, method: match.method))
            }
        }
        return found
    }

    /// How the tests `lines` report finished - `passed`, `failed` or `skipped` - XCTest's cases and Swift Testing's
    /// tests alike; Swift Testing's summary of its run, a start and anything else a test prints is no record.
    static func outcomes(in lines: [String]) -> [Substring] {
        records(in: lines).map(\.outcome)
    }

    /// A test's record in a run's output - each a whole line, read to its end: XCTest's case on Apple's platforms
    /// (`Test Case '-[Module.Class test]' passed (0.010 seconds).`) and elsewhere (`Test Case 'Class.test' failed
    /// (0.010 seconds)`, Android's without the time), and Swift Testing's test as it ends (`✔ Test name() passed after
    /// 0.010 seconds.`, `➜ Test name() skipped.`), its outcome at the end past any words of its name.
    /// Design: docs/design/tooling/tests.md#every-name-matches
    static func records(in lines: [String]) -> [(test: ReportedTest?, outcome: Substring)] {
        lines.compactMap { line in
            let record = Substring(line.trimmingCharacters(in: .whitespaces))
            if let match = record.wholeMatch(
                of: /Test Case '-\[(?<type>[\w.]+) (?<method>\w+)\]' (?<word>passed|failed|skipped) \([\d.]+ seconds\)\./) {
                return (ReportedTest(qualified: match.type, method: match.method), match.word)
            }
            if let match = record.wholeMatch(
                of: /Test Case '(?<type>[\w.]+)\.(?<method>\w+)(?:@\d+\/\d+)?' (?<word>passed|failed|skipped)(?: \([\d.]+ seconds\))?\.?/) {
                return (ReportedTest(qualified: match.type, method: match.method), match.word)
            }
            // Swift Testing's record: one symbol, then the test; its summary is `Test run with …`.
            guard let symbol = record.first, !symbol.isASCII, record.dropFirst().hasPrefix(" Test "),
                  !record.dropFirst(" Test ".count + 1).hasPrefix("run with") else { return nil }
            let test = record.dropFirst(" Test ".count + 1)
            if let match = test.wholeMatch(
                of: /.+ (?<word>passed|failed) after [\d.]+ seconds(?: with \d+[^.]*)?\./) {
                return (nil, match.word)
            }
            if let match = test.wholeMatch(of: /.+ (?<word>skipped)(?:: ".*")?\.?/) { return (nil, match.word) }
            return nil
        }
    }

    private init(qualified: Substring, method: Substring) {
        type = String(qualified.split(separator: ".").last ?? qualified)
        self.method = String(method)
    }
}

extension TestFilter {
    /// The names no test in `reported` answers, in the order written: a class by any of its tests, `Class/test` by
    /// that test, and - where `conformance` names the conformance class - a family by its test there, numbered parts
    /// included.
    func unmatched(by reported: Set<ReportedTest>, conformance: String? = nil) -> [String] {
        names.filter { name in
            !reported.contains { test in
                if let slash = name.firstIndex(of: "/") {
                    return test.type == name[..<slash] && test.method == name[name.index(after: slash)...]
                }
                guard let conformance, !name.hasSuffix("Tests") else { return test.type == name }
                return test.type == conformance && test.method.hasPrefix("test" + name)
                    && test.method.dropFirst(4 + name.count).allSatisfy(\.isNumber)
            }
        }
    }
}
