import XCTest
@_spi(Host) @testable import StateUI
@testable import StudioUI

final class DeskBehaviorTests: XCTestCase {
    func testDockingDividesTheAdjustedSharesAndANewAxisKeepsItsParentsSlot() throws {
        var desk = DeskLayout.initial()
        desk.split(2, toward: .end)
        let second = desk.current.active
        let branch = try XCTUnwrap(desk.current.parent(of: second)?.id)
        desk.current.nodes[branch]?.sizes[panel: .number(second), along: .horizontal] = .init(declared: .fill, value: .proportional(4))
        desk.current.nodes[branch]?.sizes[slackAlong: .horizontal] = 0.3
        desk.split(second, toward: .end)
        let third = desk.current.active
        for id in [second, third] {
            XCTAssertEqual(desk.current.nodes[id]?.slot.length, .proportional(0.5))
            XCTAssertEqual(desk.current.nodes[branch]?.sizes[panel: .number(id), along: .horizontal]?.value, .proportional(2))
        }
        desk.split(second, toward: .bottom)
        let wrapper = try XCTUnwrap(desk.current.parent(of: second)?.id)
        XCTAssertEqual(desk.current.nodes[wrapper]?.slot.length, .proportional(0.5))
        XCTAssertEqual(desk.current.nodes[branch]?.sizes[panel: .number(wrapper), along: .horizontal]?.value, .proportional(2))
        XCTAssertNil(desk.current.nodes[branch]?.sizes[panel: .number(second), along: .horizontal])
        XCTAssertEqual(desk.current.nodes[branch]?.sizes[slackAlong: .horizontal], 0.3)
        XCTAssertEqual(DeskLayout(archive: desk.archive)?.archive, desk.archive)
    }

    func testAnArchivePutsNewSeedsInDeclaredRegionsAndKeepsClosedSeedsClosed() throws {
        var desk = DeskLayout.initial()
        let closed = try XCTUnwrap(desk.closeTicket(.opening(OpeningID(number: 7))))
        XCTAssertTrue(desk.close(closed))
        var declared = DeskLayout.initial()
        declared.open(.preview(.readme), at: .panel(2))
        declared.seedKeys[OpeningID(number: declared.lastOpening)] = "welcome-preview"
        let restored = try XCTUnwrap(DeskLayout(archive: desk.archive, over: declared))
        XCTAssertFalse(restored.openings.values.contains(.tool(.tasks)))
        let added = try XCTUnwrap(restored.openingIDs.first(where: { restored.openings[$0] == .preview(.readme) }))
        XCTAssertEqual(restored.arrangements[.portrait]?.group(of: added)?.region, .editors)
        XCTAssertEqual(restored.arrangements[.landscape]?.group(of: added)?.region, .editors)
        XCTAssertEqual(restored.closedSeeds, ["t-Tasks"])
    }

    func testRemovingASeedFromTheDeclarationRetainsAManualOpeningOfTheSameItemAndItsNumber() throws {
        var old = DeskLayout.initial()
        old.open(.source(.todo), at: .panel(2))
        let copy = try XCTUnwrap(old.current.nodes[2]?.selected)
        let removed = OpeningID(number: 2)
        var declaration = DeskLayout.initial()
        XCTAssertTrue(declaration.close(try XCTUnwrap(declaration.closeTicket(.opening(removed)))))
        var restored = try XCTUnwrap(DeskLayout(archive: old.archive, over: declaration))
        XCTAssertNil(restored.openings[removed])
        XCTAssertNil(restored.seedKeys[removed])
        XCTAssertEqual(restored.openings[copy], .source(.todo))
        XCTAssertTrue(restored.arrangements.values.allSatisfy { $0.group(of: removed) == nil })
        restored.open(.preview(.todo), at: .panel(2))
        XCTAssertGreaterThan(restored.lastOpening, old.lastOpening)
    }

    func testWrappingADeepSubtreeCanNeverCreateAnUnreadableArchive() throws {
        var layout = DeskLayout.initial()
        for depth in 0..<100 {
            let previous = layout
            layout.split(layout.current.active, toward: depth.isMultiple(of: 2) ? .end : .bottom)
            if previous == layout { break }
        }
        let root = try XCTUnwrap(layout.current.nodes.values.first {
            $0.region == .editors && layout.current.parent(of: $0.id)?.region == nil
        })
        let before = layout
        layout.open(.preview(.readme), at: .edge(root.id, .top))
        XCTAssertEqual(layout, before)
        XCTAssertEqual(DeskLayout(archive: layout.archive)?.archive, layout.archive)
    }

    func testRestoringALayoutInvalidatesAnOutstandingCloseEvenIfItsIDsStillMatch() throws {
        var desk = DeskLayout.initial()
        let ticket = try XCTUnwrap(desk.closeTicket(.opening(OpeningID(number: 1))))
        let saved = desk
        desk.restore(saved)
        XCTAssertFalse(desk.close(ticket))
        XCTAssertEqual(desk.openings[OpeningID(number: 1)], .source(.readme))
    }

    func testAGroupCloseAskedInLandscapeStillTargetsLandscapeAfterRotation() throws {
        var desk = DeskLayout.initial()
        let ticket = try XCTUnwrap(desk.closeTicket(.panel(1)))
        desk.show(.portrait)
        XCTAssertTrue(desk.close(ticket))
        XCTAssertEqual(desk.variant, .portrait)
        XCTAssertEqual(desk.current.groups.count, 2)
        XCTAssertFalse(desk.openings.values.contains(.tool(.files)))
    }

