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

    /// What a run of `swift` says, as `swift(_:_:_:_:scratch:names:conformance:)` holds it: failed, else skipped
    /// where every test case it reported was skipped, else passed.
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
        let said = Gathered()
        let result = try await ProcessRunner().run(
            ProcessRequest(swift, arguments: arguments, environment: environment),
            output: { line in
                said.add(line)
                reporter.output(line)
            })
        try Task.checkCancellation()
        guard result.succeeded else { return .failed }
        let lines = said.lines(of: .standardOutput) + said.lines(of: .standardError)
        if arguments.first == "test", !ranAny(lines) {
            let why = arguments.contains("--filter") ? "No test matched the filter" : "No test ran"
            reporter.output(ProcessOutput(stream: .standardError, text: "\(why): a run of none proves nothing."))
            return .failed
        }
        guard matched(names, by: ReportedTest.reported(in: lines), conformance: conformance, reporter) else { return .failed }
        return arguments.first == "test" && skippedAll(lines) ? .skipped : .passed
    }

    /// Whether every test case XCTest reported in `lines` was skipped - a run of skips proves no test passed.
    static func skippedAll(_ lines: [String]) -> Bool {
        let words = lines.compactMap { $0.firstMatch(of: /Test Case '[^']*' (?<word>passed|failed|skipped)/)?.word }
        return !words.isEmpty && words.allSatisfy { $0 == "skipped" }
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
        lines.contains {
            $0.contains(#/Executed [1-9][0-9]* tests?/#) || $0.contains(#/Test run with [1-9][0-9]* tests?/#)
                || $0.contains(#/^\[[0-9]+/[0-9]+\] Testing /#)
        }
    }
}
