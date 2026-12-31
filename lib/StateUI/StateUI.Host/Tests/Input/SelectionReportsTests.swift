// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost

/// A field's selection is told as its user moves it: held to the words, once, after the words where typing moved
/// it, and never where the program wrote it or a composition is under way.
final class SelectionReportsTests: XCTestCase {
    private let words = "A👩🏽‍💻B"

    func testASelectionIsHeldToTheWordsWithNoSumOfTwoNumbers() {
        XCTAssertEqual(
            InputWordsArithmetic.heldSelection(TextSelection(start: 1, count: .max), in: words),
            TextSelection(start: 1, count: 2))
        XCTAssertEqual(
            InputWordsArithmetic.heldSelection(TextSelection(start: .max, count: .max), in: words),
            TextSelection(start: 3))
        XCTAssertEqual(InputWordsArithmetic.heldSelection(TextSelection(start: -4, count: -1), in: words), TextSelection())
        XCTAssertEqual(InputWordsArithmetic.heldSelection(TextSelection(start: 2, count: 5), in: ""), TextSelection())
    }

    /// The characters a reader counts, in a toolkit's units and back: an end inside a character takes it whole.
    func testASelectionCrossesInAToolkitsUnitsAndBack() {
        let units = InputWordsArithmetic.utf16Selection(start: 1, length: 1, in: words)
        XCTAssertEqual(units.start, 1)
        XCTAssertEqual(units.length, "👩🏽‍💻".utf16.count)
        let inside = InputWordsArithmetic.characterSelection(utf16Start: 2, length: 2, in: words)
        XCTAssertEqual(inside.start, 1, "a start inside the character is its beginning")
        XCTAssertEqual(inside.length, 1, "and an end inside it is past it")
        let caret = InputWordsArithmetic.characterSelection(utf16Start: 1 + "👩🏽‍💻".utf16.count, length: 0, in: words)
        XCTAssertEqual(caret.start, 2)
        XCTAssertEqual(caret.length, 0)
    }

    func testAUsersSelectionIsToldOnce() {
        var reports = SelectionReports()
        reports.wordsWritten(words)

        XCTAssertEqual(
            reports.moved(to: TextSelection(start: 1, count: 1), in: words, writing: false, composing: false),
            TextSelection(start: 1, count: 1))
        XCTAssertNil(reports.moved(to: TextSelection(start: 1, count: 1), in: words, writing: false, composing: false))
        XCTAssertEqual(
            reports.moved(to: TextSelection(start: 9), in: words, writing: false, composing: false),
            TextSelection(start: 3), "held to the words")
    }

    func testWhatTheProgramWroteIsNotToldBack() {
        var reports = SelectionReports()
        reports.wordsWritten(words)

        XCTAssertNil(reports.moved(to: TextSelection(start: 2), in: words, writing: true, composing: false))
        reports.applied(TextSelection(start: 2), in: words)
        XCTAssertNil(
            reports.moved(to: TextSelection(start: 2), in: words, writing: false, composing: false),
            "the toolkit saying what the tree wrote")
        XCTAssertEqual(
            reports.moved(to: TextSelection(start: 1), in: words, writing: false, composing: false),
            TextSelection(start: 1), "the user moving it after")
    }

    /// Typing moves the caret before the field has told its new words: the selection waits for them, and is told
    /// after them.
    func testTypingTellsTheWordsThenTheSelection() {
        var reports = SelectionReports()
        reports.wordsWritten("Ad")

        XCTAssertNil(
            reports.moved(to: TextSelection(start: 3), in: "Ada", writing: false, composing: false),
            "the words are not told yet")
        XCTAssertEqual(reports.wordsTold("Ada", selection: TextSelection(start: 3), composing: false), TextSelection(start: 3))
        XCTAssertNil(reports.wordsTold("Ada", selection: TextSelection(start: 3), composing: false), "once")
    }

