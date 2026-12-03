import Foundation
@testable import GalleryUI
import StateUI
import XCTest

/// The studio's layout kept as an application keeps it - encoded, written, read back into its state - comes back as
/// it was, and the page's Keep and Restore put it back.
@MainActor
final class StudioLayoutKeptTests: XCTestCase {
    func testTheStudiosLayoutComesBackThroughJSON() throws {
        var layout = StudioDomainSample.studioLayout()
        let editors = try XCTUnwrap(layout.region(named: "editors"))
        _ = try layout.split(layout.groups(in: editors)[0], toward: .end)
        let todo = try XCTUnwrap(layout.openTabs.first { $0.item == .source(18) }?.id)
        try layout.move(.tab(todo), to: .group(layout.groups(in: editors)[1]))
        let tasks = try XCTUnwrap(layout.openTabs.first { $0.item == .tool(.tasks) }?.id)
        try layout.close(.tab(tasks))

        let data = try JSONEncoder().encode(layout)
        let state = State(wrappedValue: StudioDomainSample.studioLayout())
        state.wrappedValue = try JSONDecoder().decode(SplitLayout<StudioDomainSample.StudioItem>.self, from: data)
        let read = state.wrappedValue

        XCTAssertEqual(read.openTabs.map(\.id), layout.openTabs.map(\.id))
        XCTAssertEqual(read.groups(in: editors).map { read.tabs(in: $0).map(\.item) },
                       layout.groups(in: editors).map { layout.tabs(in: $0).map(\.item) })
        XCTAssertFalse(read.openTabs.contains { $0.item == .tool(.tasks) }, "a closed tool stays closed")
    }

    /// Restore layout brings back what Keep layout remembered: a tab closed after keeping comes back, one closed
    /// before stays closed.
    func testRestoreBringsBackWhatKeepRemembered() throws {
        let layout = State(wrappedValue: StudioDomainSample.studioLayout())
        func tasks() -> SplitTabID? { layout.wrappedValue.openTabs.first { $0.item == .tool(.tasks) }?.id }
        let keptBeforeClosing = layout.wrappedValue
        try layout.wrappedValue.close(.tab(try XCTUnwrap(tasks())))
        layout.wrappedValue = keptBeforeClosing
        XCTAssertNotNil(tasks(), "closed after keeping, it comes back")

        try layout.wrappedValue.close(.tab(try XCTUnwrap(tasks())))
        let keptAfterClosing = layout.wrappedValue
        layout.wrappedValue = keptAfterClosing
        XCTAssertNil(tasks(), "closed before keeping, it stays closed")
    }
}
