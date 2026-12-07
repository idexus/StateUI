// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// Where a host's conformance verdicts stand, as the library itself reads them: its helper
/// `stateui-conformance-metadata` (`lib/StateUI/StateUI.Conformance`), built with SwiftPM and run - never a second
/// reader of a revision.
/// Design: docs/design/tooling/repository.md#a-familys-revision
struct ConformanceMetadata {
    let checkout: URL
    let tools: ToolResolver
    var permit = BuildPermit()

    private var package: String { checkout.appendingPathComponent("lib/StateUI/StateUI.Conformance").path }

    /// The families of each of `hosts`, in their order, after the helper is built - once - where it changed.
    func statuses(of hosts: [HostFamily], reporter: BuildReporter) async throws -> [ConformanceStatus] {
        let program = try await helper(reporter: reporter)
        var statuses: [ConformanceStatus] = []
        for host in hosts { statuses.append(try await status(of: host, by: program)) }
        return statuses
    }

    /// `host`'s families, as the helper built at `program` says them.
    private func status(of host: HostFamily, by program: URL) async throws -> ConformanceStatus {
        let said = Gathered()
        let result = try await ProcessRunner().run(
            ProcessRequest(.path(program.path), arguments: ["--repository", checkout.path, "--host", host.rawValue, "--format", "json"]),
            output: said.add)
        let json = said.lines(of: .standardOutput).joined(separator: "\n")
        guard result.succeeded, let status = try? JSONDecoder().decode(ConformanceStatus.self, from: Data(json.utf8)) else {
            throw ToolingError(.toolFailed, "stateui-conformance-metadata did not say where \(host.rawValue)'s verdicts stand: \(said.lines(of: .standardError).suffix(3).joined(separator: " "))")
        }
        return status
    }

    /// The helper's program, built first.
    private func helper(reporter: BuildReporter) async throws -> URL {
        reporter.progress("building stateui-conformance-metadata")
        let built = try await TestRun.swift(
            tools.swift, ["build", "--package-path", package, "--product", "stateui-conformance-metadata"], ProcessEnvironment.inherited,
            reporter, scratch: .leased(permit))
        guard built else { throw ToolingError(.toolFailed, "stateui-conformance-metadata did not build.") }
        let folder = try await ProductFolder.of(tools.swift, placing: ["--package-path", package])
        #if os(Windows)
        return folder.appendingPathComponent("stateui-conformance-metadata.exe")
        #else
        return folder.appendingPathComponent("stateui-conformance-metadata")
        #endif
    }
}
