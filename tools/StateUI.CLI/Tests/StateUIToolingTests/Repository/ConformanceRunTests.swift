// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class TestRunTests: XCTestCase {
    /// A run counts where XCTest or Swift Testing says a test ran, or a parallel run says it tests one; a run of none
    /// does not.
    func testARunOfNoneIsNoRun() {
        XCTAssertTrue(TestRun.ranAny(["\t Executed 0 tests, with 0 failures", "\t Executed 2 tests, with 0 failures (0 unexpected)"]))
        XCTAssertTrue(TestRun.ranAny(["✔ Test run with 3 tests in 1 suite passed after 0.002 seconds."]))
        XCTAssertFalse(TestRun.ranAny(["\t Executed 0 tests, with 0 failures", "✔ Test run with 0 tests in 0 suites passed after 0.001 seconds."]))
        XCTAssertTrue(TestRun.ranAny(["[1/3] Testing StateUIWinUITests.WinUIConformanceTests/testButton"]))
        XCTAssertFalse(TestRun.ranAny(["\t Executed 0 tests, with 0 failures (0 unexpected) in 0.000 (0.000) seconds"]))
        XCTAssertFalse(TestRun.ranAny(["Build complete!"]))
    }
}

final class ConformanceRunTests: XCTestCase {
    /// A host's suite is filtered to whole families: SwiftPM's expression takes each family's test and its parts
    /// alone, the UIKit and Android test applications each family's name, the Web suite the families by name.
    func testAFilterTakesWholeFamilies() {
        XCTAssertEqual(ConformanceRun.filter(for: .appkit, families: nil), "AppKitConformanceTests|AppKitDeclarationExportTests")
        XCTAssertEqual(ConformanceRun.filter(for: .android, families: nil), "AndroidConformanceTests,AndroidDeclarationExportTests")
        XCTAssertEqual(ConformanceRun.filter(for: .web, families: nil), "WebConformanceTests")
        XCTAssertEqual(ConformanceRun.filter(for: .winui, families: ["Button", "VisualElement"]),
                       "WinUIConformanceTests/test(Button|VisualElement)[0-9]*$|WinUIDeclarationExportTests")
        XCTAssertEqual(ConformanceRun.filter(for: .android, families: ["Slider", "Text"]),
                       "AndroidConformanceTests.testSlider,AndroidConformanceTests.testText,AndroidDeclarationExportTests")
        XCTAssertEqual(ConformanceRun.filter(for: .web, families: ["Button"]), "Button")
    }

    /// WHAT A HOST DECLARES IS HELD BY EVERY RUN OF ITS FAMILIES, a few of them as all: a member that left a contract
    /// leaves the host's declaration in the run that proves the change, whichever families it takes.
    func testEveryRunOfFamiliesHoldsWhatItsHostDeclares() {
        for host in [HostFamily.appkit, .uikit, .android, .winui, .gtk] {
            for families in [nil, ["View"], ["MotionLayout", "View"]] as [[String]?] {
                XCTAssertTrue(
                    ConformanceRun.filter(for: host, families: families).contains("\(host.folder)DeclarationExportTests"),
                    "\(host.folder) run of \(families?.joined(separator: ", ") ?? "every family")")
            }
        }
    }

