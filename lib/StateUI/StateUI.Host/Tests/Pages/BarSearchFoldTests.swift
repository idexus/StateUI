// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
@_spi(Host) import StateUIHost
import XCTest

/// The page's search on a bar its host lays out itself: a field while it fits beside every group, folded into its
/// button before any group leaves for More - never behind More itself - and, folded, opened by its button until it
/// lets the keyboard go holding no words.
final class BarSearchFoldTests: XCTestCase {
    /// A bar `room` wide whose groups are each `group` wide, the field `field` wide and its button `button` wide.
    private func fits(room: Double, group: Double = 40, field: Double = 200, button: Double = 32)
        -> (BarFit.Standing, Bool) -> Bool {
        { standing, asField in Double(standing.groups) * group + (asField ? field : button) <= room }
    }

    func testTheFieldStandsWhereItFitsBesideEveryGroup() {
        var fold = BarSearchFold()
        let standing = fold.standing(groups: 3, fits: fits(room: 400))
        XCTAssertEqual(standing.search, .field)
        XCTAssertEqual(standing.bar.groups, 3)
    }

    /// Beside a title at the bar's start the field stands among the groups as they stand there: never centered.
    func testBesideATitleAtTheStartTheFieldStandsBetween() {
        var fold = BarSearchFold()
        let standing = fold.standing(groups: 3, title: .start, fits: fits(room: 400))
        XCTAssertEqual(standing.search, .field)
        XCTAssertEqual(standing.bar, .init(groups: 3, title: .between))
    }

    func testTheFieldFoldsBeforeAnyGroupLeaves() {
        var fold = BarSearchFold()
        let standing = fold.standing(groups: 3, fits: fits(room: 160))
        XCTAssertEqual(standing.search, .folded, "folded")
        XCTAssertEqual(standing.bar.groups, 3, "and every group stays")
    }

    func testGroupsLeaveForMoreBesideTheFoldedSearchAlone() {
        var fold = BarSearchFold()
        let standing = fold.standing(groups: 3, fits: fits(room: 100))
        XCTAssertEqual(standing.search, .folded, "the search never stands behind More")
        XCTAssertEqual(standing.bar.groups, 1)
    }

    func testAFoldedSearchOpensUntilItLetsTheKeyboardGoEmpty() {
        var fold = BarSearchFold()
        let narrow = fits(room: 160)
        XCTAssertEqual(fold.standing(groups: 3, fits: narrow).search, .folded)

        fold.open()
        XCTAssertEqual(fold.standing(groups: 3, fits: narrow).search, .opened)
        fold.letKeyboardGo(holding: "rain")
        XCTAssertEqual(fold.standing(groups: 3, fits: narrow).search, .opened, "it holds words")
        fold.letKeyboardGo(holding: "")
        XCTAssertEqual(fold.standing(groups: 3, fits: narrow).search, .folded, "empty, it folds")
    }

    /// A search holding words never stands folded: where the field does not fit, it stands opened, so no page is
    /// narrowed by words nobody sees.
    func testASearchHoldingWordsStandsOpenedWhereTheFieldDoesNotFit() {
        var fold = BarSearchFold()
        XCTAssertEqual(fold.standing(groups: 3, holdingWords: true, fits: fits(room: 160)).search, .opened)
        XCTAssertEqual(fold.standing(groups: 3, holdingWords: false, fits: fits(room: 160)).search, .folded)
        XCTAssertEqual(fold.standing(groups: 3, holdingWords: true, fits: fits(room: 400)).search, .field)
    }

    /// A search that always collapses stands as its button however wide the bar, opens as any and folds again.
    func testASearchThatAlwaysCollapsesIsNeverAFieldAmongTheItems() {
        var fold = BarSearchFold()
        let wide = fits(room: 4000)
        XCTAssertEqual(fold.standing(groups: 3, collapses: true, fits: wide).search, .folded)
        XCTAssertEqual(fold.standing(groups: 3, collapses: true, fits: wide).bar.groups, 3)
        fold.open()
        XCTAssertEqual(fold.standing(groups: 3, collapses: true, fits: wide).search, .opened)
        XCTAssertEqual(fold.standing(groups: 3, collapses: true, fits: wide).search, .opened, "room forgets nothing")
        fold.letKeyboardGo(holding: "")
        XCTAssertEqual(fold.standing(groups: 3, collapses: true, fits: wide).search, .folded)
        XCTAssertEqual(fold.standing(groups: 3, holdingWords: true, collapses: true, fits: wide).search, .opened)
    }

    /// On a strip whose items keep their places, the field stands where the room the others leave is wide enough.
    func testOnAStripTheFieldStandsInTheRoomLeft() {
        var fold = BarSearchFold()
        XCTAssertEqual(fold.standing(room: 180, least: 160), .field)
        XCTAssertEqual(fold.standing(room: 120, least: 160), .folded)
        XCTAssertEqual(fold.standing(room: 180, least: 160, collapses: true), .folded)
        XCTAssertEqual(fold.standing(room: 120, least: 160, holdingWords: true), .opened)
    }

    func testRoomComingBackStandsTheFieldAndForgetsItWasOpened() {
        var fold = BarSearchFold()
        fold.open()
        XCTAssertEqual(fold.standing(groups: 3, fits: fits(room: 400)).search, .field)
        XCTAssertEqual(fold.standing(groups: 3, fits: fits(room: 160)).search, .folded, "opened no more")
    }
}
