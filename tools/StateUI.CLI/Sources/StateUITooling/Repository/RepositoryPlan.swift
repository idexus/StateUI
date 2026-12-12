// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The owner packages' suites, each apart, run at once as far as the machine carries them and told in their order:
/// `portable`, those every machine runs - the library, the host layer, the conformance runner, application testing,
/// the Gallery, HelloWorld, Studio and the tool; `native`, the host suites this machine runs - on a Mac the applications built
/// as AppKit heads too - a suite it cannot listed with why. A suite failing never stops another.
/// Design: docs/design/tooling/repository.md#a-plan
public struct RepositoryPlan: Sendable {
    /// The portable suites, in their order: an id, the package it tests, and whether its tests run in processes
    /// side by side - the library's alone, whose many tests it pays for.
    static let portable: [(id: String, package: String, inProcesses: Bool)] = [
        ("core", ".", true), ("host-layer", "lib/StateUI/StateUI.Host", false),
        ("conformance", "lib/StateUI/StateUI.Conformance", false), ("testing", "lib/StateUI/StateUI.Testing", false),
        ("gallery", "apps/Gallery", false), ("helloworld", "apps/HelloWorld", false), ("studio", "apps/Studio", false),
        ("tool", "tools/StateUI.CLI", false),
    ]

    /// What SwiftPM is asked, to test the portable suite `id` of the checkout at `checkout`.
    static func testing(_ id: String, of checkout: URL) -> [String]? {
        guard let suite = portable.first(where: { $0.id == id }) else { return nil }
        return ["test"] + (suite.inProcesses ? ["--parallel"] : []) + ["--package-path", checkout.appendingPathComponent(suite.package).path]
    }

    /// The native suites a machine of `system` runs, in the matrix's order: each host's, and after AppKit's the
    /// applications built as AppKit heads (`apps:appkit`).
    static func native(on system: String) -> [String] {
        switch system {
        case "macos": ["host:appkit", "apps:appkit", "host:uikit", "host:android", "host:web"]
        case "linux": ["host:gtk", "host:web"]
        case "windows": ["host:winui"]
        default: []
        }
    }

    private let checkout: URL
    private let suites: HostSuite
    private let tools: ToolResolver
    private let permit: BuildPermit
    private let atOnce: Int

    /// The plans of the checkout at `checkout`, `atOnce` of a plan's suites running at a time: as many as this
    /// machine carries, unless given.
    public init(
        checkout: URL, environment: [String: String] = ProcessInfo.processInfo.environment, permit: BuildPermit = BuildPermit(),
        atOnce: Int? = nil
    ) {
        self.checkout = checkout
        self.permit = permit
        self.atOnce = atOnce ?? SuitesAtOnce.here
        suites = HostSuite(checkout: checkout, environment: environment, permit: permit)
        tools = ToolResolver(environment: environment)
    }

    /// The device UIKit's and Android's suites take of `named`: the host whose destinations hold it by id, UDID or name
    /// - the other taking its own - none where nothing is named.
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` where neither host's destinations hold it.
    static func devices(_ named: String?, uikit: [Destination], android: [Destination]) throws -> [HostFamily: String] {
        guard let named else { return [:] }
        func holds(_ listed: [Destination]) -> Bool { listed.contains { [$0.id, $0.udid, $0.name].contains(named) } }
        let chosen = [(HostFamily.uikit, holds(uikit)), (.android, holds(android))].filter(\.1)
        guard !chosen.isEmpty else {
            throw ToolingError(.invalidConfiguration, "No UIKit or Android device here is \(named) - `stateui devices` lists them.")
        }
        return Dictionary(uniqueKeysWithValues: chosen.map { ($0.0, named) })
    }

    private static func listed(_ host: HostFamily) async -> [Destination] {
        (try? await ToolingService().listDestinations(of: host).destinations) ?? []
    }

    /// The ids `kind` holds on this machine.
    public static func suites(of kind: PlanKind) -> [String] {
        kind == .portable ? portable.map(\.0) : native(on: Machine.current.system)
    }

    /// Runs `kind`'s suites - `only` that one where named - at once, each a phase or phases under its id; UIKit's or
    /// Android's suite on the device `device` names where it is that host's, an Android one with no device running
    /// listed as not run.
    public func run(_ kind: PlanKind, only: String? = nil, device: String? = nil, reporter: BuildReporter) async throws -> SuiteResult {
        let ids = Self.suites(of: kind)
        if let only, !ids.contains(only) {
            throw ToolingError(.invalidConfiguration, "The \(kind.rawValue) plan here holds \(ids.joined(separator: ", ")); not \(only).")
        }
        let devices = device != nil && ids.contains(where: { $0 == "host:uikit" || $0 == "host:android" })
            ? try Self.devices(device, uikit: await Self.listed(.uikit), android: await Self.listed(.android)) : [:]
        let suites: [SuitesAtOnce.Suite] = ids.filter { only == nil || only == $0 }.map { id in
            (id, { reporter in try await phases(of: id, in: kind, devices: devices, reporter: reporter) })
        }
        return SuiteResult(suite: "plan:\(kind.rawValue)", phases: try await SuitesAtOnce.run(suites, atOnce: atOnce, reporter: reporter))
    }

    /// The phases of the suite `id` of `kind`'s plan, run.
    private func phases(
        of id: String, in kind: PlanKind, devices: [HostFamily: String], reporter: BuildReporter
    ) async throws -> [SuiteResult.Phase] {
        if kind == .portable, let arguments = Self.testing(id, of: checkout) {
            let environment = ProcessEnvironment.inherited.removing(
                "STATEUI_UPDATE_EXPORTS", "STATEUI_UPDATE_DOCS", "STATEUI_UPDATE_SAMPLES", "STATEUI_STALE_ONLY")
            let passed = try await TestRun.swift(tools.swift, arguments, environment, reporter, scratch: .leased(permit))
            return [SuiteResult.Phase(name: id, passed: passed)]
        }
        if id == "apps:appkit" {
            var phases: [SuiteResult.Phase] = []
            for (name, package, _) in Self.portable where package.hasPrefix("apps/") {
                let folder = checkout.appendingPathComponent(package)
                for suite in TestDiscovery.appKitTests(id: package, in: folder) {
                    let ran = try await TestRunner(tools: tools, permit: permit).run(suite, device: nil, checkout: checkout, reporter: reporter)
                    let label = suite.id == package ? name : "\(name) head"
                    phases.append(SuiteResult.Phase(name: "\(id) \(label)", passed: ran.passed))
                }
            }
            return phases
        }
        guard let host = HostFamily(rawValue: String(id.dropFirst("host:".count))) else { return [] }
        do {
            let ran = try await suites.run(host, device: devices[host], reporter: reporter)
            return ran.phases.map { SuiteResult.Phase(name: "\(id) \($0.name)", passed: $0.passed) }
        } catch let error as ToolingError where error.code == .invalidConfiguration || error.code == .missingToolchain {
            reporter.output(ProcessOutput(stream: .standardError, text: "\(id) not run: \(error.message)"))
            return [SuiteResult.Phase(name: "\(id) not run", passed: false)]
        }
    }
}
