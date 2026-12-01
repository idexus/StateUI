import Foundation
@testable import GalleryUI
import StateUI
import XCTest

/// The studio's layout kept as an application keeps it - encoded, written, read back - comes back as it was.
@MainActor
final class StudioArchiveTests: XCTestCase {
    func testTheStudiosArchiveComesBackThroughJSON() throws {
        var layout = StudioDomainSample.studioLayout()
        let editors = try XCTUnwrap(layout.region(named: "editors"))
        _ = try layout.split(layout.groups(in: editors)[0], toward: .end)
        let todo = try XCTUnwrap(layout.openTabs.first { $0.item == .source(18) }?.id)
        try layout.move(.tab(todo), to: .group(layout.groups(in: editors)[1]))
        let tasks = try XCTUnwrap(layout.openTabs.first { $0.item == .tool(.tasks) }?.id)
        try layout.close(.tab(tasks))

        let data = try JSONEncoder().encode(layout.archive())
        let read = try JSONDecoder().decode(SplitLayoutArchive<StudioDomainSample.StudioItem>.self, from: data)
        var restored = StudioDomainSample.studioLayout()
        try restored.restore(from: read)

        XCTAssertEqual(restored.openTabs.map(\.id), layout.openTabs.map(\.id))
        XCTAssertEqual(restored.groups(in: editors).map { restored.tabs(in: $0).map(\.item) },
                       layout.groups(in: editors).map { layout.tabs(in: $0).map(\.item) })
        XCTAssertFalse(restored.openTabs.contains { $0.item == .tool(.tasks) }, "a closed tool stays closed")
        XCTAssertEqual(read.closedKeys, ["tasks"])
    }
}

/// What a studio link names: a note's source by `s-`, its preview by `p-`, nothing for a file the editor does not know
/// or for a tool.
@MainActor
final class StudioLinkTests: XCTestCase {
    private typealias Link = StudioDomainSample.StudioLink

    func testALinkNamesSourcesAndPreviewsInItsOrder() {
        XCTAssertEqual(Link.items(in: GalleryLink.studio(["s-17", "p-17"])), [.source(17), .preview(17)])
        XCTAssertEqual(Link.items(in: GalleryLink.studio(["p-18"])), [.preview(18)])
    }

    func testALinkToAFileTheEditorDoesNotKnowOrToAToolNamesNothing() {
        XCTAssertNil(Link.items(in: GalleryLink.studio(["s-99"])), "an unknown file")
        XCTAssertNil(Link.items(in: GalleryLink.studio(["s-17", "t-1"])), "a link holding a tool")
        XCTAssertNil(Link.key(of: .tool(.tasks)), "a tool has no key")
        XCTAssertEqual(Link.key(of: .preview(17)), "p-17")
    }
}
