// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// Version one of the test inventory owned by the selected tree.
/// Design: docs/design/tooling/repository.md#test-manifest
struct TestManifest: Sendable {
    static let name = "stateui-tests.json"

    struct Suite: Codable, Sendable {
        enum Runner: String, Codable { case swiftpm, host, heads, project }
        let id: String
        let runner: Runner
        var package: String?
        var product: String?
        var parallel: Bool?
        var host: HostFamily?
        var conformance: String?
        var declarations: String?
        var foundation: Bool?
        var explicitConformance: Bool?
        var isolated: Bool?
        var browser: String?
        var registry: String?
        var onDevice: Bool?
        var apiModules: [String]?
    }

    struct Check: Decodable, Sendable {
        let suite: String
        let selectors: [String]?
        let module: String?
    }

    struct Plans: Codable, Sendable {
        var portable: [String]
        var native: [String: [String]]?
    }

    private struct File: Decodable {
        let schemaVersion: Int
        let repository: Bool?
        let suites: [Suite]
        var plans: Plans?
        let checks: [String: Check]?
        let scenarios: [ProjectScenario]?
    }

    let root: URL
    let suites: [Suite]
    let applications: [Suite]
    let plans: Plans
    let checks: [String: Check]
    let scenarios: [ProjectScenario]
    let repository: Bool

    static func nearest(_ folder: URL) throws -> TestManifest? {
        var current = RealPath.of(folder)
        while true {
            if FileManager.default.fileExists(atPath: current.appendingPathComponent(name).path) {
                return try TestManifest(current)
            }
            guard let parent = Folders.parent(of: current) else { return nil }
            current = parent
        }
    }

    init(_ root: URL) throws {
        self.root = root
        let location = root.appendingPathComponent(Self.name)
        func invalid(_ reason: String) -> ToolingError {
            ToolingError(.invalidConfiguration, "\(location.path): \(reason)")
        }
        let file: File
        do { file = try JSONDecoder().decode(File.self, from: Data(contentsOf: location)) }
        catch { throw invalid("Cannot read the test manifest (required from StateUI 0.9): \(error)") }
        guard file.schemaVersion == 1 else { throw invalid("Unsupported schemaVersion \(file.schemaVersion).") }
        repository = file.repository == true
        var expanded = file.plans ?? Plans(portable: [])
        var apps: [Suite] = []
        // The workspace's applications are the heads' to build as much as the portable plan's to test.
        let expands = expanded.portable.contains("@applications")
        if expands || file.suites.contains(where: { $0.runner == .heads }) {
            let workspace = try WorkspaceFile.read(root.appendingPathComponent(WorkspaceFile.name))
            apps = workspace.projects.map {
                Suite(id: root.appendingPathComponent($0).lastPathComponent.lowercased(), runner: .swiftpm, package: $0)
            }
            expanded.portable = expanded.portable.flatMap { $0 == "@applications" ? apps.map(\.id) : [$0] }
        }
        applications = apps
        suites = file.suites + (expands ? apps : [])
        plans = expanded
        checks = file.checks ?? [:]
        scenarios = file.scenarios ?? []
        var keys = Set<String>()
        for scenario in scenarios {
            guard scenario.id.wholeMatch(of: /[A-Za-z0-9._-]+/) != nil, !scenario.intent.isEmpty,
                  keys.insert(scenario.id + ":" + (scenario.host?.rawValue ?? "model")).inserted,
                  !scenario.suite.isEmpty, !scenario.test.isEmpty else { throw invalid("Invalid or duplicate scenario \(scenario.id).") }
        }
        var ids = Set<String>()
        for suite in suites {
            guard !suite.id.isEmpty, ids.insert(suite.id).inserted else { throw invalid("Invalid or duplicate suite \(suite.id).") }
            // Only a host's suite runs on a device; a package's runner and a project's run here, and take none.
            guard suite.onDevice != true || suite.runner == .host else {
                throw invalid("\(suite.id) runs here: onDevice stands on a host's suite alone.")
            }
            if suite.runner != .heads {
                guard let path = suite.package, !path.isEmpty else { throw invalid("Missing package for \(suite.id).") }
                if path != "." { _ = try FolderFiles.place(path, in: root) }
            }
            if suite.runner == .host {
                guard let host = suite.host, suite.id == "host:" + host.rawValue,
                      let type = suite.conformance, TestFilter.isClass(type),
                      SwiftIdentifier.accepts(type[...].unicodeScalars) else {
                    throw invalid("Invalid host suite \(suite.id).")
                }
            }
            if suite.runner == .project || suite.runner == .host {
                guard let product = suite.product, product.wholeMatch(of: /[A-Za-z0-9_][A-Za-z0-9_.-]*/) != nil else {
                    throw invalid("Invalid test product for \(suite.id).")
                }
            }
        }
        for plan in [plans.portable] + Array((plans.native ?? [:]).values) {
            guard Set(plan).count == plan.count, Set(plan).isSubset(of: ids) else {
                throw invalid("Unknown or repeated suite in \(plan).")
            }
        }
        for (role, check) in checks where !ids.contains(check.suite) {
            throw invalid("Unknown suite for \(role).")
        }
    }

    func suite(_ id: String) throws -> Suite {
        guard let suite = suites.first(where: { $0.id == id }) else {
            throw ToolingError(.invalidConfiguration, "No suite \(id). Available: \(suites.map(\.id).joined(separator: ", ")).")
        }
        return suite
    }

    func native(on system: String) -> [String] { plans.native?[system] ?? [] }
}
