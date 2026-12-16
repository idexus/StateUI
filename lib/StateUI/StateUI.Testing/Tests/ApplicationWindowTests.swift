// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

private struct Documents: Application {
    var body: some Scene { EditingScene() }
}

private struct EditingScene: Scene {
    @State private var document = "Start"
    var body: some Scene { WindowGroup { DocumentPage(document: $document) } }
}

private struct DocumentPage: View {
    @Environment(\.scene) private var scene
    @Binding var document: String
    @State private var range = TextSelection(start: 0)
    @State private var locked = false

    var body: some View {
        VStack {
            TextEditor($document).selection($range).accessibilityIdentifier("document")
            Button("Close all", policy: .ignoreWhileRunning) {
                do { try await scene.close() }
                catch WindowError.closeRefused { }
            }.accessibilityIdentifier("closeAll")
            Toggle("Keep", isOn: $locked).accessibilityIdentifier("keep")
        }.onWindowCloseRequested { !locked }
    }
}

@MainActor final class ApplicationWindowTests: XCTestCase {
    func testOnlyTheVisibleTabAndItsContainerAnswerInsideOut() async throws {
        let selection = State(wrappedValue: 1)
        var asked: [String] = []
        let window = try await TestWindow {
            TabView([0, 1]) { tab in
                Text("Tab \(tab)").onWindowCloseRequested { asked.append("tab \(tab)"); return true }
            }
            .selection(selection.projectedValue)
            .onWindowCloseRequested { asked.append("tabs"); return false }
        }
        let answer = try await window.requestClose()
        XCTAssertFalse(answer)
        XCTAssertEqual(asked, ["tab 1", "tabs"])
        try await window.close()
    }

    func testAVisibleSheetCanVetoBeforeTheUnderlyingPage() async throws {
        let presented = State(wrappedValue: true)
        var asked: [String] = []
        let window = try await TestWindow {
            Text("Desk").sheet(isPresented: presented.projectedValue) {
                Text("Modal").onWindowCloseRequested { asked.append("sheet"); return false }
            }.onWindowCloseRequested { asked.append("desk"); return true }
        }
        let answer = try await window.requestClose()
        XCTAssertFalse(answer)
        XCTAssertEqual(asked, ["sheet"])
        try await window.close()
    }

    func testAGroupRequestKeepsEveryWindowOnOneRefusal() async throws {
        let app = try await TestApplication { Documents() }
        let first = try app.firstWindow()
        let second = try await app.openWindow()
        try await second.element("keep").perform(.toggle)
        try await first.element("closeAll").perform(.activate)
        try first.element("document").expect(TextElementContract.text, "Start")
        try second.element("keep").expect(ToggleElementContract.isOn, true)
        try await second.element("keep").perform(.toggle)
        try await first.element("closeAll").perform(.activate)
        XCTAssertThrowsError(try first.element("document"))
        XCTAssertThrowsError(try second.element("document"))
        try await app.close()
    }

    func testSceneSharesTextAndEachWindowOwnsSelectionAndConsent() async throws {
        let app = try await TestApplication { Documents() }
        let first = try app.firstWindow()
        let second = try await app.openWindow()
        let left = try first.element("document")
        let right = try second.element("document")
        try await left.perform(.type("A👩🏽‍💻B"))
        try right.expect(TextElementContract.text, "A👩🏽‍💻B")
        try await right.perform(.selectText(TextSelection(start: 1, count: 1)))
        XCTAssertNotEqual(try left.value(TextInputContract.selection), try right.value(TextInputContract.selection))
        try await first.element("keep").perform(.toggle)
        let refused = try await first.requestClose()
        XCTAssertFalse(refused)
        let accepted = try await second.requestClose()
        XCTAssertTrue(accepted)
        XCTAssertThrowsError(try right.value(TextElementContract.text))
        try left.expect(TextElementContract.text, "A👩🏽‍💻B")
        try await app.close()
    }
}
