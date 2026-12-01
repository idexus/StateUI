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
        var unarchived = StudioDomainSample.studioLayout()
        try unarchived.unarchive(read)

        XCTAssertEqual(unarchived.openTabs.map(\.id), layout.openTabs.map(\.id))
        XCTAssertEqual(unarchived.groups(in: editors).map { unarchived.tabs(in: $0).map(\.item) },
                       layout.groups(in: editors).map { layout.tabs(in: $0).map(\.item) })
        XCTAssertFalse(unarchived.openTabs.contains { $0.item == .tool(.tasks) }, "a closed tool stays closed")
        XCTAssertEqual(read.closedKeys, ["tasks"])
    }
}
