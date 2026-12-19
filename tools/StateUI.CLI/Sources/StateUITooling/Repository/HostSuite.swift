// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// A host's own suite, run in a StateUI checkout as the host's CI runs it: the host's tests with every conformance
/// family held to its recorded marks - nothing written - then the host's facade and the testing module held to
/// their API records.
/// Design: docs/design/tooling/repository.md#a-hosts-suite
public struct HostSuite: Sendable {
    private let checkout: URL
    private let permit: BuildPermit
    private let tools: ToolResolver
    private let destinations: @Sendable (HostFamily) async -> [Destination]
    private let environment: [String: String]

    /// The devices, simulators and emulators here that a UIKit or an Android suite runs on.
    public static let listed: @Sendable (HostFamily) async -> [Destination] = { host in
        host == .android ? await AndroidDestinations().list() : await AppleDestinations().list()
    }

    /// The suites of the checkout at `checkout`, a UIKit or Android suite's device chosen among those `destinations`
    /// lists for its host.
    public init(
        checkout: URL, environment: [String: String] = ProcessInfo.processInfo.environment, permit: BuildPermit = BuildPermit(),
        destinations: @escaping @Sendable (HostFamily) async -> [Destination] = HostSuite.listed
    ) {
        self.checkout = checkout
        self.permit = permit
        self.destinations = destinations
        self.environment = environment
        tools = ToolResolver(environment: environment)
    }

    /// Holds the library's public surfaces to `lib/StateUI/exports/api` - what an application writes and what an
    /// extension writes - or writes them there where `recording`.
    public func runLibraryAPI(recording: Bool, reporter: BuildReporter = BuildReporter()) async throws -> SuiteResult {
        reporter.progress(recording ? "recording the library's API" : "checking the library's API")
        let environment = ProcessEnvironment.inherited.forAPIRecord(recording ? .recorded : .held)
            .removing("STATEUI_API_MODULE", "STATEUI_API_MODULES", "STATEUI_API_ARGUMENTS")
        let held = try await TestRun.swift(
            tools.swift, TestManifest(checkout).check("api.check"), environment, reporter, scratch: .leased(permit))
        return SuiteResult(suite: "api:StateUI", phases: [SuiteResult.Phase(name: recording ? "api StateUI recorded" : "api StateUI", passed: held)])
    }

