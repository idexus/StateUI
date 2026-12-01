// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import XCTest

/// A close asks about a note only where it takes the note's last tab holding words not saved: another tab of the note
/// keeps them, a preview holds none, and a saved note asks nothing.
@MainActor
final class StudioCloseTests: XCTestCase {
    private typealias Item = StudioDomainSample.StudioItem

    func testOnlyTheLastTabOfANoteWithWordsNotSavedAsks() throws {
        let documents = StudioDomainSample.StudioDocuments.shared
        let readme = try XCTUnwrap(documents[17])
        let saved = readme.text
        defer { readme.text = saved }
        readme.text = saved + " more"

        XCTAssertEqual(documents.unsaved(closing: [.source(17)], staying: []).map(\.title), ["README.md"])
        XCTAssertTrue(documents.unsaved(closing: [.source(17)], staying: [.source(17)]).isEmpty, "another tab keeps them")
        XCTAssertTrue(documents.unsaved(closing: [.preview(17)], staying: []).isEmpty, "a preview holds none")
        XCTAssertTrue(documents.unsaved(closing: [.tool(.files)], staying: []).isEmpty, "a tool holds none")
        readme.text = saved
        XCTAssertTrue(documents.unsaved(closing: [.source(17)], staying: []).isEmpty, "saved words ask nothing")
    }
}
