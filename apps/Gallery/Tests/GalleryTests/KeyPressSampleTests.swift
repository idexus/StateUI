// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

/// The window's arrangement takes Escape on the Key presses sample's page alone, and goes back from it: wherever the
/// keyboard stands, unless a view nearer it - the sample's own stack - takes the key first.
@MainActor final class KeyPressSampleTests: XCTestCase {
    private let sample: [Route] = [.group("basicInput"), .sample(KeyPressSample.id)]

    /// ESCAPE TAKES THE SAMPLE'S PAGE OFF THE STACK, ONCE: the group's page under it takes no Escape.
    func testEscapeGoesBackFromTheSampleOnce() async throws {
        let (window, nav) = try await opened(sample)

        try await window.perform(KeyPress(.escape))
        XCTAssertEqual(nav.path, [.group("basicInput")])
        await assertTakesNoEscape(window)
        XCTAssertEqual(nav.path, [.group("basicInput")], "a second Escape takes nothing more")
        try await window.close()
    }

    /// ANOTHER SAMPLE'S PAGE TAKES NO ESCAPE: the Gallery goes back by Escape on the one sample showing it.
    func testAnotherSamplesPageTakesNoEscape() async throws {
        let (window, nav) = try await opened([.group("basicInput"), .sample("shortcut")])

        await assertTakesNoEscape(window)
        XCTAssertEqual(nav.path, [.group("basicInput"), .sample("shortcut")])
        try await window.close()
    }

    /// THE NEAREST VIEW NAMING ESCAPE TAKES IT: in the field the sample's stack empties it; on a row of the menu the
    /// window's arrangement goes back.
    func testTheNearestViewNamingEscapeTakesIt() async throws {
        let (window, nav) = try await opened(sample, menuOpen: true)
        let field = try window.element("keyPress.search")

        try await field.perform(.focus)
        try await field.perform(.type("bread"))
        try await window.perform(KeyPress(.escape))
        XCTAssertEqual(try field.value(TextElementContract.text), "", "the sample's stack empties the field")
        XCTAssertEqual(nav.path, sample, "and the page stays")

        try await window.element("menu.fundamentals").perform(.focus)
        try await window.perform(KeyPress(.escape))
        XCTAssertEqual(nav.path, [.group("basicInput")], "from the menu, Escape goes back")
        try await window.close()
    }

    private func opened(_ path: [Route], menuOpen: Bool = false) async throws -> (TestWindow, Navigation) {
        let (nav, bar) = (Navigation(), WindowBarState())
        nav.path = path
        nav.menuOpen = menuOpen
        let catalog = Catalog(nav: nav, style: SessionStyle(), bar: bar, log: WindowLog(), editors: WindowEditors())
        let window = try await TestWindow(motionLaw: .none) {
            MainPage(catalog: catalog, nav: nav, style: SessionStyle(), log: WindowLog(), bar: bar)
        }
        return (window, nav)
    }

    private func assertTakesNoEscape(_ window: TestWindow, line: UInt = #line) async {
        do {
            try await window.perform(KeyPress(.escape))
            XCTFail("a view took Escape", line: line)
        } catch {
            XCTAssertTrue("\(error)".contains("no active command or view took the key"), "\(error)", line: line)
        }
    }
}
