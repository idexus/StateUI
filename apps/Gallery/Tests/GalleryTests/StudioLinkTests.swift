import Foundation
@testable import GalleryUI
import StateUI
import XCTest

/// What a studio link names: a note's source by `s-`, its preview by `p-`, a panel by its bookmark's coding, with one
/// spelling for each; nothing for a file the editor does not know or for a tool.
@MainActor
final class StudioLinkTests: XCTestCase {
    private typealias Link = StudioDomainSample.StudioLink
    private typealias Item = StudioDomainSample.StudioItem

    /// `json` as a link carries it.
    private func link(_ json: String) -> String {
        let token = Data(json.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return GalleryLink.studio("g-" + token)
    }

    func testANoteAloneIsItsKey() throws {
        XCTAssertEqual(Link.address(of: SplitBookmark(single: "s-17")), GalleryLink.studio("s-17"))
        XCTAssertEqual(Link.bookmark(in: GalleryLink.studio("p-17")), SplitBookmark(single: "p-17"))
        XCTAssertEqual(Link.item("p-18"), .preview(18))
        XCTAssertNil(Link.resource(of: .tool(.tasks)), "a tool has no link")
    }

    func testAPanelsLinkOpensItsNotesInTheirOrderShowingTheOneItShowed() throws {
        let tight = link(#"{"version":1,"root":{"tabs":["s-17","p-17"],"selected":1}}"#)
        let loose = link("""
            { "root": { "selected": 1, "tabs": [ "s-17", "p-17" ] },
              "version": 1 }
            """)
        let mark = try XCTUnwrap(Link.bookmark(in: loose))
        XCTAssertEqual(Link.bookmark(in: tight), mark, "two spellings of one panel are one bookmark")
        let canonical = try XCTUnwrap(Link.address(of: mark))
        XCTAssertEqual(Link.address(of: try XCTUnwrap(Link.bookmark(in: tight))), canonical,
                       "and one window's value")
        XCTAssertEqual(Link.bookmark(in: canonical), mark)

        let window = StudioWindowPage.layout(opening: canonical)
        let notes = try XCTUnwrap(window.region(named: "notes"))
        let panel = try XCTUnwrap(window.groups(in: notes).first)
        XCTAssertEqual(window.tabs(in: panel).map(\.item), [.source(17), .preview(17)])
        XCTAssertEqual(window.selected(in: panel), window.tabs(in: panel).last?.id)
    }

    func testEveryLinkItGivesReadsBackAndNoneTooLongToRead() throws {
        for json in [
            #"{"version":1,"root":{"tabs":["s-17"],"selected":0}}"#,
            #"{"version":1,"root":{"tabs":["s-17","p-18"],"selected":0}}"#,
            #"{"version":1,"root":{"axis":"vertical","children":[{"tabs":["p-17"],"selected":0},{"tabs":[]}]}}"#,
        ] {
            let mark = try XCTUnwrap(SplitBookmark<String>(json: json), json)
            let address = try XCTUnwrap(Link.address(of: mark), json)
            XCTAssertEqual(Link.bookmark(in: address), mark, json)
        }
        let many = Array(repeating: #""s-17""#, count: 300).joined(separator: ",")
        let long = try XCTUnwrap(SplitBookmark<String>(json: #"{"version":1,"root":{"tabs":["# + many + #"],"selected":0}}"#))
        XCTAssertNil(Link.address(of: long), "a panel too long for a link has none")
    }

    func testALinkToAFileTheEditorDoesNotKnowOrToAToolNamesNothing() {
        XCTAssertNil(Link.bookmark(in: GalleryLink.studio("s-99")), "an unknown file")
        XCTAssertNil(Link.bookmark(in: GalleryLink.studio("s-017")), "one file has one key")
        XCTAssertNil(Link.bookmark(in: link(#"{"version":1,"root":{"tabs":["s-17","t-1"],"selected":0}}"#)),
                     "a panel holding a tool")
        XCTAssertNil(Link.bookmark(in: GalleryLink.studio("g-not*base64")))
        XCTAssertNil(Link.bookmark(in: GalleryLink.studio("g-" + String(repeating: "A", count: 4000))))
        let window = StudioWindowPage.layout(opening: GalleryLink.studio("s-99"))
        XCTAssertTrue(window.openTabs.isEmpty, "the window opens an empty panel")
    }
}
