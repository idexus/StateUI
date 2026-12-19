// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// A test as a run reports it: its class, its module left out, and its method, a numbered part's `@1/2` left out.
/// Design: docs/design/tooling/tests.md#every-name-matches
struct ReportedTest: Hashable, Sendable {
    let type: String
    let method: String

    /// The tests `lines` report ran: XCTest's case finished on Apple's platforms (`Test Case '-[Module.Class test]'
    /// passed`) and elsewhere (`Test Case 'Class.test' failed`), and SwiftPM's parallel progress (`[1/9] Testing
    /// Module.Class/test`) - each a record whole at its line's start, never one a test's own output quotes.
    static func reported(in lines: [String]) -> Set<ReportedTest> {
        var found = Set<ReportedTest>()
        for line in lines {
            let record = line.drop { $0.isWhitespace }
            if let match = record.prefixMatch(of: /Test Case '-\[(?<type>[\w.]+) (?<method>\w+)\]' (?:passed|failed|skipped)/) {
                found.insert(ReportedTest(qualified: match.type, method: match.method))
            } else if let match = record.prefixMatch(
                of: /Test Case '(?<type>[\w.]+)\.(?<method>\w+)(?:@[^']*)?' (?:passed|failed|skipped)/) {
                found.insert(ReportedTest(qualified: match.type, method: match.method))
            } else if let match = record.prefixMatch(of: /\[\d+\/\d+\] Testing (?<type>[\w.]+)\/(?<method>\w+)/) {
                found.insert(ReportedTest(qualified: match.type, method: match.method))
            }
        }
        return found
    }

    /// How the tests `lines` report finished - `passed`, `failed` or `skipped` - XCTest's cases and Swift Testing's
    /// tests alike, each a record whole at its line's start; Swift Testing's summary of its run is no test.
    static func outcomes(in lines: [String]) -> [Substring] {
        lines.compactMap { line in
            let record = line.drop { $0.isWhitespace }
            if let match = record.prefixMatch(of: /Test Case '[^']*' (?<word>passed|failed|skipped)/) { return match.word }
            guard let match = record.prefixMatch(of: /\S+ Test (?<name>.+?) (?<word>passed|failed|skipped)\b/),
                  !match.name.hasPrefix("run with") else { return nil }
            return match.word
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
