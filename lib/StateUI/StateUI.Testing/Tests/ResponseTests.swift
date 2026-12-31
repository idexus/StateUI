// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class ResponseTests: XCTestCase {
    func testFilesReadPrefixesAndShareFailureReachesTheCaller() async throws {
        struct Refused: Error {}
        var replies = TestResponses()
        let file = replies.file(named: "note", contents: [1, 2, 3])
        replies.openFiles { _ in [file] }
        replies.share { request in
            XCTAssertEqual(request.address, "https://example.com")
            XCTAssertNil(request.text)
            throw Refused()
        }
        var reads: [[UInt8]] = []
        var refused = false
        let window = try await TestWindow(configuration: .init(responses: replies)) {
            ReadAndShare(onRead: { reads.append($0) }, refused: { refused = true })
        }
        try await window.element("read").perform(.activate)
        XCTAssertEqual(reads, [[], [1, 2], [1, 2, 3]])
        XCTAssertTrue(refused)
        try await window.close()
    }

    func testRemovingTheOwnerCancelsAPendingAnswer() async throws {
        var script = TestResponses()
        var waiting: CheckedContinuation<Bool, Never>?
        script.confirm { _ in await withCheckedContinuation { waiting = $0 } }
        let visible = State(wrappedValue: true)
        let saved = State(wrappedValue: false)
        let window = try await TestWindow(configuration: .init(responses: script)) {
            VStack {
                if visible.wrappedValue { LateSave(saved: saved.projectedValue) }
                Text("Here")
            }
        }
        try window.element("save").send(.activate)
        for _ in 0..<20 {
            guard waiting == nil else { break }
            try await window.flush()
        }
        let response = try XCTUnwrap(waiting)
        visible.wrappedValue = false
        try await window.flush()
        XCTAssertEqual(try window.count("save"), 0)
        response.resume(returning: true)
        try await window.flush()
        XCTAssertFalse(saved.wrappedValue)
        try await window.close()
    }

    func testAMissingReplyFailsEvenIfThePageUsesTryOptional() async throws {
        let window = try await TestWindow(configuration: .init(responses: TestResponses())) { Services() }
        do { try await window.element("run").perform(.activate); XCTFail() }
        catch { XCTAssertTrue(String(describing: error).contains("confirm")) }
        try await window.close()
    }

    func testASimulatedFailureReachesThePage() async throws {
        struct Offline: Error {}
        var replies = TestResponses()
        replies.confirm { _ in throw Offline() }
        let window = try await TestWindow(configuration: .init(responses: replies)) { Services() }
        try await window.element("run").perform(.activate)
        try window.element("result").expect(TextElementContract.text, "")
        try await window.close()
    }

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

    /// A mismatch of the script and a handler's error in the same act fail it once, saying both: the error is not
    /// left for a check nobody makes.
    func testAMismatchAndAHandlersErrorFailTheActTogether() async throws {
        let window = try await TestWindow(configuration: .init(responses: TestResponses())) { FailingAfterAsking() }
        var failure: TestFailure?
        do { try await window.element("run").perform(.activate); XCTFail("the act fails") }
        catch { failure = error as? TestFailure }

        let said = try XCTUnwrap(failure).description
        XCTAssertTrue(said.contains("confirm"), said)
        XCTAssertTrue(said.contains("draftWriteFailed"), said)
        XCTAssertEqual(failure?.code, .handlerFailed)
        XCTAssertNoThrow(try window.checkForUnhandledErrors(), "said once")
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

/// A button asking to confirm, then throwing whatever the answer.
private struct FailingAfterAsking: View {
    enum Failure: Error { case draftWriteFailed }
    @Environment(\.window) private var window

    var body: some View {
        Button("Run", policy: .ignoreWhileRunning) {
            _ = try? await window.confirm("Continue?")
            throw Failure.draftWriteFailed
        }.accessibilityIdentifier("run")
    }
}

private struct LateSave: View {
    @Environment(\.window) private var window
    @Binding var saved: Bool

    var body: some View {
        Button("Save", policy: .ignoreWhileRunning) {
            if try await window.confirm("Save?") {
                try Task.checkCancellation()
                saved = true
            }
        }.accessibilityIdentifier("save")
    }
}

private struct ReadAndShare: View {
    @Environment(\.window) private var window
    let onRead: ([UInt8]) -> Void
    let refused: () -> Void

    var body: some View {
        Button("Read", policy: .ignoreWhileRunning) {
            guard let file = try await window.openFile() else { return }
            onRead(try await file.read(atMost: 0))
            onRead(try await file.read(atMost: 2))
            onRead(try await file.read())
            do { try await window.share(address: "https://example.com") }
            catch { refused() }
        }.accessibilityIdentifier("read")
    }
}