    #if os(macOS)
    /// A ROUND THROUGH THE TOOL'S OWN STEPS, SwiftPM and the library's reader of a revision stood in for: the reader
    /// is built, the host's families run through its suite - no API record asked for - and the documents are held
    /// once; a family no contract declares is refused before any test runs; fresh families run nothing.
    func testARoundRunsItsFamiliesWithoutTheAPIRecordsThenHoldsTheDocuments() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("round-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root.appendingPathComponent("bin"), withIntermediateDirectories: true)
        let (asked, swift, status) = (root.appendingPathComponent("asked"), root.appendingPathComponent("swift"), root.appendingPathComponent("status"))
        let programs = [
            swift: "echo \"$*\" >> '\(asked.path)'\ncase \"$*\" in *--show-bin-path*) echo '\(root.path)/bin' ;; test*) echo 'Executed 1 test, with 0 failures' ;; esac",
            root.appendingPathComponent("bin/stateui-conformance-metadata"): "cat \"\(status.path)-$4\"",
        ]
        for (program, script) in programs {
            try "#!/bin/sh\n\(script)\nexit 0\n".write(to: program, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        }
        func families(_ state: String, of host: HostFamily = .appkit) throws {
            try #"{"host":"\#(host.rawValue)","families":[{"name":"Button","revision":"1.1","status":"\#(state)","files":[]}]}"#
                .write(to: URL(fileURLWithPath: "\(status.path)-\(host.rawValue)"), atomically: true, encoding: .utf8)
        }
        func lines() throws -> [String] { try String(contentsOf: asked, encoding: .utf8).split(separator: "\n").map(String.init) }
        let permit = BuildPermit(folder: root.appendingPathComponent("state"))
        let phones = ["emulator-5554", "190a991d"].map { Destination(id: $0, udid: $0, name: $0, kind: .device, version: "15") }
        let rounds = ConformanceRun(checkout: root, environment: ["SWIFT_BIN": swift.path], permit: permit, destinations: { _ in phones })

        try families("stale")
        let ran = try await rounds.run([.appkit], selection: .changed, record: false, reporter: BuildReporter())
        XCTAssertEqual(ran.suite, "conformance:appkit")
        XCTAssertEqual(ran.phases, [SuiteResult.Phase(name: "host:appkit tests", passed: true), SuiteResult.Phase(name: "documents held", passed: true)])
        XCTAssertEqual(try lines().filter { $0.contains("--product stateui-conformance-metadata") }.count, 1)
        XCTAssertEqual(try lines().filter { $0.hasPrefix("test ") }, [
            "test --package-path \(root.path)/lib/StateUI/StateUI.AppKit --filter AppKitConformanceTests|AppKitDeclarationExportTests",
            "test --package-path \(root.path) --filter ControlDictionaryTests",
        ], "the suite's families, then the documents: no API record")

        try FileManager.default.removeItem(at: asked)
        do {
            _ = try await rounds.run([.appkit], selection: .families(["Buton"]), record: false, reporter: BuildReporter())
            XCTFail("a family no contract declares ran")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidConfiguration)
        }
        XCTAssertEqual(try lines().filter { $0.hasPrefix("test ") }, [], "refused before any test")

        try families("fresh")
        let fresh = try await rounds.run([.appkit], selection: .changed, record: true, reporter: BuildReporter())
        XCTAssertEqual(fresh.phases, [SuiteResult.Phase(name: "host:appkit every family fresh", passed: true)])
        XCTAssertEqual(try lines().filter { $0.hasPrefix("test ") }, [], "nothing run, nothing rendered")

        // A HOST WITH NOTHING TO RUN NEEDS NO DEVICE; one that runs and cannot choose its own stops the round before
        // any host starts, and so does a device no host of the round takes.
        try families("stale")
        try families("fresh", of: .android)
        let beside = try await rounds.run([.android, .appkit], selection: .changed, record: false, reporter: BuildReporter())
        XCTAssertEqual(beside.suite, "conformance:appkit,android")
        XCTAssertEqual(beside.phases.map(\.name), ["host:appkit tests", "host:android every family fresh", "documents held"])
        try FileManager.default.removeItem(at: asked)
        try families("stale", of: .android)
        for devices in [[], ["Pixel 9"]] {
            do {
                _ = try await rounds.run([.appkit, .android], selection: .changed, record: false, devices: devices, reporter: BuildReporter())
                XCTFail("a round whose Android device is not told ran")
            } catch let error as ToolingError {
                XCTAssertEqual(error.code, .invalidConfiguration)
                XCTAssertTrue(error.message.contains(devices.isEmpty ? "Several Android devices" : "takes Pixel 9"), error.message)
            }
        }
        XCTAssertEqual(try lines().filter { $0.hasPrefix("test ") }, [], "refused before any host started")
        XCTAssertEqual(permit.holders, [], "everything let go")
    }
    #endif

    /// A verdict file taken off a device is of its family, a part's too.
    func testAVerdictFileIsOfItsFamily() {
        XCTAssertEqual(AndroidSuite.family(of: "Button.txt"), "Button")
        XCTAssertEqual(AndroidSuite.family(of: "VisualElement-12.txt"), "VisualElement")
        XCTAssertEqual(AndroidSuite.family(of: "Date-Picker.txt"), "Date-Picker")
    }
}
