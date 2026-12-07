// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUITooling
import StateUIToolingProtocol
import XCTest

/// The tool asking another stateui over the protocol an editor speaks - here this build's own `stateui serve --stdio`,
/// as a guest's is asked through `prlctl exec`.
final class ServedToolTests: XCTestCase {
    private static let repository = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func served(in folder: URL) -> ServedTool {
        ServedTool(executable: .path(Stateui.path), arguments: ["serve", "--stdio"], workspaceUri: FileURI.string(folder))
    }

    private func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("served-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    /// A served tool that ends before answering is said with what it last wrote to its standard error - a crash's own
    /// words, which the guest's tool otherwise takes with it.
    func testAServedToolThatEndsIsSaidWithItsLastWords() async throws {
        #if os(Windows)
        let dying = ServedTool(
            executable: .name("cmd.exe"), arguments: ["/c", "echo Fatal error: the guest broke 1>&2 & exit 1"], workspaceUri: "file:///C:/")
        #else
        let dying = ServedTool(
            executable: .path("/bin/sh"), arguments: ["-c", "echo 'Fatal error: the guest broke' >&2; exit 1"], workspaceUri: "file:///")
        #endif
        do {
            _ = try await dying.opening()
            XCTFail("a tool that ended answered")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .toolFailed)
            XCTAssertTrue(error.message.contains("Fatal error: the guest broke"), error.message)
        }
    }

    #if !os(Windows)
    /// A PROGRAM PARALLELS LOST BEFORE RUNNING IT IS STARTED AGAIN: `prlctl exec` then answers `PrlJob_GetResult` or
    /// `PrlJob_GetRetCode` and nothing ran, so the served tool is asked anew - lost twice here, the third answers -
    /// and one lost every time is said with those words once the asking ends, after five.
    func testAServedToolParallelsLostIsStartedAgain() async throws {
        let folder = try folder()
        func served(lostTimes: Int) throws -> (tool: ServedTool, asked: () -> String?) {
            let program = folder.appendingPathComponent("lost-\(lostTimes).sh")
            let count = program.appendingPathExtension("count")
            let script = """
                #!/bin/sh
                asked=$(cat '\(count.path)' 2>/dev/null || echo 0)
                echo $((asked + 1)) > '\(count.path)'
                if [ "$asked" -lt \(lostTimes) ]; then
                    echo 'PrlJob_GetRetCode: Invalid argument. An invalid argument was passed.' >&2
                    exit 0
                fi
                exec '\(Stateui.path)' "$@"
                """
            try script.write(to: program, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
            let tool = ServedTool(
                executable: .path(program.path), arguments: ["serve", "--stdio"], workspaceUri: FileURI.string(folder),
                askingAgainAfter: .milliseconds(10))
            return (tool, { (try? String(contentsOf: count, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) })
        }

        let twice = try served(lostTimes: 2)
        let info = try await twice.tool.query("server/info", .object([:])).decode(ServerInfo.self)
        XCTAssertEqual(info.server.name, "stateui")
        XCTAssertEqual(twice.asked(), "3", "lost twice, answered at the third asking")

        let always = try served(lostTimes: 100)
        do {
            _ = try await always.tool.opening()
            XCTFail("a tool lost every time answered")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .toolFailed)
            XCTAssertTrue(error.message.contains("PrlJob_GetRetCode"), error.message)
        }
        XCTAssertEqual(always.asked(), "5", "asked five times, no more")
    }
    #endif

    /// A query is answered with its result.
    func testAQueryIsAnswered() async throws {
        let info = try await served(in: try folder()).query("server/info", .object([:])).decode(ServerInfo.self)
        XCTAssertEqual(info.server.name, "stateui")
        XCTAssertEqual(info.server.version, Release.version)
    }

    /// A guest's own stateui is asked through `prlctl exec` as this build's is - where `STATEUI_TEST_GUEST` names a
    /// guest and `STATEUI_TEST_GUEST_STATEUI` the program in it; the answer is the guest's machine's.
    func testAGuestsToolIsAskedThroughParallels() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard let guest = environment["STATEUI_TEST_GUEST"], let program = environment["STATEUI_TEST_GUEST_STATEUI"] else {
            throw XCTSkip("STATEUI_TEST_GUEST names no guest")
        }
        let tool = ServedTool(
            executable: .name("prlctl"), arguments: ["exec", guest, "--current-user", program, "serve", "--stdio"],
            workspaceUri: "file:///")
        let info = try await tool.query("server/info", .object([:])).decode(ServerInfo.self)
        XCTAssertEqual(info.server.name, "stateui")
        XCTAssertNotEqual(info.machine.system, Machine.current.system)
    }

    /// An operation is followed to its end and answers its result; one refused throws the served tool's own error.
    func testAnOperationAnswersItsResultAndARefusalItsError() async throws {
        let parent = try folder()
        let asked = { (name: String) in
            try JSONValue(encoding: ApplicationRequest(
                name: name, parentUri: FileURI.string(parent), checkoutUri: FileURI.string(Self.repository)))
        }
        let made = try await served(in: parent).operation("project/create", try asked("Probe"), reporter: BuildReporter())
        XCTAssertTrue(FileManager.default.fileExists(atPath: parent.appendingPathComponent("Probe/stateui.json").path), "\(made)")
        do {
            _ = try await served(in: parent).operation("project/create", try asked("2App"), reporter: BuildReporter())
            XCTFail("an application named 2App was made")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidName)
        }
    }
}
