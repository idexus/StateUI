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

    /// Runs `kind`'s suites - `only` that one where named - at once, each a phase or phases under its id; UIKit's or
    /// Android's suite on the device `device` names where it is that host's, an Android one with no device running
    /// listed as not run.
    public func run(_ kind: PlanKind, only: String? = nil, device: String? = nil, reporter: BuildReporter) async throws -> SuiteResult {
        let manifest = try TestManifest(checkout)
        let ids = kind == .portable ? manifest.plans.portable : manifest.native(on: Machine.current.system)
        guard !ids.isEmpty else { throw ToolingError(.invalidConfiguration, "No suites in this plan.") }
        if let only, !ids.contains(only) {
            throw ToolingError(.invalidConfiguration, "The \(kind.rawValue) plan here holds \(ids.joined(separator: ", ")); not \(only).")
        }
        let running = ids.filter { only == nil || only == $0 }
        let takesDevice = running.contains { $0 == "host:uikit" || $0 == "host:android" }
        // A device no suite here takes names a machine this one does not know: it is refused, never run here instead.
        if let device, !takesDevice {
            throw ToolingError(
                .invalidConfiguration,
                "No guest of this Mac or machine paired is \(device), and no suite run here takes a device - `stateui devices` lists them.")
        }
        let devices = device != nil && takesDevice
            ? try Self.devices(device, uikit: await Self.listed(.uikit), android: await Self.listed(.android)) : [:]
        let suites: [SuitesAtOnce.Suite] = running.map { id in
            (id, { reporter in try await phases(of: id, in: manifest, devices: devices, reporter: reporter) })
        }
        return SuiteResult(suite: "plan:\(kind.rawValue)", phases: try await SuitesAtOnce.run(suites, atOnce: atOnce, reporter: reporter))
    }

    /// The phases of the suite `id` of `kind`'s plan, run.
    private func phases(
        of id: String, in manifest: TestManifest, devices: [HostFamily: String], reporter: BuildReporter
    ) async throws -> [SuiteResult.Phase] {
        if let arguments = manifest.testing(id) {
            let environment = ProcessEnvironment.inherited.removing(
                "STATEUI_UPDATE_EXPORTS", "STATEUI_UPDATE_DOCS", "STATEUI_UPDATE_SAMPLES", "STATEUI_STALE_ONLY", "STATEUI_FILTER")
            let status = try await TestRun.status(tools.swift, arguments, environment, reporter, scratch: .leased(permit))
            return [SuiteResult.Phase(name: id, status: status)]
        }
        let entry = try manifest.suite(id)
        if entry.runner == .project {
            let tests = try ToolingService.package(manifest.description(id), manifest: manifest)
            return try await tests.run(names: nil, ids: nil, reporter: reporter).phases
        }
        if entry.runner == .heads {
            var phases: [SuiteResult.Phase] = []
            for app in manifest.applications {
                guard let package = app.package else { continue }
                let name = app.id
                let folder = checkout.appendingPathComponent(package)
                for suite in TestDiscovery.appKitTests(id: package, in: folder) {
                    let ran = try await TestRunner(tools: tools, permit: permit).run(suite, reporter: reporter)
                    let label = suite.id == package ? name : "\(name) head"
                    phases.append(SuiteResult.Phase(name: "\(id) \(label)", status: ran.status))
                }
            }
            // Heads that built no application proved nothing.
            return phases.isEmpty ? [SuiteResult.Phase(name: "\(id) built no application", passed: false)] : phases
        }
        guard let host = entry.host else {
            throw ToolingError(.invalidConfiguration, "Unsupported runner for \(id).")
        }
        do {
            let ran = try await suites.run(host, device: devices[host], reporter: reporter)
            return ran.phases.map { SuiteResult.Phase(name: "\(id) \($0.name)", status: $0.status) }
        } catch let error as ToolingError where error.code == .invalidConfiguration || error.code == .missingToolchain {
            reporter.output(ProcessOutput(stream: .standardError, text: "\(id) not run: \(error.message)"))
            return [SuiteResult.Phase(name: "\(id) not run", passed: false)]
        }
    }
}

extension TestManifest {
    func testing(_ id: String) -> [String]? {
        guard let suite = try? suite(id), suite.runner == .swiftpm, let path = suite.package else { return nil }
        return ["test"] + (suite.parallel == true ? ["--parallel"] : []) + ["--package-path", root.appendingPathComponent(path).path]
    }
}

extension TestManifest {
    /// A check the manifest names, as a run takes it: its `swift test` arguments and the selectors each of which must
    /// answer a test it ran - none for a check of a whole module.
    struct CheckRun: Sendable {
        let arguments: [String]
        let names: TestFilter?
    }

    /// The check the manifest names for `role`.
    /// Design: docs/design/tooling/tests.md#every-name-matches
    func check(_ role: String) throws -> CheckRun {
        guard let check = checks[role], let relative = try suite(check.suite).package else {
            throw ToolingError(.invalidConfiguration, "Missing test role \(role).")
        }
        let path = relative == "." ? root : root.appendingPathComponent(relative)
        let expression: String
        let names: TestFilter?
        if let module = check.module, !module.isEmpty {
            expression = "^" + NSRegularExpression.escapedPattern(for: module) + "\\."
            names = nil
        } else {
            let selectors = try TestFilter((check.selectors ?? []).joined(separator: ","))
            expression = selectors.names.map { "\\." + $0 + ($0.contains("/") ? "$" : "/") }.joined(separator: "|")
            names = selectors
        }
        return CheckRun(arguments: ["test", "--package-path", path.path, "--filter", expression], names: names)
    }
}
