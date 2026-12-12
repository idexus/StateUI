// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// Words on the way: laid out once for where their box is bound, standing in the box as it stands by their anchor.
final class WordsOnTheWayTests: XCTestCase {
    /// An alignment's anchor: the start 0, the middle a half, the end 1 - the start the right where words read right to
    /// left.
    func testAnAlignmentsAnchorStandsAtItsSideOfTheBox() {
        XCTAssertEqual(WordsOnTheWay.anchor(.start, direction: .leftToRight), 0)
        XCTAssertEqual(WordsOnTheWay.anchor(.center, direction: .leftToRight), 0.5)
        XCTAssertEqual(WordsOnTheWay.anchor(.end, direction: .leftToRight), 1)
        XCTAssertEqual(WordsOnTheWay.anchor(.start, direction: .rightToLeft), 1)
        XCTAssertEqual(WordsOnTheWay.anchor(.center, direction: .rightToLeft), 0.5)
        XCTAssertEqual(WordsOnTheWay.anchor(.end, direction: .rightToLeft), 0)
    }

    /// Words wider than the box stand past its edges as their anchor says - centered past both, at the start past the
    /// end, at the end past the start - which the box cuts; words narrower stand inside it the same way.
    func testWordsStandInTheBoxByTheirAnchor() {
        let words = Size(width: 132, height: 18)
        let narrow = Size(width: 70, height: 18)
        XCTAssertEqual(WordsOnTheWay.frame(box: narrow, words: words, anchor: .middle), Rect(x: -31, y: 0, width: 132, height: 18))
        XCTAssertEqual(WordsOnTheWay.frame(box: narrow, words: words, anchor: .init(across: 0, down: 0)), Rect(x: 0, y: 0, width: 132, height: 18))
        XCTAssertEqual(WordsOnTheWay.frame(box: narrow, words: words, anchor: .init(across: 1, down: 0)), Rect(x: -62, y: 0, width: 132, height: 18))
        let wide = Size(width: 200, height: 18)
        XCTAssertEqual(WordsOnTheWay.frame(box: wide, words: words, anchor: .init(across: 0.5, down: 0)), Rect(x: 34, y: 0, width: 132, height: 18))
        XCTAssertEqual(WordsOnTheWay.frame(box: wide, words: words, anchor: .init(across: 1, down: 0)), Rect(x: 68, y: 0, width: 132, height: 18))
    }

    /// Down the box alike: three lines in a box one line tall stand at its top, across its middle or at its foot.
    func testWordsStandDownTheBoxByTheirAnchor() {
        let lines = Size(width: 100, height: 45)
        let box = Size(width: 100, height: 15)
        XCTAssertEqual(WordsOnTheWay.frame(box: box, words: lines, anchor: .init(across: 0, down: 0)).y, 0)
        XCTAssertEqual(WordsOnTheWay.frame(box: box, words: lines, anchor: .init(across: 0, down: 0.5)).y, -15)
        XCTAssertEqual(WordsOnTheWay.frame(box: box, words: lines, anchor: .init(across: 0, down: 1)).y, -30)
    }

    /// An anchor on its way between two alignments stands the words between their two places - the box standing still.
    func testAnAnchorOnItsWayStandsTheWordsBetween() {
        let box = Size(width: 200, height: 18)
        let words = Size(width: 100, height: 18)
        XCTAssertEqual(WordsOnTheWay.frame(box: box, words: words, anchor: .init(across: 0, down: 0)).x, 0)
        XCTAssertEqual(WordsOnTheWay.frame(box: box, words: words, anchor: .init(across: 0.25, down: 0)).x, 25)
        XCTAssertEqual(WordsOnTheWay.frame(box: box, words: words, anchor: .init(across: 0.5, down: 0)).x, 50)
    }
}
