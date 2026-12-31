// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// A host filter compares the last component of the class name. A package keeps the qualified ID.
struct ReportedTest: Hashable, Sendable {
    let qualified: String
    let method: String
    var type: String { qualified.unicodeScalars.split(separator: ".").last.map(String.init) ?? "" }
    var id: String { qualified + "/" + method }

    static func == (left: Self, right: Self) -> Bool {
        TestName(left.qualified) == TestName(right.qualified) && TestName(left.method) == TestName(right.method)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(TestName(qualified))
        hasher.combine(TestName(method))
    }

    static func reported(in lines: [String], runner: TestReport.Runner = .swiftPM) -> Set<ReportedTest> {
        TestReport(lines, runner: runner).names
    }
}

/// A runner's execution evidence, with one completion per occurrence for selected packages.
/// Design: docs/design/tooling/tests.md#every-name-matches
struct TestReport {
    enum Runner { case swiftPM, android }
    typealias Status = SuiteResult.Status
    struct Completion {
        let id: String?
        let status: Status
    }

    private(set) var names = Set<ReportedTest>()
    private(set) var finished: [Completion] = []
    private var counted = false
    /// How far a parallel run's counter went, of how many tests.
    private(set) var progress: (reached: Int, total: Int)?
    var ranAny: Bool { counted || !names.isEmpty || !finished.isEmpty }
    var skippedAll: Bool { !finished.isEmpty && finished.allSatisfy { $0.status == .skipped } }

