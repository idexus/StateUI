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
        var continuation: String?
        for line in lines {
            let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if let start = continuation {
                continuation = nil
                let joined = start + " " + text
                if let result = Self.swiftResult(joined) {
                    finished.append(result)
                    continue
                }
                if !text.contains("\""), !text.hasPrefix("Test Case '"), Self.symbol(text.first) == nil {
                    continuation = joined
                    continue
                }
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
            } else if streamed == nil, let body = Self.swiftBody(text) {
                if body.hasPrefix("run with ") {
                    if body.wholeMatch(of: /run with [1-9][0-9]* tests?(?: in [0-9]+ suites?)? passed after [0-9]+(?:\.[0-9]+)? seconds(?: with [0-9]+ known issues?)?\./) != nil,
                       Self.symbol(text.first) == .passed { counted = true }
                } else if let result = Self.swiftResult(text) {
                    finished.append(result)
                } else if body.first == "\"", !body.dropFirst().contains("\"") {
                    continuation = text
                }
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
        if let apple = m.1.wholeMatch(of: /-\[(\w+(?:\.\w+)*) (\w+)\]/) {
            guard text.hasSuffix(".") else { return nil }
            return (ReportedTest(qualified: String(apple.1), method: String(apple.2)), status)
        }
        guard let other = m.1.wholeMatch(of: /(\w+(?:\.\w+)*)\.(\w+)/) else { return nil }
        return (ReportedTest(qualified: String(other.1), method: String(other.2)), status)
    }

    private static func symbol(_ mark: Character?) -> Status? {
        switch mark {
        case "✔", "\u{10105b}": .passed
        case "➜", "\u{10065f}": .skipped
        case "✘", "\u{100884}": .failed
        default: nil
        }
    }

    private static func swiftBody(_ text: String) -> Substring? {
        guard symbol(text.first) != nil else { return nil }
        let rest = text.dropFirst()
        if rest.hasPrefix("  Test ") { return rest.dropFirst(7) }
        if rest.hasPrefix(" Test ") { return rest.dropFirst(6) }
        return nil
    }

    private static func swiftResult(_ text: String) -> Completion? {
        guard let status = symbol(text.first), let body = swiftBody(text) else { return nil }
        if status == .skipped {
            guard body.wholeMatch(of: /.+ skipped(?:: ".*")?\.?/) != nil else { return nil }
        } else {
            guard let m = body.wholeMatch(of: /.+ (passed|failed) after [0-9]+(?:\.[0-9]+)? seconds(?: with [0-9]+ (?:known )?issues?)?\./),
                  m.1 == status.rawValue else { return nil }
        }
        return Completion(id: nil, status: status)
    }

    private static func swiftResults(_ events: String) -> [Completion]? {
        var began = false
        let payloads = events.split(separator: "\n").compactMap { event -> (kind: String, test: String, known: Bool)? in
            guard let object = try? JSONSerialization.jsonObject(with: Data(event.utf8)) as? [String: Any],
                  let payload = object["payload"] as? [String: Any], let kind = payload["kind"] as? String else { return nil }
            if kind == "runStarted" { began = true }
            guard let test = payload["testID"] as? String, let slash = test.lastIndex(of: "/") else { return nil }
            let known = (payload["issue"] as? [String: Any])?["isKnown"] as? Bool ?? false
            return (kind, String(test[..<slash]), known)
        }
        guard began || !payloads.isEmpty else { return nil }
        let failing = Set(payloads.filter { $0.kind == "issueRecorded" && !$0.known }.map(\.test))
        return payloads.compactMap { kind, name, _ in
            guard kind == "testEnded" || kind == "testSkipped" else { return nil }
            return Completion(id: name, status: kind == "testSkipped" ? .skipped : (failing.contains(name) ? .failed : .passed))
        }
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
