// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

extension ToolingService {
    /// Plans and suite IDs in the current repository, without building any package.
    public func testPlans(in folder: URL) throws -> [String: [String]] {
        let manifest = try repositoryTests(in: folder)
        return ["portable": manifest.plans.portable, "native": manifest.native(on: Machine.current.system),
                "suites": manifest.suites.map(\.id)]
    }

    private func repositoryTests(in folder: URL) throws -> TestManifest {
        guard let manifest = try TestManifest.nearest(folder), manifest.repository else {
            throw ToolingError(.projectNotFound, "No StateUI test manifest here. Repository tests require a checkout from 0.9.")
        }
        return manifest
    }

    /// Lists the cases in a checkout package, building the test product if needed.
    public func repositoryCases(_ id: String, in folder: URL, reporter: BuildReporter) async throws -> TestSuiteList {
        let manifest = try repositoryTests(in: folder)
        let suite = try manifest.description(id)
        var list = TestSuiteList(host: suite.host, suites: [suite])
        list.tests = try await Self.package(suite, manifest: manifest).list(reporter)
        return list
    }

    func packageSuite(_ id: String, filter: String?, testID: String?, device: String?,
                      configuration: BuildConfiguration?, threadSanitizer: Bool, in folder: URL,
                      reporter: BuildReporter) async throws -> SuiteResult {
        let manifest = try repositoryTests(in: folder)
        let entry = try manifest.suite(id)
        let customBuild = configuration != nil || threadSanitizer
        if customBuild, entry.runner != .swiftpm || device != nil {
            throw ToolingError(.invalidConfiguration, "Build options require a local SwiftPM suite.")
        }
        if let device {
            guard filter == nil, testID == nil, manifest.plans.portable.contains(id) else {
                throw ToolingError(.invalidConfiguration, "A remote plan cannot guarantee this test selection.")
            }
            return try await runPlan(.portable, only: id, device: device, in: folder, reporter: reporter)
        }
        if !customBuild, filter == nil, testID == nil, entry.runner != .project,
           manifest.plans.portable.contains(id) || entry.runner == .heads {
            return try await RepositoryPlan(checkout: manifest.root).run(
                manifest.plans.portable.contains(id) ? .portable : .native, only: id, reporter: reporter)
        }
        var package = try Self.package(manifest.description(id), manifest: manifest)
        package.configuration = configuration
        package.threadSanitizer = threadSanitizer
        return try await package.run(names: filter.map { try TestFilter($0).names }, ids: testID.map { [$0] }, reporter: reporter)
    }

    static func package(_ suite: TestSuiteDescription, manifest: TestManifest?) throws -> PackageTests {
        guard suite.kind == .package else {
            throw ToolingError(.invalidConfiguration, "This host uses its own test runner. Use --filter with the host suite.")
        }
        let entry = manifest?.suites.first { $0.id == suite.id && $0.runner == .project }
        return PackageTests(suite: suite, tools: ToolResolver(), project: entry)
    }
}

extension TestManifest {
    func discover(_ host: HostFamily?, elsewhere: Bool) throws -> TestSuiteList {
        var listed: [TestSuiteDescription] = []
        let apps = Set(applications.map(\.id))
        let order = plans.portable + suites.map(\.id).filter { !plans.portable.contains($0) }
        for id in order {
            let entry = try suite(id)
            guard let path = entry.package else { continue }
            if entry.runner == .host && entry.host != host { continue }
            let folder = path == "." ? root : root.appendingPathComponent(path)
            let key = repository && entry.runner != .project ? (path == "." ? root.lastPathComponent : path) : id
            if host == .appkit && apps.contains(id) {
                listed += TestDiscovery.appKitTests(id: key, in: folder)
            } else {
                var item = try description(id)
                item.id = key
                item.onDevice = entry.onDevice == true || (entry.runner == .host && elsewhere)
                listed.append(item)
            }
        }
        // An ID is a suite's alone: a terminal takes the first of two, an editor keeps the last.
        let ids = listed.map(\.id)
        if let twice = ids.first(where: { id in ids.filter { $0 == id }.count > 1 }) {
            throw ToolingError(.invalidConfiguration, "Two suites here are found as \(twice): give one of them another id or folder.")
        }
        return TestSuiteList(host: host, suites: listed)
    }

    func description(_ id: String) throws -> TestSuiteDescription {
        let entry = try suite(id)
        guard let path = entry.package else { throw ToolingError(.invalidConfiguration, "Select a package rather than a group.") }
        return TestSuiteDescription(id: id, detail: entry.runner.rawValue, kind: entry.runner == .host ? .host : .package,
                                    packageUri: FileURI.string(path == "." ? root : root.appendingPathComponent(path)), host: entry.host)
    }
}