    func testACommittedCompositionReportsTheRangeAfterItsWordsOnlyOnce() {
        var reports = SelectionReports()
        reports.wordsWritten("A")
        let caret = TextSelection(start: 2)
        XCTAssertNil(reports.moved(to: caret, in: "A👩🏽‍💻", writing: false, composing: true))
        XCTAssertEqual(reports.wordsTold("A👩🏽‍💻", selection: caret, composing: false), caret)
        XCTAssertNil(reports.moved(to: caret, in: "A👩🏽‍💻", writing: false, composing: false))
    }

    /// Words told while an input method composes them say no selection - the caret inside marked words is the
    /// method's - and the selection after the words it commits is told once.
    func testWordsToldWhileComposingTellNoSelection() {
        var reports = SelectionReports()
        reports.wordsWritten("AB")
        XCTAssertEqual(reports.moved(to: TextSelection(start: 1), in: "AB", writing: false, composing: false),
                       TextSelection(start: 1))
        XCTAssertNil(reports.wordsTold("AかB", selection: TextSelection(start: 2), composing: true))
        XCTAssertNil(reports.moved(to: TextSelection(start: 2), in: "AかB", writing: false, composing: true))
        XCTAssertEqual(reports.wordsTold("A漢B", selection: TextSelection(start: 2), composing: false),
                       TextSelection(start: 2), "committed")
        XCTAssertNil(reports.moved(to: TextSelection(start: 2), in: "A漢B", writing: false, composing: false), "once")
    }

    /// A commit that keeps the composed words as they stand changes no words: the caret after them is told once, as
    /// the toolkit says it moved.
    func testACommitKeepingTheComposedWordsTellsTheCaretOnce() {
        var reports = SelectionReports()
        reports.wordsWritten("AB")
        XCTAssertNil(reports.wordsTold("AかB", selection: TextSelection(start: 2), composing: true))
        XCTAssertEqual(reports.moved(to: TextSelection(start: 2), in: "AかB", writing: false, composing: false),
                       TextSelection(start: 2))
        XCTAssertNil(reports.moved(to: TextSelection(start: 2), in: "AかB", writing: false, composing: false), "once")
    }

    /// The user's own words written back by the tree are the words the field holds: the selection told after them is
    /// not told again.
    func testTheUsersWordsWrittenBackTellTheSelectionNoMore() {
        var reports = SelectionReports()
        reports.wordsWritten("AB")
        XCTAssertEqual(reports.moved(to: TextSelection(start: 2), in: "AB", writing: false, composing: false),
                       TextSelection(start: 2))
        reports.wordsWritten("AB")
        XCTAssertNil(reports.wordsTold("AB", selection: TextSelection(start: 2), composing: false))
        XCTAssertNil(reports.moved(to: TextSelection(start: 2), in: "AB", writing: false, composing: false))
        reports.wordsWritten("Ada")
        XCTAssertEqual(reports.moved(to: TextSelection(start: 2), in: "Ada", writing: false, composing: false),
                       TextSelection(start: 2), "other words written: the next the toolkit says is told")
    }

    /// A composition given up, the words and the caret back as they were, tells nothing.
    func testACompositionGivenUpTellsNothing() {
        var reports = SelectionReports()
        reports.wordsWritten("AB")
        XCTAssertEqual(reports.moved(to: TextSelection(start: 1), in: "AB", writing: false, composing: false),
                       TextSelection(start: 1))
        XCTAssertNil(reports.wordsTold("AかB", selection: TextSelection(start: 2), composing: true))
        XCTAssertNil(reports.wordsTold("AB", selection: TextSelection(start: 1), composing: false))
    }

    func testACompositionUnderWayTellsNothing() {
        var reports = SelectionReports()
        reports.wordsWritten(words)

        XCTAssertNil(reports.moved(to: TextSelection(start: 1), in: words, writing: false, composing: true))
        XCTAssertEqual(
            reports.moved(to: TextSelection(start: 1), in: words, writing: false, composing: false),
            TextSelection(start: 1), "told as the composition ends")
    }
}
