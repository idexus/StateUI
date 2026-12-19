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
    @Option(help: "Compare with a JSON result from the same registered test.") var compare: String?
    @OptionGroup var output: OutputOptions

    private struct Result: Codable, Sendable {
        let schema: Int
        let scenario: ProjectScenario
        let release: String?
        let revision: String?
        let dirty: Bool?
        let change: String?
        let difference: Difference?
        let mode: String
        let freshState: Bool
        let passed: Bool
        let firstDifference: String?
        let repeatArguments: [String]
    }

    private struct Difference: Codable, Sendable {
        let step: Int
        let target: String
        let expected: String
        let actual: String

        init?(_ line: String) {
            guard let match = line.firstMatch(of: /Step ([0-9]+), (.+)/), let step = Int(match.1),
                  let (target, rest) = Self.target(match.2), let (expected, value) = Self.split(rest) else { return nil }
            self.step = step
            self.target = target
            self.expected = expected
            actual = line.contains("caught error: \"") && value.hasSuffix("\"") ? String(value.dropLast()) : value
        }

        /// `written` - `<view>, <Owner.member> expected <values>` - split after the member, the first `, Owner.member
        /// expected ` outside quotes: a view's name quoted in it never moves the split.
        static func target(_ written: Substring) -> (String, Substring)? {
            var (quoted, escaped) = (false, false)
            var index = written.startIndex
            while index < written.endIndex {
                let character = written[index]
                if quoted {
                    if escaped { escaped = false } else if character == "\\" { escaped = true } else if character == "\"" { quoted = false }
                } else if character == "\"" {
                    quoted = true
                } else if let member = written[index...].prefixMatch(of: /, \w+\.\w+(?= expected )/) {
                    return (String(written[..<member.range.upperBound]), written[member.range.upperBound...].dropFirst(" expected ".count))
                }
                index = written.index(after: index)
            }
            return nil
        }

        /// `written` - `<expected>, got <actual>`, each a value's `String(describing:)` as `TestElement.expect` says
        /// it - split at the first `, got ` outside quotes and brackets, so words a value holds never move it.
        static func split(_ written: Substring) -> (String, String)? {
            var (depth, quoted, escaped) = (0, false, false)
            var index = written.startIndex
            while index < written.endIndex {
                let character = written[index]
                if quoted {
                    if escaped { escaped = false } else if character == "\\" { escaped = true } else if character == "\"" { quoted = false }
                } else if character == "\"" {
                    quoted = true
                } else if character == "(" || character == "[" {
                    depth += 1
                } else if character == ")" || character == "]" {
                    depth -= 1
                } else if depth == 0, written[index...].hasPrefix(", got ") {
                    return (String(written[..<index]), String(written[written.index(index, offsetBy: 6)...]))
                }
                index = written.index(after: index)
            }
            return nil
        }
    }

    private func previous(for entry: ProjectScenario) throws -> Result? {
        guard let compare else { return nil }
        let url = URL(fileURLWithPath: compare)
        guard let data = try? Data(contentsOf: url),
              let record = try? ToolingJSON.decoder().decode(Envelope<Result>.self, from: data),
              record.apiVersion == Release.newestAPIVersion, record.result.schema == 1 else {
            throw ToolingError(.invalidConfiguration, "Incompatible preview result. Run again with this tool and --format json.")
        }
        let before = record.result
        guard before.scenario.id == entry.id, before.scenario.suite == entry.suite, before.scenario.host == entry.host,
              before.scenario.initial == entry.initial, before.scenario.intent == entry.intent,
              before.mode == mode.rawValue,
              (mode == .start ? before.scenario.start == entry.start : before.scenario.test == entry.test) else {
            throw ToolingError(.invalidConfiguration, "The scenario, initial conditions, mode or target changed. Record a fresh baseline.")
        }
        return before
    }

    func run() async throws {
        let root = URL(fileURLWithPath: project ?? FileManager.default.currentDirectoryPath)
        let service = ToolingService()
        if list {
            guard scenario == nil, compare == nil else { throw ValidationError("Choose --list or --scenario.") }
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
            let baseline = try previous(for: entry)
            let project = try? await service.describeProject(containing: root)
            let library = project?.libraries.count == 1 ? project?.libraries.first : nil
            var request = TestRunRequest(suite: entry.suite, host: host, device: device)
            request.selectors = [test]
            let lines = Gathered()
            let ran = try await service.runTests(request, in: root, reporter: BuildReporter(output: lines.add))
            // A scenario is one test: a selector its runner answers with several proves none of them in particular.
            if let selected = ran.selected, selected.count != 1 {
                throw ToolingError(.invalidConfiguration, "\(test) selects \(selected.count) tests of \(entry.suite) (\(selected.joined(separator: ", "))): a scenario names one.")
            }
            passed = ran.status == .passed && !ran.phases.isEmpty
            var args = ["stateui", "preview", "--project", root.path, "--scenario", scenario, "--mode", mode.rawValue]
            if let host { args += ["--host", host.rawValue] }
            if let device { args += ["--device", device] }
            let errors = lines.lines(of: .standardOutput) + lines.lines(of: .standardError)
            let first = errors.first { $0.contains("error:") || $0.contains("failed:") }
            let diagnostic = first.map { String($0.prefix(512)) } ?? ran.phases.first(where: { $0.status == .failed })?.name
                ?? (ran.status == .skipped ? "Scenario skipped" : "Missing result")
            let difference = passed ? nil : first.flatMap(Difference.init)
            let change = baseline.map { before in
                if before.passed != passed { return passed ? "Now passes" : "Now fails" }
                if before.difference?.step != difference?.step || before.difference?.actual != difference?.actual
                    || before.difference?.expected != difference?.expected || before.difference?.target != difference?.target {
                    return "First difference changed"
                }
                if !passed && difference == nil { return "No comparable step" }
                return "Same tested outcome"
            }
            return Result(schema: 1, scenario: entry, release: library?.release, revision: library?.revision,
                          dirty: library?.dirty, change: change, difference: difference,
                          mode: mode.rawValue, freshState: true, passed: passed,
                          firstDifference: passed ? nil : diagnostic, repeatArguments: args)
        }, text: { value in
            [value.scenario.intent, "Fresh state — " + value.scenario.initial,
             value.firstDifference ?? "Passed", value.change].compactMap { $0 }.joined(separator: "\n")
        })
        if !passed { throw ExitCode.failure }
    }
}
