// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import Synchronization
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
    /// A host's suite is filtered to whole families, named alike on every host: the families by name, the
    /// conformance class where none are named, the host's declarations held with them where it writes any.
    func testAFilterTakesWholeFamilies() throws {
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .appkit).filter(nil), "AppKitConformanceTests,AppKitDeclarationExportTests")
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .android).filter(nil), "AndroidConformanceTests,AndroidDeclarationExportTests")
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .web).filter(nil), "WebConformanceTests")
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .winui).filter(["Button", "VisualElement"]),
                       "Button,VisualElement,WinUIDeclarationExportTests")
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .android).filter(["Slider", "Text"]), "Slider,Text,AndroidDeclarationExportTests")
        XCTAssertEqual(try HostTestPlan(RepositoryPlanTests.root, .web).filter(["Button"]), "Button")
    }

    /// WHAT A HOST DECLARES IS HELD BY EVERY RUN OF ITS FAMILIES, a few of them as all: a member that left a contract
    /// leaves the host's declaration in the run that proves the change, whichever families it takes.
    func testEveryRunOfFamiliesHoldsWhatItsHostDeclares() throws {
        for host in [HostFamily.appkit, .uikit, .android, .winui, .gtk] {
            for families in [nil, ["View"], ["Layout", "View"]] as [[String]?] {
                XCTAssertTrue(
                    try HostTestPlan(RepositoryPlanTests.root, host).filter(families).contains("\(host.folder)DeclarationExportTests"),
                    "\(host.folder) run of \(families?.joined(separator: ", ") ?? "every family")")
            }
        }
    }

    #if os(macOS)
    /// A checkout whose SwiftPM and reader of a revision are stood in for, keeping what SwiftPM was asked.
    private struct Stood {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("round-\(UUID().uuidString)")
        var swift: URL { root.appendingPathComponent("swift") }
        var asked: URL { root.appendingPathComponent("asked") }
        private var status: URL { root.appendingPathComponent("status") }

        init() throws {
            try FileManager.default.createDirectory(at: root.appendingPathComponent("bin"), withIntermediateDirectories: true)
            try RepositoryPlanTests.copyPlan(to: root)
            let programs = [
                // What it ran answers the family a round asks for, the host's declarations and the documents' check.
                swift: "echo \"$*\" >> '\(asked.path)'\ncase \"$*\" in *--show-bin-path*) echo '\(root.path)/bin' ;; test*)"
                    + " echo \"Test Case '-[T.AppKitConformanceTests testButton]' passed (0.01 seconds).\";"
                    + " echo \"Test Case '-[T.AppKitDeclarationExportTests testOne]' passed (0.01 seconds).\";"
                    + " echo \"Test Case '-[T.ControlDictionaryTests testOne]' passed (0.01 seconds).\"; echo 'Executed 3 tests, with 0 failures' ;; esac",
                root.appendingPathComponent("bin/stateui-conformance-metadata"): "cat \"\(status.path)-$4\"",
            ]
            for (program, script) in programs {
                try "#!/bin/sh\n\(script)\nexit 0\n".write(to: program, atomically: true, encoding: .utf8)
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
            }
        }

        /// Says `host`'s one family stands `state`.
        func families(_ state: String, of host: HostFamily = .appkit) throws {
            try #"{"host":"\#(host.rawValue)","families":[{"name":"Button","revision":"1.1","status":"\#(state)","files":[]}]}"#
                .write(to: URL(fileURLWithPath: "\(status.path)-\(host.rawValue)"), atomically: true, encoding: .utf8)
        }

        /// What SwiftPM was asked, a line a call; `forgetting` it afterwards.
        func lines(forgetting: Bool = false) -> [String] {
            let lines = ((try? String(contentsOf: asked, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
            if forgetting { try? FileManager.default.removeItem(at: asked) }
            return lines
        }

        func tests(forgetting: Bool = false) -> [String] { lines(forgetting: forgetting).filter { $0.hasPrefix("test ") } }
    }

    /// A ROUND THROUGH THE TOOL'S OWN STEPS, SwiftPM and the library's reader of a revision stood in for: the reader
    /// is built, the host's families run through its suite - no API record asked for - and the documents are held
    /// once; a family no contract declares is refused before any test runs; fresh families run nothing.
    func testARoundRunsItsFamiliesWithoutTheAPIRecordsThenHoldsTheDocuments() async throws {
        let stood = try Stood()
        let (root, asked, swift) = (stood.root, stood.asked, stood.swift)
        defer { try? FileManager.default.removeItem(at: root) }
        func families(_ state: String, of host: HostFamily = .appkit) throws { try stood.families(state, of: host) }
        func lines() throws -> [String] { stood.lines() }
        let permit = BuildPermit(folder: root.appendingPathComponent("state"))
        let phones = ["emulator-5554", "190a991d"].map { Destination(id: $0, udid: $0, name: $0, kind: .device, version: "15") }
        let rounds = ConformanceRun(checkout: root, environment: ["SWIFT_BIN": swift.path], permit: permit, destinations: { _ in phones })

        try families("stale")
        let ran = try await rounds.run([.appkit], selection: .changed, record: false, reporter: BuildReporter())
        XCTAssertEqual(ran.suite, "conformance:appkit")
        XCTAssertEqual(ran.phases, [SuiteResult.Phase(name: "host:appkit tests", passed: true), SuiteResult.Phase(name: "documents held", passed: true)])
        XCTAssertEqual(try lines().filter { $0.contains("--product stateui-conformance-metadata") }.count, 1)
        XCTAssertEqual(try lines().filter { $0.hasPrefix("test ") }, [
            "test --package-path \(root.path)/lib/StateUI/StateUI.AppKit --disable-swift-testing --filter (?u)\\.AppKitConformanceTests/|\\.AppKitDeclarationExportTests/",
            "test --package-path \(root.path) --disable-swift-testing --filter (?u)\\.ControlDictionaryTests/",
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

    /// HOSTS WORKED ON OTHER MACHINES RUN BESIDE THE OTHERS, the road to them stood in for: each on the machine named
    /// for it, its phases under its host, one that throws stopping none, the documents held once, here. A fresh one
    /// under `--changed` names no machine and is never reached. A round whose machine is not told, is no machine or
    /// is named for two hosts is refused before the reader is built; a stale one's under `--changed`, once the reader
    /// said so, before any test.
    func testHostsWorkedElsewhereRunBesideTheOthers() async throws {
        let stood = try Stood()
        defer { try? FileManager.default.removeItem(at: stood.root) }
        let reached = Mutex<[String]>([])
        let listings = Mutex(0)
        let elsewhere = ConformanceRun.Elsewhere(
            hosts: [.winui, .gtk],
            machines: {
                listings.withLock { $0 += 1 }
                return { host, named in
                    guard named == "Both" || named == (host == .gtk ? "Ubuntu" : "Windows 11") else {
                        throw ToolingError(.invalidConfiguration, "No guest named \(named) stands here.")
                    }
                }
            },
            run: { host, selection, record, machine, _ in
                reached.withLock { $0.append("\(host.rawValue) on \(machine), \(selection), recorded \(record)") }
                if host == .gtk { throw ToolingError(.toolFailed, "Ubuntu went away") }
                return [SuiteResult.Phase(name: "tests", passed: true)]
            })
        let permit = BuildPermit(folder: stood.root.appendingPathComponent("state"))
        let rounds = ConformanceRun(checkout: stood.root, environment: ["SWIFT_BIN": stood.swift.path], permit: permit)
        for host in [HostFamily.appkit, .winui, .gtk] { try stood.families("stale", of: host) }

        let ran = try await rounds.run(
            [.gtk, .appkit, .winui], selection: .all, record: false, devices: ["Ubuntu", "Windows 11"], elsewhere: elsewhere,
            reporter: BuildReporter())
        XCTAssertEqual(ran.suite, "conformance:appkit,winui,gtk")
        XCTAssertEqual(ran.phases.map(\.name), ["host:appkit tests", "host:winui tests", "host:gtk failed", "documents held"])
        XCTAssertEqual(ran.phases.map(\.status), [.passed, .passed, .failed, .passed])
        XCTAssertEqual(reached.withLock { $0 }.sorted(), ["gtk on Ubuntu, all, recorded false", "winui on Windows 11, all, recorded false"])
        XCTAssertEqual(listings.withLock { $0 }, 1, "the other machines listed once")
        XCTAssertEqual(stood.tests(forgetting: true).count, 2, "this machine's families, then the documents once")

        try stood.families("fresh", of: .gtk)
        reached.withLock { $0 = [] }
        listings.withLock { $0 = 0 }
        let fresh = try await rounds.run([.appkit, .gtk], selection: .changed, record: false, elsewhere: elsewhere, reporter: BuildReporter())
        XCTAssertEqual(fresh.phases.map(\.name), ["host:appkit tests", "host:gtk every family fresh", "documents held"])
        XCTAssertEqual(reached.withLock { $0 }, [], "a fresh host is never reached")
        XCTAssertEqual(listings.withLock { $0 }, 0, "no name given, no machine listed")

        try stood.families("stale", of: .gtk)
        _ = stood.lines(forgetting: true)
        let refusals: [(hosts: [HostFamily], selection: ConformanceSelection, devices: [String], word: String)] = [
            ([.appkit, .gtk], .all, [], "name a guest or a machine paired"),
            ([.appkit, .gtk], .families(["Button"]), [], "name a guest or a machine paired"),
            ([.gtk], .all, ["Fedora"], "No guest named Fedora"),
            ([.appkit, .gtk], .all, ["Fedora"], "takes Fedora"),
            ([.winui, .gtk], .all, ["Both"], "a machine runs one host's families at a time"),
            ([.appkit, .gtk], .changed, [], "name a guest or a machine paired"),
        ]
        for refusal in refusals {
            do {
                _ = try await rounds.run(
                    refusal.hosts, selection: refusal.selection, record: false, devices: refusal.devices, elsewhere: elsewhere,
                    reporter: BuildReporter())
                XCTFail("a round ran: \(refusal)")
            } catch let error as ToolingError {
                XCTAssertEqual(error.code, .invalidConfiguration)
                XCTAssertTrue(error.message.contains(refusal.word), "\(refusal.devices): \(error.message)")
            }
            let built = stood.lines().filter { $0.contains("--product stateui-conformance-metadata") }.count
            XCTAssertEqual(built, refusal.selection == .changed ? 1 : 0, "the reader says what is stale; nothing else needs it")
        }
        XCTAssertEqual(stood.tests(), [], "refused before any host started")
        XCTAssertEqual(reached.withLock { $0 }, [], "no machine reached")
        XCTAssertEqual(permit.holders, [], "everything let go")
    }

    /// A ROUND ASKED FOR THE FAMILIES ALONE holds no documents: the one asking keeps them.
    func testARoundAskedForTheFamiliesAloneHoldsNoDocuments() async throws {
        let stood = try Stood()
        defer { try? FileManager.default.removeItem(at: stood.root) }
        try stood.families("stale")
        let rounds = ConformanceRun(
            checkout: stood.root, environment: ["SWIFT_BIN": stood.swift.path], permit: BuildPermit(folder: stood.root.appendingPathComponent("state")))
        let ran = try await rounds.run([.appkit], selection: .all, record: false, documents: false, reporter: BuildReporter())
        XCTAssertEqual(ran.phases, [SuiteResult.Phase(name: "host:appkit tests", passed: true)])
        XCTAssertEqual(stood.tests(), ["test --package-path \(stood.root.path)/lib/StateUI/StateUI.AppKit --disable-swift-testing --filter (?u)\\.AppKitConformanceTests/|\\.AppKitDeclarationExportTests/"])
    }
    #endif

    /// A verdict file taken off a device is of its family, a part's too.
    func testAVerdictFileIsOfItsFamily() {
        XCTAssertEqual(AndroidSuite.family(of: "Button.txt"), "Button")
        XCTAssertEqual(AndroidSuite.family(of: "VisualElement-12.txt"), "VisualElement")
        XCTAssertEqual(AndroidSuite.family(of: "Date-Picker.txt"), "Date-Picker")
    }
}
