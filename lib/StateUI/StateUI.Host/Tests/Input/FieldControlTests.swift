// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost

/// Which native control stands for a field of one line: the secure field over either kind while its words are
/// hidden, and the kind's own again once they show.
final class FieldControlTests: XCTestCase {
    func testAFieldShowingItsWordsStandsAsItsKind() {
        XCTAssertEqual(FieldControl.standing(for: TextFieldContract.nodeType, hidden: false), .plain)
        XCTAssertEqual(FieldControl.standing(for: SearchFieldContract.nodeType, hidden: false), .search)
    }

    func testAFieldHidingItsWordsStandsAsTheSecureFieldWhateverItsKind() {
        XCTAssertEqual(FieldControl.standing(for: TextFieldContract.nodeType, hidden: true), .secure)
        XCTAssertEqual(FieldControl.standing(for: SearchFieldContract.nodeType, hidden: true), .secure)
    }

    /// Hidden and shown again, a search field is the search field again, never the plain one.
    func testASearchFieldShownAgainIsTheSearchFieldAgain() {
        let after = [false, true, false].map { FieldControl.standing(for: SearchFieldContract.nodeType, hidden: $0) }
        XCTAssertEqual(after, [.search, .secure, .search])
    }
}
