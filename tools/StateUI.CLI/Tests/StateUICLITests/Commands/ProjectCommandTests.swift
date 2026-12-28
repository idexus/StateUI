// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUITooling
import StateUIToolingProtocol
import XCTest
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

final class ProjectCommandTests: XCTestCase {
    private static let repository = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func folder(_ files: [String]) throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("stateui-cli-tests-\(UUID().uuidString)").appendingPathComponent("Demo")
        for path in files {
            let file = folder.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try "".write(to: file, atomically: true, encoding: .utf8)
        }
        return folder
    }

    /// `--format json` writes the project in its envelope; words name the root, each application and its hosts.
    func testAProjectIsDescribedInJSONAndInWords() async throws {
        let (result, output, _) = try await Stateui.run(
            "project", "describe", "--project", Self.repository.path, "--format", "json")
        XCTAssertTrue(result.succeeded)
        let envelope = try ToolingJSON.decoder().decode(Envelope<Project>.self, from: Data(output.joined(separator: "\n").utf8))
        XCTAssertEqual(envelope.result.applications.map(\.id), ["apps/Aura", "apps/Gallery", "apps/HelloWorld", "apps/PackLight", "apps/Studio"])

        let (_, words, _) = try await Stateui.run("project", "describe", "--project", Self.repository.path)
        XCTAssertEqual(words.first, try FileURI.url(envelope.result.rootUri).path)
        XCTAssertTrue(words.contains { $0.split(separator: " ") == ["apps/Studio", "appkit", "uikit", "android", "winui", "gtk", "web"] })
    }

    /// No project is a refusal: status 2, and in JSON the error's envelope alone on standard output.
    func testNoProjectIsRefusedWithStatus2() async throws {
        let empty = try folder(["notes.txt"])
        let (result, output, _) = try await Stateui.run("project", "describe", "--project", empty.path, "--format", "jsonl")
        XCTAssertEqual(result.termination, .exited(2))
        let envelope = try ToolingJSON.decoder().decode(ErrorEnvelope.self, from: Data(output.joined().utf8))
        XCTAssertEqual(envelope.error.code, .projectNotFound)
    }

    #if !os(Windows)
    /// An interrupt stops the command's work - the program it ran and every program that started - and the tool
    /// ends with status 130: Ctrl+C, the tool asked to end (`kill`'s SIGTERM) and its terminal closed (SIGHUP) alike.
    func testAnInterruptStopsTheWorkAndEndsWith130() throws {
        for signal in [SIGINT, SIGTERM, SIGHUP] { try interrupting(by: signal) }
    }

    private func interrupting(by signal: Int32) throws {
        let project = try folder(["Package.swift", "Platforms/AppKit/Package.swift"])
        try ApplicationFile(identifier: "com.example.demo", version: "1.0.0", build: 1)
            .write(to: project.appendingPathComponent("stateui.json"))
        let file = project.deletingLastPathComponent().appendingPathComponent("descendant")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: Stateui.path)
        process.arguments = ["project", "describe", "--project", project.path]
        var environment = ProcessInfo.processInfo.environment
        environment["SWIFT_BIN"] = Stateui.probe
        environment["STATEUI_PROBE_FILE"] = file.path
        process.environment = environment
        process.standardError = FileHandle.nullDevice
        try process.run()

        let descendant = try Stateui.identifier(writtenTo: file)
        kill(process.processIdentifier, signal)
        let deadline = Date().addingTimeInterval(20)
        while process.isRunning, Date() < deadline { Thread.sleep(forTimeInterval: 0.05) }
        XCTAssertFalse(process.isRunning, "the tool did not end on signal \(signal)")
        XCTAssertEqual(process.terminationStatus, 130, "signal \(signal)")
        while Stateui.runs(descendant), Date() < deadline { Thread.sleep(forTimeInterval: 0.05) }
        let alive = Stateui.runs(descendant)
        if alive { kill(descendant, SIGKILL) }
        XCTAssertFalse(alive, "a program the work started outlived signal \(signal)")
    }
    #endif
}
