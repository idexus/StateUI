import StateUI
import StateUITesting
import XCTest
@testable import StudioUI

@MainActor final class MovingEditorTests: XCTestCase {
    func testInitialEditor() async throws {
        let session = DeskSession(address: "stateui-studio://open/0/s-readme,p-readme", documents: StudioDocuments())
        let window = try await TestWindow(motionLaw: .none) { StudioDesk(session: session) }
        XCTAssertEqual(try window.count("studio.editor.1", activeOnly: true), 1)
        try await window.close()
    }

    func testOpeningKeepsItsEditorAcrossPanelsAndRotation() async throws {
        let session = DeskSession(address: "stateui-studio://open/0/s-readme,p-readme", documents: StudioDocuments())
        let tab = OpeningID(number: 1)
        let origin = try XCTUnwrap(session.layout.current.group(of: tab)?.id)
        session.edit { $0.split(origin, toward: .end) }
        let other = session.layout.current.active
        XCTAssertNotEqual(origin, other)
        let window = try await TestWindow(motionLaw: .none) { StudioDesk(session: session) }
        let name = "studio.editor.1"
        let editor = try window.element(name)
        try await editor.perform(.type("A👩🏽‍💻B"))
        try await editor.perform(.focus)
        let selection = TextSelection(start: 1, count: 1)
        try await editor.perform(.selectText(selection))
        let generation = try editor.presentation().generation
        for destination in [other, origin] {
            session.edit { XCTAssertTrue($0.move(.opening(tab), to: .panel(destination))) }
            try await window.flush()
            let moved = try window.element("studio.panel.\(destination)").element(name)
            XCTAssertEqual(try window.count(name, activeOnly: true), 1)
            XCTAssertEqual(try moved.presentation().generation, generation)
            XCTAssertEqual(try moved.value(TextElementContract.text), "A👩🏽‍💻B")
            XCTAssertEqual(try moved.value(TextInputContract.selection), selection)
            XCTAssertTrue(try moved.hasFocus())
        }
        for (size, variant) in [((768.0, 1024.0), DeskVariant.portrait), ((1024.0, 768.0), .landscape)] {
            session.measured(Rect(x: 0, y: 0, width: size.0, height: size.1))
            try await window.flush()
            XCTAssertEqual(session.layout.variant, variant, "turned")
            XCTAssertEqual(try window.count(name, activeOnly: true), 1)
            XCTAssertEqual(try editor.presentation().generation, generation)
            XCTAssertEqual(try editor.value(TextElementContract.text), "A👩🏽‍💻B")
            XCTAssertEqual(try editor.value(TextInputContract.selection), selection)
            XCTAssertTrue(try editor.hasFocus())
        }
        try await editor.perform(.type("Next edit"))
        XCTAssertEqual(session.documents[.readme].text, "Next edit")
        session.edit { $0.unplace(tab) }
        try await window.flush()
        XCTAssertEqual(try window.count(name, activeOnly: true), 0)
        XCTAssertThrowsError(try editor.send(.type("Stale")))
        try await window.close()
        XCTAssertThrowsError(try editor.presentation())
    }
}
