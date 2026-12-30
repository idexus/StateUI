// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// The plans of a checkout's suites.
final class RepositoryPlanTests: XCTestCase {
    static let root = (0..<6).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }

    static func copyPlan(to folder: URL) throws {
        for name in [TestManifest.name, WorkspaceFile.name] {
            try FileManager.default.copyItem(at: root.appendingPathComponent(name), to: folder.appendingPathComponent(name))
        }
    }

    func testAChangedPlanIsReadWithoutRebuildingTheTool() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent(TestManifest.name)
        let json = #"{"schemaVersion":1,"suites":[{"id":"desk","runner":"swiftpm","package":"Desk"}],"plans":{"portable":["desk"]}}"#
        try json.write(to: file, atomically: true, encoding: .utf8)
        XCTAssertEqual(try TestManifest(root).plans.portable, ["desk"])
        XCTAssertTrue(try FolderFiles.every(under: root).contains(TestManifest.name))
        for bad in [json.replacingOccurrences(of: ":1", with: ":2"),
                    json.replacingOccurrences(of: "Desk", with: "../Desk"),
                    json.replacingOccurrences(of: "[\"desk\"]", with: "[\"desk\",\"desk\"]")] {
            try bad.write(to: file, atomically: true, encoding: .utf8)
            XCTAssertThrowsError(try TestManifest(root))
        }
        try json.replacingOccurrences(of: "desk", with: "other").write(to: file, atomically: true, encoding: .utf8)
        XCTAssertEqual(try TestManifest(root).plans.portable, ["other"])
    }

    /// The portable plan holds the owner packages in their order; the native one the host suites a machine runs, on a
    /// Mac the applications built as AppKit heads after AppKit's.
    func testAPlanHoldsItsSuitesInOrder() throws {
        let manifest = try TestManifest(Self.root)
        XCTAssertEqual(manifest.plans.portable, ["core", "host-layer", "conformance", "testing", "capacitykit", "aura", "gallery", "helloworld", "notes", "packlight", "studio", "tool"])
        XCTAssertEqual(manifest.native(on: "macos"), ["host:appkit", "apps:appkit", "host:uikit", "host:android", "host:web"])
        XCTAssertEqual(manifest.native(on: "linux"), ["host:gtk", "host:web"])
        XCTAssertEqual(manifest.native(on: "windows"), ["host:winui"])
    }

    /// THE LIBRARY'S TESTS RUN IN PROCESSES SIDE BY SIDE, the other packages' in one: a process a test pays where
    /// the tests are many and long, and costs the host layer's small ones more than it gives.
    func testOnlyTheLibrarysTestsRunInProcesses() throws {
        let manifest = try TestManifest(Self.root)
        XCTAssertEqual(manifest.testing("core"), ["test", "--parallel", "--package-path", Self.root.appendingPathComponent(".").path])
        XCTAssertEqual(manifest.testing("host-layer"), ["test", "--package-path", Self.root.appendingPathComponent("lib/StateUI/StateUI.Host").path])
        XCTAssertEqual(manifest.suites.filter { $0.parallel == true }.map(\.id), ["core"])
        XCTAssertNil(manifest.testing("host:appkit"))
    }

    /// A device a native plan is given goes to the host it is a device of - an iPhone's name to UIKit's suite, an
    /// Android serial to Android's - the other host taking its own; a name of neither's is refused.
    func testADeviceGoesToItsHostAlone() throws {
        let uikit = [Destination(id: "C899", udid: "C899", name: "iPhone 18 Pro", kind: .simulator, version: "27.0")]
        let android = [Destination(id: "190a991d", udid: "190a991d", name: "CPH2363", kind: .device, version: "15")]
        XCTAssertEqual(try RepositoryPlan.devices("iPhone 18 Pro", uikit: uikit, android: android), [.uikit: "iPhone 18 Pro"])
        XCTAssertEqual(try RepositoryPlan.devices("C899", uikit: uikit, android: android), [.uikit: "C899"])
        XCTAssertEqual(try RepositoryPlan.devices("190a991d", uikit: uikit, android: android), [.android: "190a991d"])
        XCTAssertEqual(try RepositoryPlan.devices(nil, uikit: uikit, android: android), [:])
        XCTAssertThrowsError(try RepositoryPlan.devices("Pixel 9", uikit: uikit, android: android))
    }

    /// A DEVICE NO SUITE HERE TAKES IS REFUSED: a machine's name written wrong never runs the plan on this one
    /// instead, green as if the machine had.
    func testADeviceNoSuiteHereTakesIsRefused() async throws {
        #if !os(Windows)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("plan-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"repository":true,"suites":[{"id":"desk","runner":"swiftpm","package":"."}],"plans":{"portable":["desk"]}}"#
        try json.write(to: root.appendingPathComponent(TestManifest.name), atomically: true, encoding: .utf8)
        let (swift, asked) = (root.appendingPathComponent("swift"), root.appendingPathComponent("asked"))
        try "#!/bin/sh\necho \"$*\" >> '\(asked.path)'\necho 'Executed 1 test, with 0 failures'\n"
            .write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let plan = RepositoryPlan(
            checkout: root, environment: ["SWIFT_BIN": swift.path], permit: BuildPermit(folder: root.appendingPathComponent("state")))

        do {
            _ = try await plan.run(.portable, only: "desk", device: "Ubuntuu", reporter: BuildReporter())
            XCTFail("the plan ran here for a machine nobody knows")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidConfiguration)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: asked.path), "nothing ran")
        #endif
    }

    /// THE HEADS BUILD THE WORKSPACE'S APPLICATIONS WITHOUT THE PORTABLE PLAN NAMING THEM, AND BUILDING NONE FAILS:
    /// a heads suite that found no application proved nothing.
    func testTheHeadsFindTheWorkspacesApplicationsAndBuildingNoneFails() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("heads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"repository":true,"suites":[{"id":"apps:appkit","runner":"heads"}],"plans":{"portable":[],"native":{"macos":["apps:appkit"],"linux":["apps:appkit"],"windows":["apps:appkit"]}}}"#
        try Data(json.utf8).write(to: root.appendingPathComponent(TestManifest.name))
        try WorkspaceFile(projects: ["apps/Desk"]).write(to: root.appendingPathComponent(WorkspaceFile.name))
        XCTAssertEqual(try TestManifest(root).applications.compactMap(\.package), ["apps/Desk"])

        try WorkspaceFile(projects: []).write(to: root.appendingPathComponent(WorkspaceFile.name))
        let ran = try await RepositoryPlan(checkout: root, permit: BuildPermit(folder: root.appendingPathComponent("state")))
            .run(.native, only: "apps:appkit", reporter: BuildReporter())
        XCTAssertEqual(ran.phases, [SuiteResult.Phase(name: "apps:appkit built no application", passed: false)])
    }

    /// A WHOLE PACKAGE THROUGH ITS PLAN KEEPS ITS SKIP: the plan's phase takes the run's status, as the package run
    /// alone does.
    func testAWholePackageThroughItsPlanKeepsItsSkip() async throws {
        #if !os(Windows)
        let status = try await run(skipped)
        XCTAssertEqual(status, .skipped, "the plan keeps the skip")
        #endif
    }

    #if !os(Windows)
    private func run(_ lines: [String]) async throws -> SuiteResult.Status {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("run-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"suites":[{"id":"desk","runner":"swiftpm","package":"."}],"plans":{"portable":["desk"]}}"#
        try Data(json.utf8).write(to: root.appendingPathComponent(TestManifest.name))
        let swift = root.appendingPathComponent("swift")
        let script = "#!/bin/sh\ncat <<'OUTPUT'\n" + lines.joined(separator: "\n") + "\nOUTPUT\n"
        try Data(script.utf8).write(to: swift)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let plan = RepositoryPlan(checkout: root, environment: ["SWIFT_BIN": swift.path],
                                  permit: BuildPermit(folder: root.appendingPathComponent("state")))
        return try await plan.run(.portable, only: "desk", reporter: BuildReporter()).status
    }

    private let skipped = ["Test Case '-[M.OptionalTests testOne]' skipped (0.001 seconds).",
                           "Executed 1 test, with 1 test skipped and 0 failures (0 unexpected)"]

    /// A diagnostic contributes no passing result.
    func testAPlanIgnoresInformationBesideASkip() async throws {
        let status = try await run(skipped + ["ℹ Test server passed after 0.001 seconds."])
        XCTAssertEqual(status, .skipped, "the only completed test was skipped")
    }

    /// A passing Swift test makes a mixed run pass.
    func testAPlanCountsNativeSwiftPasses() async throws {
        let status = try await run(skipped + ["\u{1007c8}  Test \"reads skipped records\" started.",
                                             "\u{10105b}  Test \"reads skipped records\" passed after 0.001 seconds.",
                                             "\u{10105b}  Test run with 1 test in 1 suite passed after 0.001 seconds."])
        XCTAssertEqual(status, .passed, "Swift Testing ran and passed beside the skipped XCTest")
    }

    /// A successful process must still run a test.
    func testAPlanRejectsProgressShapedProse() async throws {
        let status = try await run(["[1/3] Testing the connection to the server"])
        XCTAssertEqual(status, .failed, "the plan ran zero tests")
    }
    #endif
}
