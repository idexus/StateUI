// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The GTK host's suite on Linux: unfiltered, the foundation's own tests first - the C library's Glibc branches no
/// other machine runs - then the host's Testing package, every verdict held, then the facade and the web view's
/// backend held to their API records, their C modules found by their maps and pkg-config's flags.
/// Design: docs/design/tooling/repository.md#the-gtk-hosts-suite
struct GTKSuite {
    let plan: HostTestPlan
    let checkout: URL
    let tools: ToolResolver
    let permit: BuildPermit
    /// What the API phase does with its records: holds them, writes them, or is left out of the run.
    var api = APIRecords.held

    func run(filter: TestFilter?, environment: ProcessEnvironment, reporter: BuildReporter) async throws -> [SuiteResult.Phase] {
        // Every machine meets one desktop: a user who chose the accent, as GNOME's from 47 on.
        let desktop = environment.setting("ADW_DEBUG_ACCENT_COLOR", to: "blue")
        var phases: [SuiteResult.Phase] = []
        if filter == nil, plan.entry.foundation == true {
            reporter.progress("testing the foundation on Linux")
            phases.append(SuiteResult.Phase(name: "foundation", passed: try await swift(
                TestManifest(checkout).check("foundation"), desktop, reporter, scratch: .leased(permit))))
        }
        let testing = plan.package.path
        let lease = try await permit.hold(
            .folder(URL(fileURLWithPath: testing).appendingPathComponent(".build")), for: "the GTK host's suite", reporter: reporter)
        defer { lease.release() }
        reporter.progress("testing the GTK host")
        phases.append(SuiteResult.Phase(name: "tests", passed: try await swift(
            ["test", "--package-path", testing] + (filter.map { ["--filter", $0.expression(conformance: plan.conformance)] } ?? []),
            desktop, reporter, scratch: .held(lease), names: filter)))

        guard api != .leftOut else { return phases }

        reporter.progress("checking the API records")
        let modules = try await ProductFolder.of(tools.swift, placing: ["--package-path", testing], environment: environment).path
        let maps = ["StateUI/StateUI.GTK/Sources/CStateUIGTK", "StateUI/StateUI.GTK/Sources/CStateUISoup", "StateUI/StateUI.Host/CStateUIHost",
                    "Backends/WebView.GTK/Sources/CWebKitGTK"]
            .map { "-fmodule-map-file=\(checkout.path)/lib/\($0)/module.modulemap" }
        let flags = (await ToolOutput.standardOutput(.name("pkg-config"), ["--cflags", "libadwaita-1", "libsoup-3.0", "webkitgtk-6.0"]) ?? "")
            .split(whereSeparator: \.isWhitespace).map(String.init)
        let arguments = (maps + flags).flatMap { ["-Xcc", $0] }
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
