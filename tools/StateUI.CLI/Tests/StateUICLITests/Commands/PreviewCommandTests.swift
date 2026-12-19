// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import Synchronization
import StateUITooling
import StateUIToolingProtocol
import XCTest

final class PreviewCommandTests: XCTestCase {
    func testUnrelatedOrIncompatibleResultsFailBeforeExecutingAnyTest() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let scenario = #"{"id":"note","intent":"Save the note","initial":"Empty","suite":"Notes","test":"NoteTests/testSave"}"#
        let text = #"{"schemaVersion":1,"suites":[{"id":"Notes","runner":"swiftpm","package":"."}],"scenarios":[\#(scenario)]}"#
        try Data(text.utf8).write(to: folder.appendingPathComponent("stateui-tests.json"))
        let file = folder.appendingPathComponent("before.json")
        let previous = #"{"apiVersion":"\#(Release.newestAPIVersion)","result":{"schema":1,"mode":"start","freshState":true,"passed":true,"scenario":\#(scenario),"repeatArguments":[]}}"#
        for (contents, reason) in [("{}", "Incompatible"), (previous, "initial conditions")] {
            try Data(contents.utf8).write(to: file)
            let (result, _, errors) = try await Stateui.run(
                "preview", "--scenario", "note", "--project", folder.path, "--compare", file.path)
            XCTAssertFalse(result.succeeded)
            XCTAssertTrue(errors.joined().contains(reason), errors.joined())
        }
    }

    /// Runs `stateui preview` in `root`, its SwiftPM `swift`: its result and standard output.
    private func preview(_ arguments: [String], in root: URL, swift script: String) async throws -> (Bool, String) {
        let swift = root.appendingPathComponent("swift")
        try Data(script.utf8).write(to: swift)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let said = Mutex<[String]>([])
        let process = try await ProcessRunner().run(ProcessRequest(
            .path(Stateui.path), arguments: ["preview", "--project", root.path] + arguments,
            environment: .inherited.setting("SWIFT_BIN", to: swift.path), timeout: .seconds(30))
        ) { line in if line.stream == .standardOutput { said.withLock { $0.append(line.text) } } }
        return (process.succeeded, said.withLock { $0.joined(separator: "\n") })
    }

    /// A MISMATCH SPLITS AT ITS OWN `, got `: words a value holds never move a part of it to the other side.
    func testAMismatchKeepsEachValueWhole() async throws {
        #if os(macOS)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("preview-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"suites":[{"id":"desk","runner":"swiftpm","package":"."}],"scenarios":[{"id":"reply","intent":"See the reply","initial":"Empty","suite":"desk","test":"ReplyTests/testText"}]}"#
        try Data(json.utf8).write(to: root.appendingPathComponent("stateui-tests.json"))
        let (passed, output) = try await preview(["--scenario", "reply", "--format", "json"], in: root, swift: #"""
            #!/bin/sh
            case "$*" in
              *list*) echo 'M.ReplyTests/testText' ;;
              *) echo 'Reply.swift:12: error: Step 2, reply, Text.text expected Optional("Ada"), got Optional("sent, got reply")'
                 echo "Test Case '-[M.ReplyTests testText]' failed (0.01 seconds)."
                 exit 1 ;;
            esac
            """#)
        XCTAssertFalse(passed)
        let envelope = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(output.utf8)) as? [String: Any])
        let difference = try XCTUnwrap((envelope["result"] as? [String: Any])?["difference"] as? [String: Any])
        XCTAssertEqual(difference["step"] as? Int, 2)
        XCTAssertEqual(difference["expected"] as? String, #"Optional("Ada")"#)
        XCTAssertEqual(difference["actual"] as? String, #"Optional("sent, got reply")"#)
        #endif
    }

    /// A SCENARIO IS ONE TEST: a selector a project's runner answers with two - one passed, one skipped - is refused,
    /// never green by the one that ran.
    func testAScenarioAnsweredByTwoTestsIsRefused() async throws {
        #if os(macOS)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("preview-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"suites":[{"id":"desk","runner":"project","package":".","product":"Probe"}],"scenarios":[{"id":"save","intent":"Save the note","initial":"Empty","suite":"desk","test":"DeskTests/testSave"}]}"#
        try Data(json.utf8).write(to: root.appendingPathComponent("stateui-tests.json"))
        let (passed, output) = try await preview(["--scenario", "save"], in: root, swift: #"""
            #!/bin/sh
            read request
            case "$request" in
              *list*) echo '{"schemaVersion":1,"suite":"desk","tests":[{"id":"a","name":"First","selectors":["DeskTests/testSave"]},{"id":"b","name":"Second","selectors":["DeskTests/testSave"]}]}' ;;
              *) echo '{"schemaVersion":1,"suite":"desk","results":[{"id":"a","status":"passed"},{"id":"b","status":"skipped","reason":"offline"}]}' ;;
            esac
            """#)
        XCTAssertFalse(passed, output)
        #endif
    }

    /// A VIEW'S NAME HOLDING " expected " MOVES NO FIELD: the target runs to its member, past what its quotes hold.
    func testAViewsNameHoldingExpectedMovesNoField() async throws {
        #if os(macOS)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("preview-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"suites":[{"id":"desk","runner":"swiftpm","package":"."}],"scenarios":[{"id":"reply","intent":"See the reply","initial":"Empty","suite":"desk","test":"ReplyTests/testText"}]}"#
        try Data(json.utf8).write(to: root.appendingPathComponent("stateui-tests.json"))
        let (passed, output) = try await preview(["--scenario", "reply", "--format", "json"], in: root, swift: #"""
            #!/bin/sh
            case "$*" in
              *list*) echo 'M.ReplyTests/testText' ;;
              *) echo 'Reply.swift:12: error: Step 2, the view "next expected reply", Text.text expected Optional("Ada"), got Optional("sent, got reply")'
                 echo "Test Case '-[M.ReplyTests testText]' failed (0.01 seconds)."
                 exit 1 ;;
            esac
            """#)
        XCTAssertFalse(passed)
        let envelope = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(output.utf8)) as? [String: Any])
        let difference = try XCTUnwrap((envelope["result"] as? [String: Any])?["difference"] as? [String: Any])
        XCTAssertEqual(difference["target"] as? String, #"the view "next expected reply", Text.text"#)
        XCTAssertEqual(difference["expected"] as? String, #"Optional("Ada")"#)
        XCTAssertEqual(difference["actual"] as? String, #"Optional("sent, got reply")"#)
        #endif
    }

    /// A VIEW'S NAME HOLDING A QUOTE MOVES NO FIELD: the producer escapes it, so the target ends where the name does.
    func testAViewsNameHoldingAQuoteMovesNoField() async throws {
        #if os(macOS)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("preview-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"suites":[{"id":"desk","runner":"swiftpm","package":"."}],"scenarios":[{"id":"reply","intent":"See the reply","initial":"Empty","suite":"desk","test":"ReplyTests/testText"}]}"#
        try Data(json.utf8).write(to: root.appendingPathComponent("stateui-tests.json"))
        let (passed, output) = try await preview(["--scenario", "reply", "--format", "json"], in: root, swift: #"""
            #!/bin/sh
            case "$*" in
              *list*) echo 'M.ReplyTests/testText' ;;
              *) echo 'Reply.swift:12: error: Step 2, the view "next\", Button.text expected Optional(\"bogus\"), got \"reply", Text.text expected Optional("Ada"), got Optional("sent")'
                 echo "Test Case '-[M.ReplyTests testText]' failed (0.01 seconds)."
                 exit 1 ;;
            esac
            """#)
        XCTAssertFalse(passed)
        let envelope = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(output.utf8)) as? [String: Any])
        let difference = try XCTUnwrap((envelope["result"] as? [String: Any])?["difference"] as? [String: Any])
        XCTAssertEqual(difference["target"] as? String,
                       #"the view "next\", Button.text expected Optional(\"bogus\"), got \"reply", Text.text"#)
        XCTAssertEqual(difference["expected"] as? String, #"Optional("Ada")"#)
        XCTAssertEqual(difference["actual"] as? String, #"Optional("sent")"#)
        #endif
    }
}