    init(_ lines: [String], runner: Runner = .swiftPM, events: String = "") {
        let streamed = Self.swiftResults(events)
        var transcript = SwiftTestTranscript()
        for line in lines {
            let text = SwiftIdentifier.trimmed(line[...].unicodeScalars)
            if runner == .swiftPM, let record = transcript.read(text) {
                guard streamed == nil else { continue }
                switch record {
                case .summary: counted = true
                case .outcome(let status): finished.append(Completion(id: nil, status: status))
                case .other: break
                }
                continue
            }
            if let (test, status) = Self.xctest(text, runner: runner) {
                names.insert(test)
                finished.append(Completion(id: test.id, status: status))
                continue
            }
            guard runner == .swiftPM else { continue }
            if let line = text.prefixMatch(of: /\[([^\]]+)\] Testing[ ]/.matchingSemantics(.unicodeScalar)),
               let counter = Self.counter(line.1),
               let test = Self.ordinary(text[line.range.upperBound...], separator: "/", qualification: .required) {
                names.insert(test)
                if counter.reached >= progress?.reached ?? 0 { progress = counter }
            } else if text.wholeMatch(of: /Executed [1-9][0-9]* tests?, with (?:[0-9]+ tests? skipped and )?[0-9]+ failures?(?: \([0-9]+ unexpected\))?(?: in [0-9]+(?:\.[0-9]+)?(?: \([0-9]+(?:\.[0-9]+)?\))? seconds)?/) != nil {
                counted = true
            }
        }
        guard let streamed else { return }
        finished += streamed
        for result in streamed {
            guard let id = result.id, let slash = id.unicodeScalars.firstIndex(of: "/") else { continue }
            names.insert(ReportedTest(qualified: String(id.unicodeScalars[..<slash]),
                                      method: String(id.unicodeScalars[id.unicodeScalars.index(after: slash)...])))
        }
    }

    private static func counter(_ pair: Substring) -> (reached: Int, total: Int)? {
        guard let match = pair.wholeMatch(of: /([1-9][0-9]*)\/([1-9][0-9]*)/),
              let current = Int(match.1), let total = Int(match.2), current <= total else { return nil }
        return (current, total)
    }

    private static func xctest(_ text: String, runner: Runner) -> (ReportedTest, Status)? {
        guard text.unicodeScalars.starts(with: "Test Case '".unicodeScalars) else { return nil }
        if runner == .android {
            guard let m = text.wholeMatch(of: /Test Case '([^'@]+)(?:@([^']+))?' (passed|failed)/.matchingSemantics(.unicodeScalar)),
                  m.2.map({ counter($0) != nil }) ?? true, let test = ordinary(m.1, separator: ".", qualification: .forbidden) else { return nil }
            return (test, m.3 == "passed" ? .passed : .failed)
        }
        guard let m = text.wholeMatch(of: /Test Case '([^']+)' (passed|failed|skipped) \([0-9]+(?:\.[0-9]+)? seconds\)\.?/.matchingSemantics(.unicodeScalar)),
              let status = Status(rawValue: String(m.2)) else { return nil }
        let apple = m.1.unicodeScalars.starts(with: "-[".unicodeScalars)
        if apple, m.1.unicodeScalars.last != "]" || text.unicodeScalars.last != "." { return nil }
        let name = apple ? Substring(m.1.unicodeScalars.dropFirst(2).dropLast()) : m.1
        guard let test = ordinary(name, separator: apple ? " " : ".") else { return nil }
        return (test, status)
    }

    private enum Qualification { case required, optional, forbidden }

    private static func ordinary(
        _ name: Substring, separator: Unicode.Scalar, qualification: Qualification = .optional
    ) -> ReportedTest? {
        let scalars = name.unicodeScalars
        guard let index = scalars.lastIndex(of: separator) else { return nil }
        let type = scalars[..<index]
        let method = scalars[scalars.index(after: index)...]
        let parts = type.split(separator: ".", omittingEmptySubsequences: false)
        guard qualification != .required || parts.count > 1,
              qualification != .forbidden || parts.count == 1, parts.allSatisfy(SwiftIdentifier.accepts),
              SwiftIdentifier.accepts(method) else { return nil }
        return ReportedTest(qualified: String(type), method: String(method))
    }

    private static func swiftResults(_ events: String) -> [Completion]? {
        var began = false
        var reader = OutputLines(limit: .max)
        var records = reader.take(events.utf8)
        if let last = reader.finish() { records.append(last) }
        var pending: [TestName: Status] = [:]
        var results: [Completion] = []
        for event in records {
            guard let object = try? JSONSerialization.jsonObject(with: Data(event.utf8)) as? [String: Any],
                  let payload = object["payload"] as? [String: Any], let kind = payload["kind"] as? String else { continue }
            if kind == "runStarted" {
                began = true
                pending.removeAll()
            }
            guard let test = payload["testID"] as? String, test.unicodeScalars.contains("/") else { continue }
            began = true
            let key = TestName(test)
            switch kind {
            case "issueRecorded":
                let issue = payload["issue"] as? [String: Any]
                let known = issue?["isKnown"] as? Bool == true
                let warning = issue?["severity"] as? String == "warning"
                if issue?["isFailure"] as? Bool ?? (!known && !warning) { pending[key] = .failed }
            case "testCancelled":
                if pending[key] == nil { pending[key] = .skipped }
            case "testEnded", "testSkipped":
                let status = pending.removeValue(forKey: key) ?? (kind == "testSkipped" ? .skipped : .passed)
                results.append(Completion(id: test, status: status))
            default: break
            }
        }
        return began ? results : nil
    }
}

extension TestFilter {
    /// The names no test in `reported` answers, in the order written: a class by any of its tests, `Class/test` by
    /// that test, and - where `conformance` names the conformance class - a family by its test there, numbered parts
    /// included.
    func unmatched(by reported: Set<ReportedTest>, conformance: String? = nil) -> [String] {
        names.filter { name in
            !reported.contains { test in
                let parts = name.unicodeScalars.split(separator: "/")
                if parts.count == 2 {
                    return test.type.unicodeScalars.elementsEqual(parts[0]) && test.method.unicodeScalars.elementsEqual(parts[1])
                }
                guard let conformance, !TestFilter.isClass(name) else { return TestName(test.type) == TestName(name) }
                return TestName(test.type) == TestName(conformance) && Self.matchesFamily(name, method: test.method)
            }
        }
    }
}