    /// Runs the suite of `host` - `--filter`ed where given, a UIKit or Android one on the device `device` names - and
    /// answers each phase. An Android suite may instead be built alone for `architecture` (`buildOnly`), or run from
    /// the folder such a build made (`artifact`).
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` for a host whose suite has not moved to the tool.
    ///
    /// A conformance run may record what it proves instead (`recording`): each family's verdicts written, at the
    /// revision `revisions` gives a run on a device that reads no repository - and only the stale families
    /// (`staleOnly`), where the host's own driver reads the repository to tell them; it leaves the API records out
    /// (`api`).
    public func run(
        _ host: HostFamily, filter: String? = nil, device: String? = nil, buildOnly: Bool = false, architecture: Architecture? = nil,
        artifact: URL? = nil, recording: Bool = false, staleOnly: Bool = false, revisions: [String: String] = [:],
        api: APIRecords = .held, reporter: BuildReporter = BuildReporter()
    ) async throws -> SuiteResult {
        // SwiftPM receives an expression for the same names that device runners receive as a list.
        let named = try filter.map(TestFilter.init)
        let filter = named?.written
        // What writes marks and exports is asked by name, never inherited; an API phase never records.
        var checked = ProcessEnvironment.inherited.removing("STATEUI_UPDATE_EXPORTS", "STATEUI_UPDATE_DOCS", "STATEUI_STALE_ONLY", "STATEUI_FILTER")
        if recording { checked = checked.setting("STATEUI_UPDATE_EXPORTS", to: "1") }
        if staleOnly { checked = checked.setting("STATEUI_STALE_ONLY", to: "1") }
        if buildOnly || artifact != nil, host != .android {
            throw ToolingError(.invalidConfiguration, "A suite is built alone, or run from what such a build made, for host:android.")
        }
        let plan = try HostTestPlan(checkout, host)
        if host == .web {
            #if os(macOS) || os(Linux)
            let phases = try await WebSuite(plan: plan, checkout: checkout, tools: tools, permit: permit, api: api)
                .run(filter: named, environment: checked, reporter: reporter)
            return SuiteResult(suite: "host:web", phases: phases)
            #else
            throw ToolingError(.invalidConfiguration, "The Web host's suite runs on macOS and Linux.")
            #endif
        }
        if host == .winui {
            #if os(Windows)
            let phases = try await WinUISuite(
                plan: plan, checkout: checkout, tools: tools, permit: permit, api: api, packages: WinUIPackages(environment: environment))
                .run(filter: named, environment: checked, reporter: reporter)
            return SuiteResult(suite: "host:winui", phases: phases)
            #else
            throw ToolingError(.invalidConfiguration, "The WinUI host's suite runs on Windows.")
            #endif
        }
        if host == .gtk {
            #if os(Linux)
            let phases = try await GTKSuite(plan: plan, checkout: checkout, tools: tools, permit: permit, api: api)
                .run(filter: named, environment: checked, reporter: reporter)
            return SuiteResult(suite: "host:gtk", phases: phases)
            #else
            throw ToolingError(.invalidConfiguration, "The GTK host's suite runs on Linux.")
            #endif
        }
        if host == .android {
            let destinations = self.destinations
            return try await AndroidSuite(
                plan: plan, checkout: checkout, tools: tools, permit: permit, api: api, android: AndroidTools(environment: environment),
                destinations: { await destinations(.android) }
            ).run(device: device, filter: named, buildOnly: buildOnly, architecture: architecture, artifact: artifact,
                  recording: recording ? revisions : nil, environment: checked, reporter: reporter)
        }
        if host == .uikit {
            #if os(macOS)
            let destinations = self.destinations
            let phases = try await UIKitSuite(
                plan: plan, checkout: checkout, tools: tools, permit: permit, api: api, destinations: { await destinations(.uikit) })
                .run(device: device, filter: filter, environment: checked, reporter: reporter)
            return SuiteResult(suite: "host:uikit", phases: phases)
            #else
            throw ToolingError(.invalidConfiguration, "The UIKit host's suite runs on a Mac.")
            #endif
        }
        let package = plan.package.path
        let lease = try await permit.hold(
            .folder(URL(fileURLWithPath: package).appendingPathComponent(".build")), for: "the AppKit host's suite", reporter: reporter)
        defer { lease.release() }
        reporter.progress("testing the AppKit host")
        let tests = try await run(
            ["test", "--package-path", package] + (named.map { ["--filter", $0.expression(conformance: plan.conformance)] } ?? []), checked, reporter,
            scratch: .held(lease), names: named, conformance: plan.conformance)
        var phases = [SuiteResult.Phase(name: "tests", passed: tests)]
        guard api != .leftOut else { return SuiteResult(suite: "host:\(host.rawValue)", phases: phases) }

        reporter.progress("checking the API records")
        let modules = try await ProductFolder.of(tools.swift, placing: ["--package-path", package], environment: checked).path
        for module in plan.apiModules {
            let environment = checked.forAPIRecord(api).setting("STATEUI_API_MODULE", to: module)
                .setting("STATEUI_API_MODULES", to: modules).setting("STATEUI_API_TRIPLE", to: "").setting("STATEUI_API_SDK", to: "")
                .setting("STATEUI_API_ARGUMENTS", to: "")
            let held = try await run(
                TestManifest(checkout).check("api.module"),
                environment, reporter, scratch: .leased(permit))
            phases.append(SuiteResult.Phase(name: "api \(module)", passed: held))
        }
        return SuiteResult(suite: "host:\(host.rawValue)", phases: phases)
    }

    private func run(
        _ arguments: [String], _ environment: ProcessEnvironment, _ reporter: BuildReporter, scratch: TestRun.Scratch,
        names: TestFilter? = nil, conformance: String? = nil
    ) async throws -> Bool {
        try await TestRun.swift(tools.swift, arguments, environment, reporter, scratch: scratch, names: names, conformance: conformance)
    }

    private func run(
        _ check: TestManifest.CheckRun, _ environment: ProcessEnvironment, _ reporter: BuildReporter, scratch: TestRun.Scratch
    ) async throws -> Bool {
        try await TestRun.swift(tools.swift, check, environment, reporter, scratch: scratch)
    }
}
