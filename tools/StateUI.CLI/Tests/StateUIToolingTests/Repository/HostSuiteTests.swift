// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if !os(Windows)
import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// A host's suite with a stand-in for SwiftPM that writes what it was asked, and refuses the API record of the
/// facade.
final class HostSuiteTests: XCTestCase {
    /// The suite's tests, then each API record, are phases of their own; one differing fails the suite alone; what
    /// would record anything never reaches it; and what the suite held is let go.
    func testEachPhaseStandsApartAndNothingIsRecorded() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("suite-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try RepositoryPlanTests.copyPlan(to: root)
        let asked = root.appendingPathComponent("asked")
        let swift = root.appendingPathComponent("swift")
        let script = """
            #!/bin/sh
            echo "$* update=${STATEUI_UPDATE_EXPORTS:-none} module=${STATEUI_API_MODULE:-none}" >> '\(asked.path)'
            case "$*" in
              *--show-bin-path*) echo '\(root.path)/bin' ;;
              test*) echo "Test Case '-[StateUITests.APISurfaceTests testTheModuleAHostsScriptNamesIsItsRecord]' passed (0.01 seconds)."
                     echo 'Executed 1 test, with 0 failures' ;;
            esac
            [ "$STATEUI_API_MODULE" = StateUIAppKit ] && exit 1
            exit 0
            """
        try script.write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let permit = BuildPermit(folder: root.appendingPathComponent("state"))
        setenv("STATEUI_UPDATE_EXPORTS", "1", 1)
        defer { unsetenv("STATEUI_UPDATE_EXPORTS") }

        let result = try await HostSuite(checkout: root, environment: ["SWIFT_BIN": swift.path], permit: permit).run(.appkit)

        XCTAssertEqual(result.phases.map(\.name), ["tests", "api StateUIAppKit", "api StateUITesting"])
        XCTAssertEqual(result.phases.map(\.status), [.passed, .failed, .passed])
        XCTAssertFalse(result.passed)
        let lines = try String(contentsOf: asked, encoding: .utf8).split(separator: "\n")
        XCTAssertTrue(lines.allSatisfy { $0.contains("update=none") }, lines.joined(separator: "\n"))
        XCTAssertTrue(lines.first?.hasPrefix("test --package-path \(root.path)/lib/StateUI/StateUI.AppKit") == true)
        XCTAssertEqual(permit.holders, [], "everything let go")
    }

    /// A CONFORMANCE ROUND'S RUN OF THE SUITE LEAVES THE API RECORDS OUT: its families prove no module's API, so
    /// the suite answers its tests alone and asks the root package nothing.
    func testARunLeavingTheAPIRecordsOutAsksTheRootPackageNothing() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("suite-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try RepositoryPlanTests.copyPlan(to: root)
        let (asked, swift) = (root.appendingPathComponent("asked"), root.appendingPathComponent("swift"))
        let script = """
            #!/bin/sh
            echo "$*" >> '\(asked.path)'
            case "$*" in
              *--show-bin-path*) echo '\(root.path)/bin' ;;
              test*) echo "Test Case '-[StateUIAppKitTests.AppKitConformanceTests testButton]' passed (0.01 seconds)."
                     echo 'Executed 1 test, with 0 failures' ;;
            esac
            exit 0
            """
        try script.write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let permit = BuildPermit(folder: root.appendingPathComponent("state"))

        let result = try await HostSuite(checkout: root, environment: ["SWIFT_BIN": swift.path], permit: permit)
            .run(.appkit, filter: "AppKitConformanceTests", api: .leftOut)

        XCTAssertEqual(result.phases, [SuiteResult.Phase(name: "tests", passed: true)])
        let lines = try String(contentsOf: asked, encoding: .utf8).split(separator: "\n").map(String.init)
        XCTAssertEqual(lines, ["test --package-path \(root.path)/lib/StateUI/StateUI.AppKit --disable-swift-testing --filter (?u)\\.AppKitConformanceTests/"])
        XCTAssertEqual(permit.holders, [], "everything let go")

        // The suite's own run holds them, filtered or whole: only a round leaves them out.
        let filtered = try await HostSuite(checkout: root, environment: ["SWIFT_BIN": swift.path], permit: permit)
            .run(.appkit, filter: "AppKitConformanceTests")
        XCTAssertEqual(filtered.phases.map(\.name), ["tests", "api StateUIAppKit", "api StateUITesting"])
    }

