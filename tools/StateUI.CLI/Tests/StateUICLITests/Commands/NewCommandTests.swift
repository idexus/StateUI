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

final class NewCommandTests: XCTestCase {
    private static let repository = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("stateui-cli-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// The path from folder `from` to `to`, as a workspace file writes it.
    private func relativePath(from: URL, to: URL) throws -> String {
        let source = real(from).pathComponents, target = real(to).pathComponents
        var shared = 0
        while shared < min(source.count, target.count), source[shared] == target[shared] { shared += 1 }
        guard shared > 0 else { throw XCTSkip("the folders share no root") }
        return (Array(repeating: "..", count: source.count - shared) + target[shared...]).joined(separator: "/")
    }

    /// The real path of `url`: `/private` kept, as SwiftPM and the tool keep it.
    private func real(_ url: URL) -> URL {
        #if os(Windows)
        return url.resolvingSymlinksInPath()
        #else
        guard let resolved = realpath(url.path, nil) else { return url }
        defer { free(resolved) }
        return URL(fileURLWithPath: String(cString: resolved))
        #endif
    }

    private func run(_ arguments: [String], in directory: URL) async throws -> (ProcessResult, [String]) {
        let output = Gathered()
        let request = ProcessRequest(.path(Stateui.path), arguments: arguments, workingDirectory: directory.path, timeout: .seconds(300))
        return (try await ProcessRunner().run(request, output: output.add), output.lines(of: .standardOutput))
    }

    func testComponentNameMustWorkInAnImportBeforeCreatingFiles() async throws {
        let parent = try folder()
        let options = ["--kind", "component", "--checkout", Self.repository.path, "--format", "json"]
        for name in ["class", "return", "Self"] {
            let (result, output) = try await run(["new", name] + options, in: parent)
            XCTAssertEqual(result.termination, .exited(2), name)
            XCTAssertFalse(FileManager.default.fileExists(atPath: parent.appendingPathComponent(name).path), name)
            guard !result.succeeded else { continue }
            let error = try ToolingJSON.decoder().decode(ErrorEnvelope.self, from: Data(output.joined().utf8)).error
            XCTAssertEqual(error.code, .invalidName)
            XCTAssertTrue(error.message.contains(name), error.message)
        }
        for name in ["Class", "actor"] {
            let (result, output) = try await run(["new", name] + options, in: parent)
            XCTAssertTrue(result.succeeded, output.joined())
        }
    }

    func testComponentUsesTheWorkspaceLibraryAndKeepsApplicationsSeparate() async throws {
        let parent = try folder()
        let library = WorkspaceFile.LibraryReference(path: try relativePath(from: parent, to: Self.repository))
        let workspace = parent.appendingPathComponent("stateui-workspace.json")
        try WorkspaceFile(library: library, projects: []).write(to: workspace)
        let before = try Data(contentsOf: workspace)
        let args = ["new", "TrailKit", "--kind", "component"]
        let (made, output) = try await run(args, in: parent)
        XCTAssertTrue(made.succeeded, output.joined())
        let kit = parent.appendingPathComponent("TrailKit")
        let manifest = try String(contentsOf: kit.appendingPathComponent("Package.swift"), encoding: .utf8)
        XCTAssertTrue(manifest.contains("TrailKitTests"))
        let testing = try XCTUnwrap(manifest.firstMatch(of: /\.package\(name: "StateUITesting", path: "([^"]+)"\)/))
        let dependency = URL(fileURLWithPath: String(testing.output.1), isDirectory: true,
                             relativeTo: URL(fileURLWithPath: kit.path, isDirectory: true))
        let expected = Self.repository.appendingPathComponent("lib/StateUI/StateUI.Testing/Package.swift")
        XCTAssertTrue(FileManager.default.contentsEqual(atPath: dependency.appendingPathComponent("Package.swift").path,
                                                       andPath: expected.path), manifest)
        XCTAssertEqual(try Data(contentsOf: workspace), before)
        for file in ["Sources/TrailKit/Views/Caption.swift", "Tests/TrailKitTests/CaptionTests.swift", "README.md"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: kit.appendingPathComponent(file).path))
        }
        for invalid in [args, ["new", "My-App", "--kind", "component"],
                        ["new", "Kit", "--kind", "component", "--platforms", "web"],
                        ["new", "Kit", "--kind", "component", "--no-authoring"]] {
            let (result, _) = try await run(invalid, in: parent)
            XCTAssertFalse(result.succeeded)
        }
    }

