// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class ResponseTests: XCTestCase {
    func testAnswersInOrderAndChecksContents() async throws {
        var script = TestResponses()
        script.confirm { XCTAssertEqual($0.title, "Keep?"); return false }
        script.chooseAction { XCTAssertEqual($0.choices, ["A", "B"]); return 1 }
        script.openFiles { _ in [TestResponses.file(named: "foo")] }
        script.saveFile { file in
            XCTAssertEqual(file.name, "note.txt")
            XCTAssertEqual(file.contents, [7])
            return nil
        }
        script.send { request in
            XCTAssertEqual(request.method, .post)
            XCTAssertEqual(request.body, [8])
            return HTTPResponse(status: 201)
        }
        let window = try await TestWindow(configuration: .init(responses: script)) { Services() }
        try await window.element("run").perform(.activate)
        try window.element("result").expect(TextElementContract.text, "B foo 201")
        try await window.close()
    }

    func testEvenACaughtMismatchFailsAndUnusedAnswersAreReported() async throws {
        var script = TestResponses()
        script.saveFile { _ in nil }
        let window = try await TestWindow(configuration: .init(responses: script)) { Services() }
        do { try await window.element("run").perform(.activate); XCTFail() }
        catch { XCTAssertTrue(String(describing: error).contains("confirm")) }
        do { try await window.close(); XCTFail() }
        catch { XCTAssertTrue(String(describing: error).contains("Unused")) }
    }
}

private struct Services: View {
    @Environment(\.window) private var window
    @Environment(\.application) private var app
    @State private var result = ""

    var body: some View {
        VStack {
            Button("Run", policy: .ignoreWhileRunning, action: run).accessibilityIdentifier("run")
            Text(result).accessibilityIdentifier("result")
        }
    }

    private func run() async throws {
        guard (try? await window.confirm("Keep?")) == false,
              let name = try await window.chooseAction("Name", among: ["A", "B"]),
              let file = try await window.openFiles().first,
              try await window.saveFile([7], name: "note.txt") == nil else { return }
        let response = try await app.send(HTTPRequest("https://example.test", method: .post, body: [8]))
        result = "\(name) \(file.name) \(response.status)"
    }
}
