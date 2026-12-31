import XCTest
@testable import StudioUI

@MainActor final class DeskCloseTests: XCTestCase {
    let source = OpeningID(number: 1)

    func testCancellingSavingAndDiscardingChangesFollowTheDocumentsFinalSource() async throws {
        let session = DeskSession(documents: StudioDocuments())
        session.layout = .initial()
        let note = session.documents[.readme]
        let previous = note.saved
        defer { note.text = previous; note.save() }
        note.text += " unsaved"
        let draft = note.text
        session.edit { $0.open(.preview(.readme), at: .panel(2)) }
        let preview = try XCTUnwrap(session.layout.current.nodes[2]?.selected)
        await session.close(.opening(preview)) { _ in XCTFail("a preview prompts for nothing"); return nil }
        session.edit { $0.open(.source(.readme), at: .panel(2)) }
        let second = try XCTUnwrap(session.layout.current.nodes[2]?.selected)
        await session.close(.opening(second)) { _ in XCTFail("another source keeps the note"); return nil }
        await session.close(.opening(source)) { files in XCTAssertEqual(files, [.readme]); return nil }
        XCTAssertEqual(session.layout.openings[source], .source(.readme))
        await session.close(.opening(source)) { _ in .discard }
        XCTAssertNil(session.layout.openings[source])
        XCTAssertEqual(note.text, draft)
        XCTAssertTrue(note.dirty)
        session.layout = .initial()
        await session.close(.opening(source)) { _ in .save }
        XCTAssertEqual(note.saved, draft)
        XCTAssertNil(session.layout.openings[source])
    }

    func testChangingTheLayoutOrClosingTheWindowDuringTheQuestionCancelsTheClose() async {
        let session = DeskSession(documents: StudioDocuments())
        session.layout = .initial()
        let note = session.documents[.readme]
        note.text += " changed"
        await session.close(.opening(source)) { _ in
            session.edit { $0.split(2, toward: .end) }
            let target = session.layout.current.active
            session.edit { _ = $0.move(.opening(self.source), to: .panel(target)) }
            return .discard
        }
        XCTAssertNotNil(session.layout.openings[source])
        await session.close(.opening(source)) { _ in session.live = false; return .discard }
        XCTAssertNotNil(session.layout.openings[source])
    }
}
