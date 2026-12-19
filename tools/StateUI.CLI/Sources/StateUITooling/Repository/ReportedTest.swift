// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// A test as a run reports it: its class, its module left out, and its method, a numbered part's `@1/2` left out.
/// Design: docs/design/tooling/tests.md#every-name-matches
struct ReportedTest: Hashable, Sendable {
    let type: String
    let method: String

    /// The tests `lines` report: XCTest's case on Apple's platforms (`Test Case '-[Module.Class test]'`) and
    /// elsewhere (`Test Case 'Class.test'`), and SwiftPM's parallel progress (`[1/9] Testing Module.Class/test`).
    static func reported(in lines: [String]) -> Set<ReportedTest> {
        var found = Set<ReportedTest>()
        for line in lines {
            if let match = line.firstMatch(of: /Test Case '-\[(?<type>[\w.]+) (?<method>\w+)\]'/) {
                found.insert(ReportedTest(qualified: match.type, method: match.method))
            } else if let match = line.firstMatch(of: /Test Case '(?<type>[\w.]+)\.(?<method>\w+)(?:@[^']*)?'/) {
                found.insert(ReportedTest(qualified: match.type, method: match.method))
            } else if let match = line.firstMatch(of: /^\[\d+\/\d+\] Testing (?<type>[\w.]+)\/(?<method>\w+)/) {
                found.insert(ReportedTest(qualified: match.type, method: match.method))
            }
        }
        return found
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
