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

/// A panel's bar states ⌘S on its Save: the note the keyboard is in saves. The test window shows the bar at any
/// width; the bar folded into the panel menu, whose Save then takes the key, is walked on the platforms.
@MainActor final class StudioSaveKeyTests: XCTestCase {
    func testCommandSSavesTheNoteTheKeyboardIsIn() async throws {
        // The note's saved words persist in the test process: each run starts from, and leaves, the sample.
        func restore(_ documents: StudioDocuments) {
            documents[.readme].text = NoteFile.readme.sample
            documents[.readme].save()
        }
        for width in [1400.0] {
            let documents = StudioDocuments()
            restore(documents)
            defer { restore(documents) }
            let session = DeskSession(address: "stateui-studio://open/0/s-readme", documents: documents)
            session.localization.language = .english
            let window = try await TestWindow(motionLaw: .none) { StudioDesk(session: session) }
            try await window.resize(to: Size(width: width, height: 800))
            let editor = try window.element("studio.editor.1")
            try await editor.perform(.focus)
            try await editor.perform(.type("A draft \(Int(width)) wide"))
            XCTAssertEqual(session.statusDetail, "Unsaved changes", "width \(width)")
            try await window.perform(KeyPress("s", modifiers: .primary))
            XCTAssertEqual(session.statusDetail, "Saved", "⌘S saved the note, width \(width)")
            try await window.close()
        }
    }
}
