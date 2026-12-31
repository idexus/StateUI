// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUIHost
import XCTest

/// One bar holds a search's field at a time, whichever order the bars show themselves in.
/// Design: docs/design/host/pages.md#a-bars-search
@MainActor
final class BarHeldSearchTests: XCTestCase {
    private final class Field: BarHeldSearch {
        weak var holder: (any SearchHolding)?
    }

    /// A bar that says what it let go of, and who held the field then.
    private final class Bar: SearchHolding {
        let field: Field
        var heldAsItLetGo: [Bool] = []

        init(_ field: Field) { self.field = field }

        func letGoOfSearch() { heldAsItLetGo.append(field.holder != nil) }
    }

    /// THE BAR BEFORE LETS GO FIRST, ONCE: as another takes the field no bar holds it; the bar holding it takes it
    /// again with nobody letting go.
    func testTheBarBeforeLetsGoBeforeTheNextHolds() {
        let field = Field()
        let (top, foot) = (Bar(field), Bar(field))
        field.stands(on: top)
        field.stands(on: top)
        XCTAssertTrue(field.holder === top)

        field.stands(on: foot)
        XCTAssertEqual(top.heldAsItLetGo, [false])
        XCTAssertEqual(foot.heldAsItLetGo, [])
        XCTAssertTrue(field.holder === foot)
    }

    /// A BAR SHOWN LATER WITH NO SEARCH TAKES NOTHING FROM THE BAR THAT HOLDS IT.
    func testABarThatLostTheSearchTakesNothingAway() {
        let field = Field()
        let (top, foot) = (Bar(field), Bar(field))
        field.stands(on: top)
        field.stands(on: foot)
        field.leaves(top)
        XCTAssertTrue(field.holder === foot)
        field.leaves(foot)
        XCTAssertNil(field.holder)
    }
}
