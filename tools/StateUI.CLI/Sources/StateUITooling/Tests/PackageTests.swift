// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The IDs a package actually offered and the ones the caller selected from them.
struct PackageTests {
    let suite: TestSuiteDescription
    let tools: ToolResolver
    var permit = BuildPermit()
    var project: TestManifest.Suite?
    var configuration: BuildConfiguration?
    var threadSanitizer = false

    private var environment: ProcessEnvironment {
        ProcessEnvironment.inherited.removing("STATEUI_UPDATE_EXPORTS", "STATEUI_UPDATE_DOCS",
                                              "STATEUI_UPDATE_SAMPLES", "STATEUI_STALE_ONLY", "STATEUI_FILTER")
    }

    func arguments() throws -> [String] {
        let path = try FileURI.url(suite.packageUri)
        var args = ["test", "--package-path", path.path]
        if let configuration { args += ["--configuration", configuration.rawValue] }
        if threadSanitizer {
            args += ["--sanitize=thread", "--scratch-path", path.appendingPathComponent(".build/tsan").path]
        } else if suite.host == .appkit {
            args += ["--traits", HostFamily.appkit.folder, "--scratch-path", path.appendingPathComponent(".build/appkit").path]
        }
        return args
    }

    private func output(_ args: [String], reporter: BuildReporter) async throws -> (Bool, [String]) {
        let log = Gathered()
        let result = try await ProcessRunner().run(
            ProcessRequest(tools.swift, arguments: args, environment: environment),
            output: { line in
                log.add(line)
                if line.stream == .standardError || args.last != "list" { reporter.output(line) }
            })
        try Task.checkCancellation()
        return (result.succeeded, log.lines(of: .standardOutput) + (args.last == "list" ? [] : log.lines(of: .standardError)))
    }

    private func inventory(_ args: [String], reporter: BuildReporter) async throws -> [TestEntry] {
        if let project { return try await ProjectTests(suite: project, root: FileURI.url(suite.packageUri), tools: tools).list(reporter) }
        let (ok, lines) = try await output(args + ["list"], reporter: reporter)
        guard ok else { throw ToolingError(.toolFailed, "Could not list \(suite.id).") }
        let entries = lines.compactMap { line -> TestEntry? in
            let scalars = line.unicodeScalars
            guard let slash = scalars.firstIndex(of: "/"), !scalars[..<slash].contains(where: { $0.properties.isWhitespace }),
                  let dot = scalars[..<slash].firstIndex(of: "."), dot != scalars.startIndex else { return nil }
            let start = scalars.index(after: dot)
            let name = String(scalars[start...])
            return TestEntry(id: line, name: name, selectors: [String(scalars[start..<slash]), name])
        }
        guard Set(entries.map(\.id)).count == entries.count else {
            throw ToolingError(.invalidConfiguration, "Duplicate IDs in \(suite.id).")
        }
        return entries
    }

    private func lease(_ args: [String], _ reporter: BuildReporter) async throws -> BuildPermit.Lease {
        try await permit.hold(.folder(TestRun.scratch(of: args)), for: "tests of \(suite.id)", reporter: reporter)
    }

    func list(_ reporter: BuildReporter) async throws -> [TestEntry] {
        let args = try arguments()
        let held = try await lease(args, reporter)
        defer { held.release() }
        return try await inventory(args, reporter: reporter)
    }

    static func select(_ entries: [TestEntry], names: [String]?, ids: [String]?, swiftPM: Bool = true) throws -> [String] {
        let available = Set(entries.map(\.id))
        guard available.count == entries.count, !available.contains("") else {
            throw ToolingError(.invalidConfiguration, "Duplicate or empty test ID.")
        }
        guard names == nil || ids == nil else { throw ToolingError(.invalidConfiguration, "Choose names or IDs.") }
        var chosen = Set<String>()
        for id in ids ?? [] {
            guard available.contains(id) else { throw ToolingError(.invalidConfiguration, "Unknown test ID \(id).") }
            chosen.insert(id)
        }
        for name in names ?? [] {
            let hits = entries.filter { $0.selectors.contains(name) }
            if hits.isEmpty, swiftPM {
                let module = entries.filter { $0.id == name + "." + $0.name }
                if !module.isEmpty {
                    chosen.formUnion(module.map(\.id))
                    continue
                }
            }
            guard !hits.isEmpty else { throw ToolingError(.invalidConfiguration, "No test matched \(name).") }
            // SwiftPM's IDs say their module: one class in two of them is ambiguous. A project's IDs are its runner's.
            let classes = Set(hits.filter { hasName($0.name, in: $0.id) }.map { String($0.id.unicodeScalars.prefix { $0 != "/" }) })
            guard !swiftPM || classes.count <= 1 else {
                throw ToolingError(.invalidConfiguration, "Ambiguous \(name). Use --test-id: \(hits.map(\.id).joined(separator: ", ")).")
            }
            chosen.formUnion(hits.map(\.id))
        }
        if ids == nil && names == nil { chosen = available }
        guard !chosen.isEmpty else { throw ToolingError(.invalidConfiguration, "No tests selected.") }
        return entries.map(\.id).filter(chosen.contains)
    }

    func run(names: [String]?, ids: [String]?, reporter: BuildReporter) async throws -> SuiteResult {
        let args = try arguments()
        if names == nil, ids == nil, project == nil {
            let status = try await TestRun.status(tools.swift, args, environment, reporter, scratch: .leased(permit))
            return SuiteResult(suite: suite.id, phases: [.init(name: suite.id, status: status)])
        }
        let held = try await lease(args, reporter)
        defer { held.release() }
        let entries = try await inventory(args, reporter: reporter)
        let selected = try Self.select(entries, names: names, ids: ids, swiftPM: project == nil)
        let phases: [SuiteResult.Phase]
        if let project {
            phases = try await ProjectTests(suite: project, root: FileURI.url(suite.packageUri), tools: tools).run(selected, reporter)
        } else {
            let expression = "^(" + selected.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|") + ")(/.*)?$"
            let stream = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: stream) }
            let (ok, lines) = try await output(args + ["--skip-build", "--filter", expression, "--event-stream-output-path", stream.path], reporter: reporter)
            let events = (try? String(contentsOf: stream, encoding: .utf8)) ?? ""
            phases = Self.results(selected, lines: lines, succeeded: ok, events: events)
        }
        var result = SuiteResult(suite: suite.id, phases: phases)
        result.selected = selected
        result.selectors = names
        result.schemaVersion = 1
        return result
    }

    private static func hasName(_ name: String, in id: String) -> Bool {
        id.unicodeScalars.reversed().starts(with: ("." + name).unicodeScalars.reversed())
    }

    static func results(_ ids: [String], lines: [String], succeeded: Bool, events: String = "") -> [SuiteResult.Phase] {
        var outcomes: [String: SuiteResult.Status] = [:]
        var executed: [String] = []
        for result in TestReport(lines, events: events).finished {
            guard let name = result.id else { continue }
            let hits = ids.filter { $0 == name || (!name.unicodeScalars.contains(".") && hasName(name, in: $0)) }
            let id = hits.count == 1 ? hits[0] : name
            executed.append(id)
            outcomes[id] = result.status
        }
        var phases = ids.map { SuiteResult.Phase(name: $0, status: outcomes[$0] ?? .failed) }
        if !succeeded || executed.sorted() != ids.sorted() {
            phases.append(.init(name: "process and selected test coverage", passed: false))
        }
        return phases
    }
}
