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
    /// must be of that folder.
    static func swift(
        _ swift: ProcessExecutable, _ arguments: [String], _ environment: ProcessEnvironment, _ reporter: BuildReporter,
        scratch: Scratch
    ) async throws -> Bool {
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
        guard result.succeeded else { return false }
        if arguments.first == "test", !ranAny(said.lines(of: .standardOutput) + said.lines(of: .standardError)) {
            let why = arguments.contains("--filter") ? "No test matched the filter" : "No test ran"
            reporter.output(ProcessOutput(stream: .standardError, text: "\(why): a run of none proves nothing."))
            return false
        }
        return true
    }

    /// Whether `lines` - what `swift test` said - tell of a test run: XCTest's count, Swift Testing's, or a parallel
    /// run's progress.
    static func ranAny(_ lines: [String]) -> Bool {
        lines.contains {
            $0.contains(#/Executed [1-9][0-9]* tests?/#) || $0.contains(#/Test run with [1-9][0-9]* tests?/#)
                || $0.contains(#/^\[[0-9]+/[0-9]+\] Testing /#)
        }
    }
}