    /// A MAXIMIZED PANEL'S RESTORE TAKES ESCAPE, the way back to the whole desk - a shortcut of the button, as a
    /// window's key is, stated once: on the bar, or in the menu the bar is folded into; a panel standing in the desk
    /// offers no Escape.
    @MainActor func testAMaximizedPanelsRestoreTakesEscape() throws {
        let session = DeskSession(documents: StudioDocuments())
        session.layout = .initial()
        let panel = try XCTUnwrap(session.layout.current.groups.first { $0.selected != nil })
        let escape = KeyboardShortcut(.escape, modifiers: []).memberValue
        func count(_ node: Node) -> Int {
            let built = node.built
            let own = built.properties[ShortcutElementContract.keyboardShortcut.token] == escape ? 1 : 0
            return own + built.children.map(count).reduce(0, +)
        }
        func escapes(_ panel: DeskNode) -> Int { count(DeskTools(session: session, panel: panel).node) }

        XCTAssertEqual(escapes(panel), 0, "a panel standing in the desk")
        session.edit { $0.maximize(panel.id) }
        let maximized = try XCTUnwrap(session.layout.current.nodes[panel.id])
        XCTAssertEqual(escapes(maximized), 1, "its Restore on the bar takes Escape")
        let menu = { (statesKeys: Bool) in
            DeskTools(session: session, panel: maximized).menu(listingTabs: false, statesKeys: statesKeys).node
        }
        XCTAssertEqual(count(menu(false)), 0, "the menu beside the bar states it not, so the panel states it once")
        XCTAssertEqual(count(menu(true)), 1, "the menu the bar is folded into states it")
    }

    func testThePanelMenuIsAlwaysPresentAndTheLocalToolbarFitsWithoutOverflow() {
        let widths: [HeaderPart: Double] = [.panels: 30, .tabs: 150, .picker: 80, .toolbar: 544.47, .menu: 40]
        for narrow in [false, true] {
            for available in 1...900 {
                let room = HeaderRoom(available: Double(available), measured: widths)
                let shown = room.form(narrow: narrow).parts(narrow: narrow)
                XCTAssertEqual(shown.filter { $0 == .menu }.count, 1)
                if shown.contains(.toolbar) {
                    let reserved = shown.filter { $0 != .toolbar }.compactMap { widths[$0] }.reduce(0, +)
                    XCTAssertGreaterThanOrEqual(Double(available) - reserved, widths[.toolbar]!)
                }
            }
        }
    }

    func testAutomaticPanelPrefersItsReadableTabsWithAMenuAndCanShrinkToOneMenu() {
        let sizes: [HeaderPart: Double] = [.tabs: 207.5, .menu: 47.5, .toolbar: 251, .picker: 113]
        var room = HeaderRoom(measured: sizes)
        XCTAssertEqual(room.preferredWidth(narrow: false), 255)
        room.available = room.preferredWidth(narrow: false)
        XCTAssertEqual(room.form(narrow: false), .tabs)
        room.available = 122
        XCTAssertEqual(room.form(narrow: false), .menu)
    }

    func testEachMeasuredHeaderFormLeavesItsMenuAndNarrowPickerRoom() {
        var room = HeaderRoom(available: 260, measured: [.panels: 30, .tabs: 150, .picker: 80, .toolbar: 70, .menu: 40])
        XCTAssertEqual(room.form(narrow: false), .tools)
        XCTAssertEqual(room.form(narrow: true), .tabs)
        room.available = 180
        XCTAssertEqual(room.form(narrow: false), .picker)
        room.available = 115
        XCTAssertEqual(room.form(narrow: false), .menu)
        room.measured[.picker] = 73
        XCTAssertEqual(room.form(narrow: false), .picker)
    }

    @MainActor func testADockedOpeningKeepsItsLandscapeGroupAndEachVariantKeepsItsSelectionAsTheRoomTurns() throws {
        let session = DeskSession(documents: StudioDocuments())
        session.layout = .initial()
        let todo = OpeningID(number: 2), readme = OpeningID(number: 1)
        XCTAssertTrue(session.layout.move(.opening(todo), to: .edge(2, .end)))
        let docked = try XCTUnwrap(session.layout.current.group(of: todo)?.id)
        XCTAssertNotEqual(docked, 2)
        let wide = session.layout.current
        let openings = session.layout.openings

        session.measured(Rect(x: 0, y: 0, width: 250, height: 200))
        XCTAssertEqual(session.layout.variant, .landscape)
        XCTAssertTrue(session.narrow)
        XCTAssertEqual(session.layout.current.active, docked)
        session.measured(Rect(x: 0, y: 0, width: 500, height: 800))
        XCTAssertEqual(session.layout.variant, .portrait)
        XCTAssertFalse(session.narrow)
        XCTAssertEqual(session.layout.current.group(of: todo)?.selected, readme)
        session.measured(Rect(x: 0, y: 0, width: 500, height: 500))
        XCTAssertEqual(session.layout.variant, .portrait, "a square keeps the current arrangement")
        session.measured(Rect(x: 0, y: 0, width: 1200, height: 780))
        XCTAssertEqual(session.layout.variant, .landscape)
        XCTAssertEqual(session.layout.current, wide)
        XCTAssertEqual(session.layout.openings, openings)
    }

    @MainActor func testKeyboardDoesNotSwitchTheVariantAndNarrowingDoesNotEditItsTrees() {
        let session = DeskSession(documents: StudioDocuments())
        session.layout = .initial()
        session.measured(Rect(x: 0, y: 0, width: 390, height: 800))
        XCTAssertEqual(session.layout.variant, .portrait)
        let before = session.layout.arrangements
        session.measured(Rect(x: 0, y: 0, width: 390, height: 150), keyboardCover: true)
        XCTAssertEqual(session.layout.variant, .portrait)
        XCTAssertTrue(session.narrow)
        XCTAssertEqual(session.layout.arrangements, before)
    }
}
