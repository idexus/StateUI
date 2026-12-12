import XCTest
@testable import StudioUI
import StateUI

final class DeskLayoutTests: XCTestCase {
    let readme = OpeningID(number: 1)
    let todo = OpeningID(number: 2)

    func testVariantsShareOpeningsAndKeepIndependentSelections() {
        var desk = DeskLayout.initial()
        XCTAssertEqual(desk.openings.count, 8)
        XCTAssertEqual(desk.current.groups.count, 4)
        desk.select(todo)
        desk.variant = .portrait
        XCTAssertEqual(desk.current.groups.count, 2)
        XCTAssertEqual(desk.current.group(of: readme)?.selected, readme)
        desk.variant = .landscape
        XCTAssertEqual(desk.current.group(of: todo)?.selected, todo)
    }

    func testMoveKeepsOpeningAndItsPanelIdentityAndARejectedMoveDoesNotAllocate() throws {
        var desk = DeskLayout.initial()
        let editors = try XCTUnwrap(desk.current.group(of: readme)).id
        let baseline = desk
        XCTAssertFalse(desk.move(.opening(readme), to: .panel(1)))
        XCTAssertEqual(desk, baseline)
        desk.open(.source(.readme), at: .edge(editors, .end))
        let second = desk.current.active
        let copy = try XCTUnwrap(desk.current.nodes[second]?.selected)
        XCTAssertNotEqual(copy, readme)
        XCTAssertEqual(desk.openings[copy], desk.openings[readme])
        XCTAssertTrue(desk.move(.panel(second), to: .edge(editors, .bottom)))
        XCTAssertEqual(desk.current.group(of: copy)?.id, second)
        XCTAssertTrue(desk.move(.opening(copy), to: .panel(editors, before: todo)))
        XCTAssertNil(desk.current.nodes[second])
        XCTAssertEqual(desk.current.nodes[editors]?.tabs, [readme, copy, todo])
    }

    func testUnplacingPreservesAnOpeningAndPendingCloseCannotCloseAMovedTab() throws {
        var desk = DeskLayout.initial()
        let original = try XCTUnwrap(desk.current.group(of: readme)).id
        let ticket = try XCTUnwrap(desk.closeTicket(.opening(readme)))
        desk.split(original, toward: .end)
        let destination = desk.current.active
        XCTAssertTrue(desk.move(.opening(readme), to: .panel(destination)))
        XCTAssertFalse(desk.close(ticket))
        desk.unplace(readme)
        XCTAssertNotNil(desk.openings[readme])
        XCTAssertNil(desk.current.group(of: readme))
        XCTAssertTrue(desk.move(.opening(readme), to: .panel(original)))
    }

    func testArchiveRejectsDuplicateSlotsAndAnInvalidVersionAndKeepsSplitSizes() throws {
        var desk = DeskLayout.initial()
        let original = try XCTUnwrap(desk.current.group(of: readme)).id
        desk.split(original, toward: .end)
        let text = desk.archive
        let restored = try XCTUnwrap(DeskLayout(archive: text))
        XCTAssertEqual(restored.archive, text)
        XCTAssertEqual(restored.openings, desk.openings)
        XCTAssertNil(DeskLayout(archive: "Studio 7\n" + text))
        XCTAssertNil(DeskLayout(archive: text + "\nG 1 editors 0 -"))
        var saved = desk
        desk.open(.source(.readme), at: .panel(original))
        let issued = desk.lastOpening
        saved.lastOpening = issued - 1
        desk.restore(saved)
        desk.open(.source(.todo), at: .panel(original))
        XCTAssertGreaterThan(desk.lastOpening, issued)
    }

    func testLinkOpensFreshPanelAndHonorsSelection() throws {
        let source = DeskLayout.initial()
        let group = try XCTUnwrap(source.current.group(of: readme))
        let link = try XCTUnwrap(StudioAddress(source: .panel(group.id), layout: source))
        XCTAssertEqual(StudioAddress(reading: link.url), link)
        let desk = link.newDesk()
        XCTAssertEqual(desk.current.groups.count, 1)
        XCTAssertEqual(desk.current.groups[0].tabs.compactMap { desk.openings[$0] }, [.source(.readme), .source(.todo)])
        XCTAssertNil(StudioAddress(reading: "stateui-studio://open/0/t-Files"))
        XCTAssertNil(StudioAddress(reading: "stateui-studio://open/2/s-readme"))
    }
}
