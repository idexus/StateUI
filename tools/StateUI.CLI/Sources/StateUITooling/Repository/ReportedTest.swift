// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// A host filter compares the last component of the class name. A package keeps the qualified ID.
struct ReportedTest: Hashable, Sendable {
    let qualified: String
    let method: String
    var type: String { String(qualified.split(separator: ".").last ?? "") }
    var id: String { qualified + "/" + method }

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
    var ranAny: Bool { counted || !names.isEmpty || !finished.isEmpty }
    var skippedAll: Bool { !finished.isEmpty && finished.allSatisfy { $0.status == .skipped } }

    init(_ lines: [String], runner: Runner = .swiftPM, events: String = "") {
        let streamed = Self.swiftResults(events)
        var transcript = SwiftTestTranscript()
        for line in lines {
            let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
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
            if let progress = text.wholeMatch(of: /\[([^\]]+)\] Testing (\w+(?:\.\w+)+)\/(\w+)/),
               Self.validCounter(progress.1) {
                names.insert(ReportedTest(qualified: String(progress.2), method: String(progress.3)))
            } else if text.wholeMatch(of: /Executed [1-9][0-9]* tests?, with (?:[0-9]+ tests? skipped and )?[0-9]+ failures?(?: \([0-9]+ unexpected\))?(?: in [0-9]+(?:\.[0-9]+)?(?: \([0-9]+(?:\.[0-9]+)?\))? seconds)?/) != nil {
                counted = true
            }
        }
        guard let streamed else { return }
        finished += streamed
        for result in streamed {
            guard let id = result.id, let slash = id.lastIndex(of: "/") else { continue }
            names.insert(ReportedTest(qualified: String(id[..<slash]), method: String(id[id.index(after: slash)...])))
        }
    }

    private static func validCounter(_ pair: Substring) -> Bool {
        guard let match = pair.wholeMatch(of: /([1-9][0-9]*)\/([1-9][0-9]*)/),
              let current = Int(match.1), let total = Int(match.2) else { return false }
        return current <= total
    }

    private static func xctest(_ text: String, runner: Runner) -> (ReportedTest, Status)? {
        guard text.hasPrefix("Test Case '") else { return nil }
        if runner == .android {
            guard let m = text.wholeMatch(of: /Test Case '(\w+)\.(\w+)(?:@([^']+))?' (passed|failed)/),
                  m.3.map(validCounter) ?? true else { return nil }
            return (ReportedTest(qualified: String(m.1), method: String(m.2)), m.4 == "passed" ? .passed : .failed)
        }
        guard let m = text.wholeMatch(of: /Test Case '([^']+)' (passed|failed|skipped) \([0-9]+(?:\.[0-9]+)? seconds\)\.?/),
              let status = Status(rawValue: String(m.2)) else { return nil }
        let apple = m.1.hasPrefix("-[")
        if apple, !m.1.hasSuffix("]") || !text.hasSuffix(".") { return nil }
        let name = apple ? m.1.dropFirst(2).dropLast() : m.1
        let scalars = name.unicodeScalars
        guard let separator = scalars.lastIndex(of: apple ? " " : ".") else { return nil }
        let type = scalars[..<separator]
        let method = scalars[scalars.index(after: separator)...]
        guard type.split(separator: ".", omittingEmptySubsequences: false).allSatisfy(SwiftIdentifier.accepts),
              SwiftIdentifier.accepts(method) else { return nil }
        return (ReportedTest(qualified: String(type), method: String(method)), status)
    }

    private static func swiftResults(_ events: String) -> [Completion]? {
        var began = false
        var reader = OutputLines(limit: .max)
        var records = reader.take(events.utf8)
        if let last = reader.finish() { records.append(last) }
        var pending: [String: Status] = [:]
        var results: [Completion] = []
        for event in records {
            guard let object = try? JSONSerialization.jsonObject(with: Data(event.utf8)) as? [String: Any],
                  let payload = object["payload"] as? [String: Any], let kind = payload["kind"] as? String else { continue }
            if kind == "runStarted" {
                began = true
                pending.removeAll()
            }
            guard let test = payload["testID"] as? String, let slash = test.lastIndex(of: "/") else { continue }
            began = true
            switch kind {
            case "issueRecorded":
                let issue = payload["issue"] as? [String: Any]
                let known = issue?["isKnown"] as? Bool == true
                let warning = issue?["severity"] as? String == "warning"
                if issue?["isFailure"] as? Bool ?? (!known && !warning) { pending[test] = .failed }
            case "testCancelled":
                if pending[test] == nil { pending[test] = .skipped }
            case "testEnded", "testSkipped":
                let status = pending.removeValue(forKey: test) ?? (kind == "testSkipped" ? .skipped : .passed)
                results.append(Completion(id: String(test[..<slash]), status: status))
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
