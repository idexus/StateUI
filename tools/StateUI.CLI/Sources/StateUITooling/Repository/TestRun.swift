// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// A suite's step run with SwiftPM: whether it passed - and whether it ran any test at all, filtered or not, since
/// a run of none proves nothing and records nothing.
enum TestRun {
    /// How the scratch folder a run builds in is held: every run says, so none builds in a folder nobody holds.
    /// Design: docs/design/tooling/builds.md#builds-side-by-side
    enum Scratch {
        /// Leased from the permit for this run alone.
        case leased(BuildPermit)

        /// Held already by the operation the run is a step of, whose lease this is.
        case held(BuildPermit.Lease)
    }

    /// The scratch folder `arguments` build in: the one they name, else the package's own `.build`.
    static func scratch(of arguments: [String]) -> URL {
        func value(after option: String) -> String? {
            arguments.firstIndex(of: option).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
        }
        if let named = value(after: "--scratch-path") { return URL(fileURLWithPath: named) }
        let package = value(after: "--package-path") ?? FileManager.default.currentDirectoryPath
        return URL(fileURLWithPath: package).appendingPathComponent(".build")
    }

    /// Runs `swift` with `arguments`, its output said through `reporter`, the scratch folder it builds in held as
    /// `scratch` says: leased for the run - waited for where another holds it - or the operation's own lease, which
    /// must be of that folder. A test run filtered by `names` passes only where each answers a test it ran, a family
    /// by its tests in `conformance`.
    static func swift(
        _ swift: ProcessExecutable, _ arguments: [String], _ environment: ProcessEnvironment, _ reporter: BuildReporter,
        scratch: Scratch, names: TestFilter? = nil, conformance: String? = nil
    ) async throws -> Bool {
        try await status(swift, arguments, environment, reporter, scratch: scratch, names: names, conformance: conformance) != .failed
    }

    /// How often a run whose runner ended in the middle is run again.
    /// Design: docs/design/tooling/tests.md#a-run-its-runner-ended
    static let runsAgain = 2

    /// What a run of `swift` says, as `swift(_:_:_:_:scratch:names:conformance:)` holds it: failed, else skipped
    /// where every test case it reported was skipped, else passed. A parallel run its runner ended in the middle
    /// has no verdict, and is run again whole.
    static func status(
        _ swift: ProcessExecutable, _ arguments: [String], _ environment: ProcessEnvironment, _ reporter: BuildReporter,
        scratch: Scratch, names: TestFilter? = nil, conformance: String? = nil
    ) async throws -> SuiteResult.Status {
        let folder = BuildResource.folder(Self.scratch(of: arguments))
        let leased: BuildPermit.Lease?
        switch scratch {
        case .leased(let permit):
            leased = try await permit.hold(folder, for: "swift \(arguments.first ?? "")", reporter: reporter)
        case .held(let lease):
            guard lease.resource.key == folder.key else {
                throw ToolingError(.internalError, "A run building in \(Self.scratch(of: arguments).path) was handed the lease of another folder.")
            }
            leased = nil
        }
        defer { leased?.release() }
        let stream = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let package = arguments.first == "test" && names == nil && conformance == nil
        let request = package ? arguments + ["--event-stream-output-path", stream.path] : arguments
        defer { if package { try? FileManager.default.removeItem(at: stream) } }
        var said = Gathered()
        var again = 0
        while true {
            let gathered = said
            let result = try await ProcessRunner().run(
                ProcessRequest(swift, arguments: request, environment: environment),
                output: { line in
                    gathered.add(line)
                    reporter.output(line)
                })
            try Task.checkCancellation()
            if result.succeeded { break }
            let lines = said.lines(of: .standardOutput) + said.lines(of: .standardError)
            guard let short = stoppedShort(result, TestReport(lines)) else { return .failed }
            reporter.output(ProcessOutput(stream: .standardError, text: short))
            guard again < runsAgain else { return .failed }
            again += 1
            reporter.output(ProcessOutput(
                stream: .standardError, text: "Running it again, \(again) of \(runsAgain): a run cut short has no verdict."))
            if package { try? FileManager.default.removeItem(at: stream) }
            said = Gathered()
        }
        let lines = said.lines(of: .standardOutput) + said.lines(of: .standardError)
        let events = package ? (try? String(contentsOf: stream, encoding: .utf8)) : nil
        let report = TestReport(lines, events: events ?? "")
        if arguments.first == "test", !report.ranAny {
            let why = arguments.contains("--filter") ? "No test matched the filter" : "No test ran"
            reporter.output(ProcessOutput(stream: .standardError, text: "\(why): a run of none proves nothing."))
            return .failed
        }
        guard matched(names, by: report.names, conformance: conformance, reporter) else { return .failed }
        return arguments.first == "test" && report.skippedAll ? .skipped : .passed
    }

    /// What to say of a parallel run whose runner ended by itself before its last test; `nil` of any other run.
    /// Design: docs/design/tooling/tests.md#a-run-its-runner-ended
    static func stoppedShort(_ result: ProcessResult, _ report: TestReport) -> String? {
        guard result.stop == nil, let progress = report.progress, progress.reached < progress.total else { return nil }
        let ending = switch result.termination {
        case .exited(let status) where (0...255).contains(status): "with status \(status)"
        case .exited(let status): "with status 0x" + String(UInt32(truncatingIfNeeded: status), radix: 16, uppercase: true)
        case .signaled(let signal): "by signal \(signal)"
        }
        return "swift test ended \(ending) after \(progress.reached) of \(progress.total) tests: the runner itself ended. "
            + "The \(progress.total - progress.reached) left never ran, and it never said whether any of the "
            + "\(progress.reached) failed."
    }

    /// Whether every test `lines` report finished, XCTest's and Swift Testing's alike, was skipped - a run of skips
    /// proves no test passed.
    static func skippedAll(_ lines: [String]) -> Bool {
        TestReport(lines).skippedAll
    }

    /// Runs the check the manifest names - its arguments, each of its selectors held to the tests it ran.
    static func swift(
        _ swift: ProcessExecutable, _ check: TestManifest.CheckRun, _ environment: ProcessEnvironment,
        _ reporter: BuildReporter, scratch: Scratch
    ) async throws -> Bool {
        try await Self.swift(swift, check.arguments, environment, reporter, scratch: scratch, names: check.names)
    }

    /// Whether every one of `names` answers a test in `reported`; the ones that answer none are said.
    /// Design: docs/design/tooling/tests.md#every-name-matches
    static func matched(
        _ names: TestFilter?, by reported: Set<ReportedTest>, conformance: String? = nil, _ reporter: BuildReporter
    ) -> Bool {
        let missing = names?.unmatched(by: reported, conformance: conformance) ?? []
        guard !missing.isEmpty else { return true }
        reporter.output(ProcessOutput(
            stream: .standardError, text: "No test matched \(missing.joined(separator: ", ")): every name must match."))
        return false
    }

    /// Whether SwiftPM reported any tests in `lines`: XCTest's count, Swift Testing's, or a parallel
    /// run's progress.
    static func ranAny(_ lines: [String]) -> Bool {
        TestReport(lines).ranAny
    }
}
