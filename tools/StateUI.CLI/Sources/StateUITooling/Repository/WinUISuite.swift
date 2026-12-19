// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The WinUI host's suite on Windows: unfiltered, the foundation's own tests first - the branches no other machine
/// runs - then the host's Testing package, its runner made self-contained as an application is, every test in a
/// process of its own, the conformance families only where `--filter` names them; then the facade and the web view's
/// backend held to their API records.
/// Design: docs/design/tooling/repository.md#the-winui-hosts-suite
struct WinUISuite {
    let plan: HostTestPlan
    let checkout: URL
    let tools: ToolResolver
    let permit: BuildPermit
    /// What the API phase does with its records: holds them, writes them, or is left out of the run.
    var api = APIRecords.held
    let packages: WinUIPackages

    /// SwiftPM runs each selected test in a separate process. WinUI keeps the GDI objects of
    /// every window a test closes, and a process holds only so many - and no conformance unless asked.
    private func narrowing(_ filter: TestFilter?) -> [String] {
        let implicit = plan.entry.explicitConformance == true ? ["--skip", plan.conformance] : []
        let workers = plan.entry.isolated == true ? ["--parallel", "--num-workers", "1"] : []
        return (filter.map { ["--filter", $0.expression(conformance: plan.conformance)] } ?? implicit) + workers
    }

    func run(filter: TestFilter?, environment: ProcessEnvironment, reporter: BuildReporter) async throws -> [SuiteResult.Phase] {
        var phases: [SuiteResult.Phase] = []
        if filter == nil, plan.entry.foundation == true {
            reporter.progress("testing the foundation on Windows")
            phases.append(SuiteResult.Phase(name: "foundation", passed: try await swift(
                TestManifest(checkout).check("foundation"), environment, reporter, scratch: .leased(permit))))
        }
        let testing = plan.package.path
        let lease = try await permit.hold(
            .folder(URL(fileURLWithPath: testing).appendingPathComponent(".build")), for: "the WinUI host's suite", reporter: reporter)
        defer { lease.release() }
        let machine = Architecture(rawValue: Machine.current.architecture) ?? .arm64
        let projection = WinUIProjection(library: checkout, packages: packages, permit: permit)
        let build = try await projection.environment(for: machine, configuration: .debug, tools: tools, in: environment, reporter: reporter)
        reporter.progress("building the WinUI host's tests")
        guard try await swift(["build", "--package-path", testing, "--build-tests"], build, reporter, scratch: .held(lease)) else {
            return phases + [SuiteResult.Phase(name: "tests", passed: false)]
        }
        let products = try await ProductFolder.of(tools.swift, placing: ["--package-path", testing], environment: build)
        let modules = products.path
        reporter.progress("laying the Windows App SDK beside the test runner")
        try await WinUIHead.makeSelfContained(
            products, executables: ["\(plan.product)-test-runner.exe"], architecture: machine, machine: machine,
            dependencies: try await WinUIHead.resolvedDependencies(
                of: URL(fileURLWithPath: testing), scratch: [], compiler: tools.swift, environment: build),
            packages: packages,
            compiler: try ApplicationBuilder.compilerPath(tools.swift), cache: products.appendingPathComponent("swift-runtime"),
            reporter: reporter)
        reporter.progress("testing the WinUI host")
        phases.append(SuiteResult.Phase(name: "tests", passed: try await swift(
            ["test", "--package-path", testing, "--skip-build"] + narrowing(filter), build, reporter, scratch: .held(lease),
            names: filter)))

        guard api != .leftOut else { return phases }

        reporter.progress("checking the API records")
        let maps = ["StateUI/StateUI.WinUI/Sources/CStateUIWinUI/include", "Backends/WebView.WinUI/Relay/include", "StateUI/StateUI.Host/CStateUIHost"]
            .map { "-fmodule-map-file=\(checkout.appendingPathComponent("lib/\($0)/module.modulemap").path)" }
        let arguments = maps.flatMap { ["-Xcc", $0] }
        for module in plan.apiModules {
            let held = environment.forAPIRecord(api).setting("STATEUI_API_MODULE", to: module)
                .setting("STATEUI_API_MODULES", to: modules).setting("STATEUI_API_TRIPLE", to: "").setting("STATEUI_API_SDK", to: "")
                .setting("STATEUI_API_ARGUMENTS", to: arguments.joined(separator: "\n"))
            phases.append(SuiteResult.Phase(name: "api \(module)", passed: try await swift(
                TestManifest(checkout).check("api.module"), held, reporter,
                scratch: .leased(permit))))
        }
        return phases
    }

    private func swift(
        _ arguments: [String], _ environment: ProcessEnvironment, _ reporter: BuildReporter, scratch: TestRun.Scratch,
        names: TestFilter? = nil
    ) async throws -> Bool {
        try await TestRun.swift(tools.swift, arguments, environment, reporter, scratch: scratch, names: names, conformance: plan.conformance)
    }

    private func swift(
        _ check: TestManifest.CheckRun, _ environment: ProcessEnvironment, _ reporter: BuildReporter, scratch: TestRun.Scratch
    ) async throws -> Bool {
        try await TestRun.swift(tools.swift, check, environment, reporter, scratch: scratch)
    }
}
