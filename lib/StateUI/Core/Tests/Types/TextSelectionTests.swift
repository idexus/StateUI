// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A text selection is a start and a count, neither below nought, crossing to a host as two numbers and back whole.
final class TextSelectionTests: XCTestCase {
    func testASelectionIsAStartAndACountNeitherBelowNought() {
        XCTAssertEqual(TextSelection(), TextSelection(start: 0, count: 0))
        XCTAssertEqual(TextSelection(start: -3, count: -1), TextSelection())
        XCTAssertEqual(TextSelection(start: 4).count, 0, "the caret alone")
    }

    func testASelectionCrossesAsTwoNumbersAndBack() {
        let selection = TextSelection(start: 2, count: 3)

        XCTAssertEqual(selection.memberValue.numbers, [2, 3])
        XCTAssertEqual(TextSelection(memberValue: selection.memberValue), selection)
        XCTAssertEqual(TextSelection(carried: selection.carried), selection)
        XCTAssertNil(TextSelection(memberValue: .numbers([1])), "one number is no selection")
        XCTAssertNil(TextSelection(memberValue: .string("2,3")))
    }

    /// A count as large as a program may write - "to the end" - crosses as a number that carries it whole, and
    /// comes back a count a field holds to its words.
    func testACountPastWhatANumberCarriesCrossesHeld() {
        let all = TextSelection(start: 0, count: .max)

        XCTAssertEqual(all.memberValue.numbers, [0, 9_007_199_254_740_992])
        XCTAssertEqual(TextSelection(memberValue: all.memberValue)?.start, 0)
        XCTAssertGreaterThan(TextSelection(memberValue: all.memberValue)?.count ?? 0, 1_000_000)
    }

    @MainActor
    func testTheModifierWritesTheSelectionAndBindsItBothWays() {
        let written = TextField("Ada").selection(TextSelection(start: 1, count: 2)).node
        XCTAssertEqual(written.properties[.selection]?.numbers, [1, 2])

        let state = State(wrappedValue: TextSelection(start: 3))
        let bound = TextEditor("Ada").selection(state.projectedValue).node
        XCTAssertEqual(bound.driven[.selection]?.direction, .inOut)
    }
}