    func testAnApplicationAndAWorkspaceCanStartWithoutAuthoring() async throws {
        let parent = try folder()
        defer { try? FileManager.default.removeItem(at: parent) }
        for (name, command) in [("Notes", ["new", "Notes"]),
                                ("Desk", ["workspace", "create", "Desk", "--application", "Tasks"])] {
            let (result, _, errors) = try await Stateui.run(command + [
                "--no-authoring", "--directory", parent.path, "--checkout", Self.repository.path
            ])
            XCTAssertTrue(result.succeeded, errors.joined())
            guard result.succeeded else { continue }
            let file = parent.appendingPathComponent("\(name)/AGENTS.md")
            let text = try String(contentsOf: file, encoding: .utf8)
            XCTAssertTrue(text.contains("<!-- stateui:begin -->") && text.contains("<!-- stateui:end -->"))
            XCTAssertTrue(text.contains("<!-- stateui:authoring=off -->"))
            XCTAssertTrue(text.contains("This project uses its own workflow."))
            XCTAssertFalse(text.contains("docs/authoring/README.md"))
            XCTAssertFalse(text.contains("As the project grows"))
            for fact in ["`stateui project describe`", "`stateui explain <Type>.<member>`", "`stateui test run --suite <id>`"] {
                XCTAssertTrue(text.contains(fact), "a project with its own workflow still learns of \(fact)")
            }
            XCTAssertFalse(text.contains("## StateUI"), "it names no version, so a change of library renews nothing in it")
            XCTAssertFalse(text.contains("Do not change StateUI"), "a rule of the guide is no fact of the library")
            XCTAssertTrue(text.contains("where there is one, a checked example"), "not every name has an example")
            let page = try String(
                contentsOf: Self.repository.appendingPathComponent("docs/authoring/choosing-your-own-workflow.md"),
                encoding: .utf8)
            XCTAssertTrue(page.contains(text.trimmingCharacters(in: .newlines)), "the handbook shows the section the tool writes")
        }
    }

    /// `new` makes the application - standing in no workspace, with a `.gitignore` keeping the tool's `.stateui/` out
    /// of git - answers with the project it stands as, and refuses a name or a folder taken.
    func testNewMakesAnApplicationAndRefusesWhatCannotBe() async throws {
        let parent = try folder()
        let base = ["--directory", parent.path, "--checkout", Self.repository.path, "--format", "json"]
        let (result, output) = try await run(["new", "Notes"] + base, in: parent)
        XCTAssertTrue(result.succeeded)
        let creation = try ToolingJSON.decoder().decode(Envelope<ProjectCreation>.self, from: Data(output.joined(separator: "\n").utf8))
        XCTAssertEqual(creation.result.project.applications.map(\.name), ["Notes"])
        let ignored = try String(contentsOf: parent.appendingPathComponent("Notes/.gitignore"), encoding: .utf8)
        XCTAssertTrue(ignored.contains(".stateui/\n"), ignored)

        let (taken, _) = try await run(["new", "Notes"] + base, in: parent)
        XCTAssertEqual(taken.termination, .exited(5))
        let (bad, _) = try await run(["new", "My-App"] + base, in: parent)
        XCTAssertEqual(bad.termination, .exited(2))
    }

    /// In a workspace, `new` makes the application in the working directory from the workspace's library, and lists
    /// it in the workspace's file.
    func testNewInAWorkspaceListsTheApplication() async throws {
        let workspace = try folder()
        let library = WorkspaceFile.LibraryReference(path: try relativePath(from: workspace, to: Self.repository))
        try WorkspaceFile(library: library, projects: [])
            .write(to: workspace.appendingPathComponent("stateui-workspace.json"))
        let clients = workspace.appendingPathComponent("clients")
        try FileManager.default.createDirectory(at: clients, withIntermediateDirectories: true)
        let (result, _) = try await run(["new", "Notes"], in: clients)
        XCTAssertTrue(result.succeeded)

        XCTAssertTrue(FileManager.default.fileExists(atPath: clients.appendingPathComponent("Notes/Package.swift").path))
        let file = try String(contentsOf: workspace.appendingPathComponent("stateui-workspace.json"), encoding: .utf8)
        XCTAssertTrue(file.contains("\"clients/Notes\""), file)
        XCTAssertFalse(FileManager.default.fileExists(atPath: clients.appendingPathComponent("Notes/.gitignore").path))
    }
}
