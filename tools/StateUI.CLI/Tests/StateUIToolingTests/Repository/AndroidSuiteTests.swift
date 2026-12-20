// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class AndroidSuiteTests: XCTestCase {
    /// Executable shell fixtures retain the interpreter and both provenance lines.
    func testAShellFixtureCarriesBothSPDXLines() throws {
        let root = RepositoryPlanTests.root.appendingPathComponent("tools/StateUI.CLI/Tests/Fixtures/Android")
        for path in ["platform-tools/adb", "build-tools/1/aapt2"] {
            let file = root.appendingPathComponent(path)
            #if !os(Windows)
            XCTAssertTrue(FileManager.default.isExecutableFile(atPath: file.path))
            #endif
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            XCTAssertEqual(lines.first, "#!/bin/sh")
            XCTAssertTrue(lines.dropFirst().starts(with: [
                "# SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors",
                "# SPDX-License-Identifier: Apache-2.0"
            ]), "missing SPDX lines in " + path)
        }
    }

    /// The registry scans complete Swift identifiers in both declarations.
    func testAnAndroidRegistryFindsUnlistedTests() {
        for (type, method) in [("Price$Tests", "testPrice$USD"), ("\u{200D}PriceTests", "test²\u{600}"),
                               ("Price\u{600}", "testPrice\u{200B}")] {
            let source = "final class \(type): XCTestCase { func \(method)() {} }"
            XCTAssertEqual(AndroidSuite.unlisted(in: source, runner: ""), [method, type])
            let listed = source + " (\"\(method)\", \(method))"
            XCTAssertEqual(AndroidSuite.unlisted(in: listed, runner: "testCase(\(type).allTests)"), [])
        }
    }

    #if os(macOS) || os(Linux)
    /// The device shell passes the selected method to instrumentation verbatim.
    @MainActor func testADeviceShellReceivesTheLiteralFilter() async throws {
        let root = RepositoryPlanTests.root
        let mock = root.appendingPathComponent("tools/StateUI.CLI/Tests/Fixtures/Android")
        let suite = AndroidSuite(plan: try HostTestPlan(root, .android), checkout: root,
                                 tools: ToolResolver(), permit: BuildPermit(),
                                 android: AndroidTools(environment: ["ANDROID_HOME": mock.path]),
                                 destinations: { [Destination(id: "offline", udid: "offline", name: "fixture",
                                                              kind: .device, version: "0", architecture: .arm64)] })
        for method in ["testPrice", "testPrice$USD"] {
            let result = try await suite.run(device: "offline", filter: TestFilter("PriceTests/" + method),
                                             buildOnly: false, architecture: nil, artifact: mock,
                                             environment: .inherited, reporter: BuildReporter(output: { _ in }))
            XCTAssertEqual(result.phases.first?.status.rawValue, "passed", method)
        }
    }
    #endif

    /// A test its file's `allTests` leaves out, and a case the runner does not name, would never run: both are found.
    func testWhatNoListNamesIsFound() {
        let source = """
            final class AndroidSliderTests: XCTestCase {
                static let allTests = [("testValue", testValue)]
                func testValue() {}
                func testForgotten() {}
            }
            final class AndroidLostTests: XCTestCase {}
            """
        let runner = "testCase(AndroidSliderTests.allTests),"
        XCTAssertEqual(AndroidSuite.unlisted(in: source, runner: runner), ["testForgotten", "AndroidLostTests"])
        XCTAssertEqual(AndroidSuite.unlisted(in: "func testOne() {} (\"testOne\", testOne)", runner: ""), [])
    }

    /// Two verdict files compare by their verdicts, whatever revision each stood at.
    func testVerdictsCompareWithoutTheirRevision() {
        XCTAssertEqual(AndroidSuite.verdicts("# revision 2.1\nButton.title ✅\n"), AndroidSuite.verdicts("# revision 3.1\nButton.title ✅\n"))
        XCTAssertNotEqual(AndroidSuite.verdicts("Button.title ✅"), AndroidSuite.verdicts("Button.title ❌"))
    }

    /// An emulator shows no system error dialog while its tests run - an "isn't responding" one would take the tests'
    /// window's focus, and the clipboard with it - and a phone's settings stay its owner's.
    func testAnEmulatorShowsNoErrorDialogAndAPhoneKeepsItsSettings() {
        XCTAssertEqual(AndroidSuite.settings(beforeTestsOn: "emulator-5554"), [["settings", "put", "global", "hide_error_dialogs", "1"]])
        XCTAssertEqual(AndroidSuite.settings(beforeTestsOn: "190a991d"), [])
    }

    /// THE REGISTRY IS THE FILE THE MANIFEST NAMES: one whose name only ends the same accounts for no class, and a
    /// registry missing is said, never read as listing nothing.
    func testTheRegistryIsTheFileTheManifestNamesWhole() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("registry-\(UUID().uuidString)")
        let support = root.appendingPathComponent("Support")
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("final class DeskTests: XCTestCase {}".utf8).write(to: root.appendingPathComponent("DeskTests.swift"))
        try Data("testCase(DeskTests.allTests)".utf8).write(to: root.appendingPathComponent("OldDeskRegistry.swift"))
        try Data().write(to: support.appendingPathComponent("DeskRegistry.swift"))
        XCTAssertEqual(try AndroidSuite.unlisted(in: root, registry: "DeskRegistry.swift"), ["DeskTests"], "the decoy lists it")
        try Data("testCase(DeskTests.allTests)".utf8).write(to: support.appendingPathComponent("DeskRegistry.swift"))
        try Data().write(to: root.appendingPathComponent("OldDeskRegistry.swift"))
        XCTAssertEqual(try AndroidSuite.unlisted(in: root, registry: "DeskRegistry.swift"), [], "the registry lists it")
        XCTAssertThrowsError(try AndroidSuite.unlisted(in: root, registry: "GoneRegistry.swift"))
    }

    /// A REGISTRY NAMED BY ITS PATH WINS: the file at the manifest's path is the registry beside a namesake nested
    /// elsewhere, and a bare name two files bear is refused rather than guessed.
    func testARegistryAtItsPathWinsOverANestedNamesake() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("registry-\(UUID().uuidString)")
        let other = root.appendingPathComponent("Archive")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("final class DeskTests: XCTestCase {}".utf8).write(to: root.appendingPathComponent("DeskTests.swift"))
        try Data("testCase(DeskTests.allTests)".utf8).write(to: other.appendingPathComponent("DeskRegistry.swift"))
        try Data().write(to: root.appendingPathComponent("DeskRegistry.swift"))
        XCTAssertEqual(try AndroidSuite.unlisted(in: root, registry: "DeskRegistry.swift"), ["DeskTests"], "the root registry lists nothing")
        try FileManager.default.removeItem(at: root.appendingPathComponent("DeskRegistry.swift"))
        let support = root.appendingPathComponent("Support")
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        try Data().write(to: support.appendingPathComponent("DeskRegistry.swift"))
        XCTAssertThrowsError(try AndroidSuite.unlisted(in: root, registry: "DeskRegistry.swift"), "two files bear the name")
    }
}
