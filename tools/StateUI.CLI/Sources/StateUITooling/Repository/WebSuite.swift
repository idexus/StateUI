// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The Web host's suite: `lib/StateUI/StateUI.Web/Testing` built for WebAssembly, its facade held to its API record,
/// the host's own tests run in Node over a page with just enough of a DOM, then - in a browser's own page, headless -
/// the conformance families and the host's tests that need its layout, focus, dialogs and input.
/// Design: docs/design/tooling/repository.md#the-web-hosts-suite
struct WebSuite {
    let plan: HostTestPlan
    let checkout: URL
    let tools: ToolResolver
    let permit: BuildPermit
    /// What the API phase does with its records: holds them, writes them, or is left out of the run.
    var api = APIRecords.held

    private var testing: URL { plan.package }
    private var relay: String { checkout.appendingPathComponent("lib/StateUI/StateUI.Web/JavaScript/stateui-web.js").path }

    func run(filter: TestFilter?, environment: ProcessEnvironment, reporter: BuildReporter) async throws -> [SuiteResult.Phase] {
        let target = try await BuildTarget.web(compiler: tools.swift, configuration: .debug)
        guard let sdk = target.webSDK else { throw ToolingError(.internalError, "The Web target named no Swift SDK.") }
        let scratch = testing.appendingPathComponent(".build/web")
        let lease = try await permit.hold(.folder(scratch), for: "the Web host's suite", reporter: reporter)
        defer { lease.release() }
        // The tests' archive only gains members: one of a source since renamed or gone would link twice. Made anew.
        try? FileManager.default.removeItem(at: scratch.appendingPathComponent("out/Products/Debug-webassembly-wasm32/lib\(plan.product).a"))
        let common = ["--package-path", testing.path, "--scratch-path", scratch.path, "--swift-sdk", sdk]
        let building = environment
        reporter.progress("building the Web host's tests")
        let built = try await ProcessRunner().run(
            ProcessRequest(tools.swift, arguments: ["build", "--build-tests"] + common, environment: building), output: reporter.output)
        try Task.checkCancellation()
        guard built.succeeded else { return [SuiteResult.Phase(name: "tests", passed: false)] }
        let products = try await ProductFolder.of(tools.swift, placing: common, environment: building).path

        var phases: [SuiteResult.Phase] = []
        if api != .leftOut {
            for module in plan.apiModules {
                let passed = try await recordAPI(sdk: sdk, products: products, module: module, environment: environment, reporter: reporter)
                phases.append(SuiteResult.Phase(name: "api \(module)", passed: passed))
            }
        }
        let program = "\(products)/\(plan.product)-test-runner.wasm"
        let runner = testing.appendingPathComponent("JavaScript").path
        let listed = (await ToolOutput.standardOutput(.name("node"), ["\(runner)/run.mjs", relay, program, "--list-tests"]) ?? "")
            .split(separator: "\n").map(String.init).filter { $0.hasPrefix("\(plan.product).") }
        // A listing that failed or ran out of time lists nothing, and a name it holds nothing of runs nothing.
        let selection = try WebTestSelection(plan)
        let missing = selection.missing(listed, filter: filter)
        guard missing.isEmpty else {
            reporter.progress("no test listed for \(missing.joined(separator: ", "))")
            return phases + [SuiteResult.Phase(name: "tests listed", passed: false)]
        }
        let (inNode, inBrowser) = selection.split(listed, filter: filter)
        if !inNode.isEmpty {
            reporter.progress("running the Web host's tests in Node")
            phases.append(SuiteResult.Phase(name: "tests in Node", passed: try await node(
                ["\(runner)/run.mjs", relay, program, inNode.joined(separator: ",")], environment, reporter)))
        }
        if !inBrowser.isEmpty {
            guard let browser = await Self.chromium(environment: environment) else {
                throw ToolingError(.missingToolchain, "The Web host's browser tests need Google Chrome or Chromium; STATEUI_BROWSER names another.")
            }
            reporter.progress("running the conformance families and the host's browser tests in \(URL(fileURLWithPath: browser).lastPathComponent)")
            phases.append(SuiteResult.Phase(name: "tests in a browser", passed: try await node(
                ["\(runner)/run-in-browser.mjs", browser, program, inBrowser.joined(separator: ",")], environment, reporter)))
        }
        return phases
    }

    /// Google Chrome or Chromium, as the browser tests drive them over DevTools - or the one `STATEUI_BROWSER` names.
    static func chromium(environment: ProcessEnvironment) async -> String? {
        if let named = ProcessInfo.processInfo.environment["STATEUI_BROWSER"], !named.isEmpty { return named }
        for path in ["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "/Applications/Chromium.app/Contents/MacOS/Chromium"]
            where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        let search = SearchPath(environment: ProcessInfo.processInfo.environment)
        return ["google-chrome", "google-chrome-stable", "chromium", "chromium-browser"].lazy.compactMap { search.find($0)?.path }.first
    }

    private func node(_ arguments: [String], _ environment: ProcessEnvironment, _ reporter: BuildReporter) async throws -> Bool {
        let result = try await ProcessRunner().run(ProcessRequest(.name("node"), arguments: arguments, environment: environment), output: reporter.output)
        try Task.checkCancellation()
        return result.succeeded
    }

    /// The facade the WebAssembly build made, held to its API record.
    private func recordAPI(sdk: String, products: String, module: String, environment: ProcessEnvironment, reporter: BuildReporter) async throws -> Bool {
        let shown = await ToolOutput.text(tools.swift, ["sdk", "configure", "--show-configuration", sdk]) ?? ""
        let value = { (key: String) in
            shown.split(separator: "\n").first { $0.hasPrefix("\(key): ") }.map { String($0.dropFirst(key.count + 2)) } ?? ""
        }
        let map = checkout.appendingPathComponent("lib/StateUI/StateUI.Web/Sources/CStateUIWeb/module.modulemap").path
        let held = environment.forAPIRecord(api).setting("STATEUI_API_MODULE", to: module)
            .setting("STATEUI_API_MODULES", to: products).setting("STATEUI_API_TRIPLE", to: "wasm32-unknown-wasip1")
            .setting("STATEUI_API_SDK", to: value("sdkRootPath"))
            .setting("STATEUI_API_ARGUMENTS", to: ["-resource-dir", value("swiftResourcesPath"), "-Xcc", "-fmodule-map-file=\(map)"].joined(separator: "\n"))
        return try await TestRun.swift(
            tools.swift, TestManifest(checkout).arguments(for: "api.module"),
            held, reporter, scratch: .leased(permit))
    }
}
