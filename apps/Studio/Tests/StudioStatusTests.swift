import XCTest
import StateUI
import StateUITesting
@testable import StudioUI

@MainActor final class StudioStatusTests: XCTestCase {
    func testBottomBarFollowsTheActiveNoteAndItsSaveState() async throws {
        let session = DeskSession(address: "stateui-studio://open/0/s-readme,p-readme", documents: StudioDocuments())
        session.localization.language = .english
        let window = try await TestWindow(motionLaw: .none) { StudioDesk(session: session) }
        XCTAssertEqual(session.statusItem, "README.md")
        XCTAssertEqual(session.statusDetail, "Saved")
        let editor = try window.element("studio.editor.1")
        try await editor.perform(.type("A new draft for Studio"))
        XCTAssertEqual(session.statusDetail, "Unsaved changes")
        session.edit { $0.select(OpeningID(number: 2)) }
        XCTAssertEqual(session.statusDetail, "Read-only preview")
        try await window.close()
    }
}
