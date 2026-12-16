// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import ArgumentParser
import Foundation
import StateUITooling
import StateUIToolingProtocol

struct PreviewCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(commandName: "preview", abstract: "Runs a project's registered scenario from fresh state.")
    enum Mode: String, ExpressibleByArgument { case start, replay }
    @Option(help: "Application folder.") var project: String?
    @Option(help: "Registered scenario ID.") var scenario: String?
    @Flag(help: "List registered scenarios without running tests.") var list = false
    @Option(help: "Check initial state or replay the full scenario.") var mode: Mode = .replay
    @Option(help: "Native host. Omit for a model test.") var host: HostFamily?
    @Option(help: "Target device.") var device: String?
    @OptionGroup var output: OutputOptions

    private struct Result: Codable, Sendable {
        let scenario: ProjectScenario
        let mode: String
        let freshState: Bool
        let passed: Bool
        let firstDifference: String?
        let repeatArguments: [String]
    }

    func run() async throws {
        let root = URL(fileURLWithPath: project ?? FileManager.default.currentDirectoryPath)
        let service = ToolingService()
        if list {
            guard scenario == nil else { throw ValidationError("Choose --list or --scenario.") }
            try await output.answer({ try service.scenarios(in: root, host: host) }, text: {
                $0.map { "\($0.id) [\($0.host?.rawValue ?? "model")] \($0.intent)" }.joined(separator: "\n")
            })
            return
        }
        guard let scenario else { throw ValidationError("Supply --scenario or --list.") }
        var passed = false
        try await output.answer({
            let entry = try service.scenario(scenario, in: root, host: host)
            guard let test = mode == .start ? entry.start : entry.test,
                  test.wholeMatch(of: /[A-Za-z0-9_.]+\/[A-Za-z0-9_]+/) != nil else {
                throw ToolingError(.invalidConfiguration, "No single test registered for \(mode.rawValue) of \(scenario).")
            }
            var request = TestRunRequest(suite: entry.suite, host: host, device: device)
            request.selectors = [test]
            let lines = Gathered()
            let ran = try await service.runTests(request, in: root, reporter: BuildReporter(output: lines.add))
            passed = ran.passed && !ran.phases.isEmpty
            var args = ["stateui", "preview", "--project", root.path, "--scenario", scenario, "--mode", mode.rawValue]
            if let host { args += ["--host", host.rawValue] }
            if let device { args += ["--device", device] }
            let errors = lines.lines(of: .standardOutput) + lines.lines(of: .standardError)
            let first = errors.first { $0.contains("error:") || $0.contains("failed:") }
            let diagnostic = first.map { String($0.prefix(512)) } ?? ran.phases.first(where: { !$0.passed })?.name ?? "Missing result"
            return Result(scenario: entry, mode: mode.rawValue, freshState: true, passed: passed,
                          firstDifference: passed ? nil : diagnostic, repeatArguments: args)
        }, text: { value in
            "\(value.scenario.intent)\nFresh state — \(value.scenario.initial)\n\(value.firstDifference ?? "Passed")"
        })
        if !passed { throw ExitCode.failure }
    }
}
