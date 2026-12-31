// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class TestDiscoveryTests: XCTestCase {
    private var root: URL!

    /// A checkout in small: its own package, the library's, three hosts' and a backend's, and an application -
    /// each with a test target but the backend.
    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("suites-\(UUID().uuidString)/Checkout")
        let tested = "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(name: \"P\", targets: [.testTarget(name: \"T\")])\n"
        for folder in ["", "lib/StateUI/Core", "lib/StateUI/StateUI.AppKit", "lib/StateUI/StateUI.GTK/Testing",
                       "lib/StateUI/StateUI.Android/Tests", "lib/StateUI/StateUI.UIKit/Tests", "apps/Notes"] {
            try write(tested, to: "\(folder)/Package.swift")
        }
        try write("// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(name: \"B\")\n", to: "lib/Backends/WebView.GTK/Package.swift")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root.deletingLastPathComponent())
    }

    private func write(_ text: String, to path: String) throws {
        let file = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: file, atomically: true, encoding: .utf8)
    }

    private func suites(_ host: HostFamily?) -> [TestSuiteDescription] {
        TestDiscovery.suites(in: root, host: host, applications: [root.appendingPathComponent("apps/Notes")])
    }

    /// AppKit runs the library, its own package as its suite and the application as an AppKit head, and no other
    /// host's; a package with no test target is no suite.
    func testAppKitRunsItsOwnPackageAndItsApplicationsAsHeads() {
        let found = suites(.appkit)
        XCTAssertEqual(found.map(\.id), ["Checkout", "lib/StateUI/Core", "lib/StateUI/StateUI.AppKit", "apps/Notes"])
        XCTAssertEqual(found.map(\.kind), [.package, .package, .host, .package])
        XCTAssertEqual(found.map(\.host), [nil, nil, .appkit, .appkit])
        XCTAssertFalse(found.contains { $0.onDevice })
    }

    /// With no host every package but a host's runs as plain Swift.
    func testNoHostRunsEveryPackageButTheHostsAsPlainSwift() {
        let found = suites(nil)
        XCTAssertEqual(found.map(\.id), ["Checkout", "lib/StateUI/Core", "apps/Notes"])
        XCTAssertTrue(found.allSatisfy { $0.kind == .package && $0.host == nil && !$0.onDevice })
    }

    func testComponentsAreDiscoveredAsPortablePackages() throws {
        try write(".testTarget(", to: "lib/Extensions/TrailKit/Package.swift")
        try write(".target(", to: "lib/Extensions/Plain/Package.swift")
        for host in [nil, HostFamily.appkit, .android] {
            let components = suites(host).filter { $0.id.hasPrefix("lib/Extensions/") }
            XCTAssertEqual(components.map(\.id), ["lib/Extensions/TrailKit"])
            XCTAssertEqual(components.first?.kind, .package)
            XCTAssertNil(components.first?.host)
        }
    }

    func testAnApplicationHeadWithNativeTestsRunsAlongsideItsAppKitApplication() throws {
        try write(".testTarget(", to: "apps/Notes/Platforms/AppKit/Package.swift")
        let found = suites(.appkit)
        XCTAssertTrue(found.contains { $0.id == "apps/Notes" && $0.host == .appkit })
        let native = try XCTUnwrap(found.first { $0.id == "apps/Notes/Platforms/AppKit" })
        XCTAssertEqual(native.kind, .package)
        XCTAssertEqual(try FileURI.url(native.packageUri).lastPathComponent, "AppKit")
        XCTAssertFalse(suites(nil).contains { $0.id == native.id })
    }

    /// A host whose tests stand in a `Testing` package runs that package as its suite.
    func testATestingPackageIsItsHostsSuite() {
        let found = suites(.gtk)
        XCTAssertEqual(found.map(\.id), ["Checkout", "lib/StateUI/Core", "lib/StateUI/StateUI.GTK/Testing", "apps/Notes"])
        XCTAssertEqual(found[2].kind, .host)
        XCTAssertEqual(found[2].host, .gtk)
        XCTAssertNil(found[3].host, "an application runs as plain Swift for GTK")
    }

    /// A host worked in a guest - GTK's and WinUI's on a Mac - runs its own suite there, named as a device is.
    func testAGuestsHostRunsItsSuiteInTheGuest() {
        let found = TestDiscovery.suites(in: root, host: .gtk, applications: [root.appendingPathComponent("apps/Notes")], elsewhere: true)
        XCTAssertEqual(found.filter(\.onDevice).map(\.id), ["lib/StateUI/StateUI.GTK/Testing"])
        XCTAssertTrue(found.first { $0.onDevice }?.detail.contains("on the machine chosen") ?? false)
    }

    /// Android and UIKit run their host's suite last, on a device, and the application as plain Swift.
    func testADevicesSuiteRunsLastOnTheDevice() {
        for (host, folder) in [(HostFamily.android, "lib/StateUI/StateUI.Android/Tests"), (.uikit, "lib/StateUI/StateUI.UIKit/Tests")] {
            let found = suites(host)
            XCTAssertEqual(found.map(\.id), ["Checkout", "lib/StateUI/Core", "apps/Notes", folder], "\(host)")
            XCTAssertEqual(found.filter(\.onDevice).map(\.id), [folder], "\(host)")
            XCTAssertEqual(found.last?.host, host)
            XCTAssertEqual(found.last?.packageUri, FileURI.string(root.appendingPathComponent(folder)))
        }
    }

    /// A suite is named by its package's path from the folder, the same on every platform.
    func testASuiteIsNamedByItsPathWithForwardSlashes() {
        XCTAssertTrue(suites(.gtk).allSatisfy { !$0.id.contains("\\") })
        XCTAssertEqual(TestDiscovery.host(of: root.appendingPathComponent("lib/Backends/WebView.GTK")), .gtk)
        XCTAssertNil(TestDiscovery.host(of: root.appendingPathComponent("apps/Notes")))
    }

    /// A run takes a suite the folder holds for the host, and a device for a suite that runs on one.
    func testARunTakesAHeldSuiteAndADevicesSuiteItsDevice() async throws {
        try write(
            #"{ "schemaVersion": 1, "library": { "path": "." }, "projects": ["apps/Notes"] }"#, to: "stateui-workspace.json")
        try write("", to: "apps/Notes/Platforms/AppKit/Package.swift")
        try write(#"{"build":1,"identifier":"com.example.notes","schemaVersion":1,"version":"1.0.0"}"#, to: "apps/Notes/stateui.json")
        let service = ToolingService()
        let listed = try await service.discoverTests(for: .android, in: root)
        XCTAssertEqual(listed.suites.map(\.id), ["Checkout", "lib/StateUI/Core", "apps/Notes", "lib/StateUI/StateUI.Android/Tests"])
        for (suite, refusal) in [("lib/StateUI/StateUI.AppKit", "No suite"), ("lib/StateUI/StateUI.Android/Tests", "runs on a device")] {
            do {
                _ = try await service.runTests(TestRunRequest(suite: suite, host: .android), in: root, reporter: BuildReporter())
                XCTFail("\(suite) ran")
            } catch let error as ToolingError {
                XCTAssertEqual(error.code, .invalidConfiguration)
                XCTAssertTrue(error.message.contains(refusal), error.message)
            }
        }
    }

    #if os(macOS)
    /// On a Mac a GTK or WinUI host suite runs on another machine, and one named by no guest or machine paired is
    /// refused before anything runs.
    func testAGuestsHostSuiteIsRefusedWithoutItsGuest() async throws {
        for marked in ["lib/StateUI.Head/Package.swift", "apps/HelloWorld/Package.swift"] { try write("", to: marked) }
        try write(#"{ "schemaVersion": 1, "library": { "path": "." }, "projects": ["apps/Notes"] }"#, to: "stateui-workspace.json")
        try write(#"{"build":1,"identifier":"com.example.notes","schemaVersion":1,"version":"1.0.0"}"#, to: "apps/Notes/stateui.json")
        let service = ToolingService()
        let listed = try await service.discoverTests(for: .gtk, in: root)
        XCTAssertEqual(listed.suites.filter(\.onDevice).map(\.id), ["lib/StateUI/StateUI.GTK/Testing"])
        do {
            _ = try await service.testSuite("host:gtk", filter: nil, in: root, reporter: BuildReporter())
            XCTFail("host:gtk ran on the Mac")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidConfiguration)
            XCTAssertTrue(error.message.contains("runs on another machine"), error.message)
        }
    }

    /// A host suite this Mac runs without a device - the Web's, AppKit's - refuses a device named for it, naming the
    /// plan that takes the suite to another machine, rather than running here with the device gone unsaid.
    func testAHostSuiteTakingNoDeviceRefusesOne() async throws {
        for marked in ["lib/StateUI.Head/Package.swift", "apps/HelloWorld/Package.swift"] { try write("", to: marked) }
        try write(#"{ "schemaVersion": 1, "library": { "path": "." }, "projects": [] }"#, to: "stateui-workspace.json")
        let service = ToolingService()
        for suite in ["host:web", "host:appkit"] {
            do {
                _ = try await service.testSuite(suite, filter: nil, device: "Ubuntu", in: root, reporter: BuildReporter())
                XCTFail("\(suite) ran on the Mac")
            } catch let error as ToolingError {
                XCTAssertEqual(error.code, .invalidConfiguration)
                XCTAssertTrue(error.message.contains("takes no device"), error.message)
                XCTAssertTrue(error.message.contains("--plan native --suite \(suite) --device Ubuntu"), error.message)
            }
        }
    }

    /// On a Mac a GTK or WinUI conformance run goes to another machine, and one named by no guest or machine paired is
    /// refused before anything runs - alone and beside a host this machine runs, in the same words.
    func testAGuestsConformanceRunIsRefusedWithoutItsMachine() async throws {
        for marked in ["lib/StateUI.Head/Package.swift", "apps/HelloWorld/Package.swift"] { try write("", to: marked) }
        try write(#"{ "schemaVersion": 1, "library": { "path": "." }, "projects": [] }"#, to: "stateui-workspace.json")
        for host in [HostFamily.gtk, .winui] {
            for hosts in [[host], [.appkit, host]] {
                do {
                    _ = try await ToolingService().runConformance(hosts, selection: .all, record: true, devices: [], in: root, reporter: BuildReporter())
                    XCTFail("\(host)'s families ran on the Mac")
                } catch let error as ToolingError {
                    XCTAssertEqual(error.code, .invalidConfiguration)
                    XCTAssertTrue(error.message.contains("families run on another machine: name a guest or a machine paired"), error.message)
                }
            }
        }
    }
    #endif

    /// TWO SUITES FOUND AS ONE ID ARE REFUSED: a package found by its folder whose name another suite's id holds -
    /// a terminal would take the first, an editor the last.
    func testTwoSuitesFoundAsOneIDAreRefused() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("discover-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"repository":true,"suites":[{"id":"unit","runner":"swiftpm","package":"Desk"},{"id":"Desk","runner":"project","package":"Driver","product":"Probe"}]}"#
        try Data(json.utf8).write(to: root.appendingPathComponent(TestManifest.name))
        XCTAssertThrowsError(try TestManifest(root).discover(nil, elsewhere: false)) { error in
            XCTAssertEqual((error as? ToolingError)?.code, .invalidConfiguration)
        }
    }

    /// A PROJECT'S RUNNER TAKES NO DEVICE: one named for a project run here is refused before the runner is reached.
    func testAProjectsRunnerRefusesAnUnusedDevice() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("discover-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"suites":[{"id":"desk","runner":"project","package":"Missing","product":"Probe"}]}"#
        try Data(json.utf8).write(to: root.appendingPathComponent(TestManifest.name))
        do {
            _ = try await ToolingService().runTests(TestRunRequest(suite: "desk", host: nil, device: "Unused"), in: root, reporter: BuildReporter())
            XCTFail("a project run took an unused device")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidConfiguration)
            XCTAssertTrue(error.message.contains("Unused"), "refused by its device, before the runner: \(error.message)")
        }
    }

    /// ONLY A HOST'S SUITE RUNS ON A DEVICE: a manifest declaring one on a package or a project is refused.
    func testOnlyAHostsSuiteIsDeclaredOnADevice() throws {
        for runner in ["swiftpm", "project"] {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("discover-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: root) }
            let json = #"{"schemaVersion":1,"suites":[{"id":"desk","runner":"\#(runner)","package":".","product":"Probe","onDevice":true}]}"#
            try Data(json.utf8).write(to: root.appendingPathComponent(TestManifest.name))
            XCTAssertThrowsError(try TestManifest(root), runner) { error in
                XCTAssertEqual((error as? ToolingError)?.code, .invalidConfiguration)
            }
        }
    }
}