    /// A host's suite holds the scratch folder it builds in, and no other: while AppKit's runs, its package's folder
    /// is held in its name and another host's is free, so the two run side by side.
    func testASuiteHoldsItsOwnScratchFolderAlone() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("suite-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try RepositoryPlanTests.copyPlan(to: root)
        defer { try? FileManager.default.removeItem(at: root) }
        let (swift, running) = (root.appendingPathComponent("swift"), root.appendingPathComponent("running"))
        let script = """
            #!/bin/sh
            case "$*" in *--show-bin-path*) echo '\(root.path)/bin' ;; test*) : > '\(running.path)'; sleep 1; echo 'Executed 1 test, with 0 failures' ;; esac
            exit 0
            """
        try script.write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let permit = BuildPermit(folder: root.appendingPathComponent("state"))
        let appKit = BuildResource.folder(root.appendingPathComponent("lib/StateUI/StateUI.AppKit/.build"))
        let web = BuildResource.folder(root.appendingPathComponent("lib/StateUI/StateUI.Web/Testing/.build/web"))

        let suite = Task { try await HostSuite(checkout: root, environment: ["SWIFT_BIN": swift.path], permit: permit).run(.appkit) }
        while !FileManager.default.fileExists(atPath: running.path) { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(permit.holder(of: appKit)?.hasPrefix("the AppKit host's suite") == true, "\(permit.holders)")
        XCTAssertNil(try permit.take(appKit, for: "another AppKit suite"), "the same folder waits")
        let other = try XCTUnwrap(try permit.take(web, for: "the Web host's suite"), "another host's folder is free")
        other.release()
        _ = try await suite.value
        XCTAssertEqual(permit.holders, [], "everything let go")
    }

    /// The UIKit suite runs on a simulator: a device named is refused before anything is built, and nothing is held.
    func testTheUIKitSuiteRefusesADevice() async throws {
        #if os(macOS)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("suite-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let permit = BuildPermit(folder: root.appendingPathComponent("state"))
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try RepositoryPlanTests.copyPlan(to: root)
        let pad = Destination(id: "PAD", udid: "U-PAD", name: "Pad", kind: .device, version: "27.0")
        do {
            _ = try await HostSuite(checkout: root, permit: permit, destinations: { _ in [pad] }).run(.uikit, device: "Pad")
            XCTFail("a device ran the suite")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidConfiguration)
            XCTAssertTrue(error.message.contains("runs on a simulator"), error.message)
        }
        XCTAssertEqual(permit.holders, [], "everything let go")
        #endif
    }

    #if os(macOS)
    /// The tests' phase is the test application's last word: no failure passes, a failure or no word at all fails.
    func testTheUIKitSuitesTestsAreItsLastWord() {
        let passed = UIKitSuite.Summary()
        passed.read("[1/2] ButtonTests.testTitle passed")
        XCTAssertFalse(passed.passed)
        passed.read("Executed 314 tests, with 0 failures (0 unexpected) in 81.2 (81.3) seconds\r")
        XCTAssertTrue(passed.passed)
        let failed = UIKitSuite.Summary()
        failed.read("Executed 314 tests, with 2 failures (0 unexpected)")
        XCTAssertFalse(failed.passed)
        let none = UIKitSuite.Summary()
        none.read("Executed 0 tests, with 0 failures")
        XCTAssertTrue(none.passed && none.ranNone)
        XCTAssertFalse(passed.ranNone)
    }
    #endif

    /// EVERY NAME MUST MATCH: a name no test answers fails the run beside one that does - a class gone, or written
    /// wrong, never passes unseen.
    func testANameNoTestAnswersFailsBesideOneThatDoes() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("suite-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try RepositoryPlanTests.copyPlan(to: root)
        let swift = root.appendingPathComponent("swift")
        let script = """
            #!/bin/sh
            echo "Test Case '-[StateUIAppKitTests.AppKitColorTests testRed]' passed (0.01 seconds)."
            echo 'Executed 1 test, with 0 failures'
            """
        try script.write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let suite = HostSuite(checkout: root, environment: ["SWIFT_BIN": swift.path], permit: BuildPermit(folder: root.appendingPathComponent("state")))

        let control = try await suite.run(.appkit, filter: "AppKitColorTests", api: .leftOut)
        XCTAssertTrue(control.passed, "the name the run answers")
        let ran = try await suite.run(.appkit, filter: "AppKitColorTests,AbsentTests", api: .leftOut)
        XCTAssertFalse(ran.passed, "AbsentTests matched nothing")
    }
}
#endif
