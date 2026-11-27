// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A value inside a range, and words in a case, the same on every host.
@MainActor
final class ValueArithmeticTests: XCTestCase {
    /// A range's ends stand in order whichever the tree gave first; a step that does not move is 1.
    func testARangeStandsInOrderAndAStepMoves() {
        XCTAssertTrue(ValueArithmetic.range(10, 2) == (2, 10))
        XCTAssertTrue(ValueArithmetic.range(2, 10) == (2, 10))
        XCTAssertEqual(ValueArithmetic.step(0.25), 0.25)
        XCTAssertEqual([0, -1, .nan, .infinity].map(ValueArithmetic.step), [1, 1, 1, 1])
        XCTAssertEqual(ValueArithmetic.step(nil), 1, "a step the tree gives none is 1")
    }

    /// A range stands where every toolkit counts it: its ends within half the reach of a 32-bit float, so its span is
    /// a number to each - a range wider stands at that reach.
    func testARangeStandsWhereEveryToolkitCountsIt() {
        let reach = Double(Float.greatestFiniteMagnitude) / 2
        XCTAssertTrue(ValueArithmetic.range(1e300, 1) == (1, reach))
        XCTAssertTrue(ValueArithmetic.range(-.greatestFiniteMagnitude, .greatestFiniteMagnitude) == (-reach, reach))
        let (lower, upper) = ValueArithmetic.range(-1e300, 1e300)
        XCTAssertTrue(Float(upper - lower).isFinite, "a span a float holds")
        XCTAssertTrue(ValueArithmetic.range(-1e30, 1e30) == (-1e30, 1e30), "a range within it as it is")
    }

    /// The ends of a range the tree gives none are its control's: a slider's a share, 0 to 1; a stepper's a count,
    /// 0 to 100 - and the tree's where it gives one.
    func testARangesEndsTheTreeLeavesOutAreItsControls() {
        XCTAssertTrue(ValueArithmetic.ends(of: .slider, minimum: nil, maximum: nil) == (0, 1))
        XCTAssertTrue(ValueArithmetic.ends(of: .stepper, minimum: nil, maximum: nil) == (0, 100))
        XCTAssertTrue(ValueArithmetic.ends(of: .stepper, minimum: -5, maximum: nil) == (-5, 100))
        XCTAssertTrue(ValueArithmetic.ends(of: .slider, minimum: nil, maximum: 11) == (0, 11))
    }

    /// A control of a range is written the tree's value where the tree changed it or an end - a range widened over a
    /// value the control stood clamped at shows it - and otherwise keeps the one it shows.
    func testARangeThatMovesTakesTheTreesValue() {
        func written(changed: Set<PropertyKey>, tree: Double?) -> Double {
            let values = ElementValues<SliderContract>(changed: changed) { key in
                key == RangeElementContract.value.token ? tree.map { .number($0) } : nil
            }
            return values.written(
                RangeElementContract.value, within: [RangeElementContract.minimum, RangeElementContract.maximum], standing: 10)
        }

        XCTAssertEqual(written(changed: [RangeElementContract.minimum.token], tree: 25), 25, "the range moved")
        XCTAssertEqual(written(changed: [RangeElementContract.value.token], tree: 25), 25, "the value changed")
        XCTAssertEqual(written(changed: [], tree: 25), 10, "nothing the tree changed: the hand on the control stays")
        XCTAssertEqual(written(changed: [RangeElementContract.maximum.token], tree: nil), 10, "no value in the tree")
    }

    /// A share of work past an end stands at that end; one that is no number stands at the start.
    func testAShareOfWorkStandsInsideItsEnds() {
        XCTAssertEqual([0.5, 1.5, -1, .nan].map(ValueArithmetic.share), [0.5, 1, 0, 0])
    }

    /// A value is held inside its range: one past an end stands at that end, one that is no number at the lower.
    func testAValueIsHeldInsideItsRange() {
        XCTAssertEqual([5.0, 15, -1, .nan, .infinity].map { ValueArithmetic.clamped($0, lower: 0, upper: 10) },
                       [5, 10, 0, 0, 10])
    }

    /// A slider's key moves a hundredth of its range, a page a tenth.
    func testASlidersStepsAreShareOfItsRange() {
        XCTAssertTrue(ValueArithmetic.sliderSteps(lower: 0, upper: 200) == (2, 20))
    }

    /// A stepped number is written with as many decimals as its step and its range take, and no more than six.
    func testANumberTakesTheDecimalsItsStepTakes() {
        XCTAssertEqual(ValueArithmetic.decimals(of: [1, 0, 10, 3]), 0)
        XCTAssertEqual(ValueArithmetic.decimals(of: [0.25, 0, 1, 0.5]), 2)
        XCTAssertEqual(ValueArithmetic.decimals(of: [0.1, 0, 1, .nan]), 1)
        XCTAssertEqual(ValueArithmetic.decimals(of: [1.0 / 3]), 6)
    }

    /// A stepper shows its steps alone: on its way, the step of its destination's nearest where the movement
    /// stands, between there and the destination; at rest, its value - written as exactly as its step and its
    /// destination are.
    func testAStepperShowsTheStepsOfItsDestination() {
        func shown(
            _ value: Double, _ destination: Double, step: Double = 1, _ lower: Double = 0, _ upper: Double = 30
        ) -> Double {
            ValueArithmetic.stepped(value, toward: destination, step: step, lower: lower, upper: upper)
        }
        XCTAssertEqual(shown(24.999999999989246, 25), 25, "the last approach shows the destination")
        XCTAssertEqual(shown(4, 25), 4, "where it set out")
        XCTAssertEqual(shown(4.3, 25), 5, "the next step on its way, never 4.3")
        XCTAssertEqual(shown(2, 5.2, step: 2, 0, 10), 3.2, "a step of the destination's own, never behind the start")
        XCTAssertEqual(shown(5.5, 5.2, step: 2, 0, 10), 5.2, "never past where it lands")
        XCTAssertEqual(shown(5.2, 5.2, step: 2, 0, 10), 5.2, "at rest, the value itself")
        XCTAssertEqual(shown(0.30000000000000004, 0.1, step: 0.1, 0, 1), 0.3)
        XCTAssertEqual(shown(31, 25, 20, 30), 30, "on its way down, within the range")
        XCTAssertEqual(shown(.nan, 25, 20, 30), 25)
    }

    /// Words stand as written, or in one case throughout.
    func testWordsTakeTheirCase() {
        XCTAssertEqual(TextCase.uppercase.applied(to: "Mixed Words"), "MIXED WORDS")
        XCTAssertEqual(TextCase.lowercase.applied(to: "Mixed Words"), "mixed words")
        XCTAssertEqual(TextCase.none.applied(to: "Mixed Words"), "Mixed Words")
    }

    /// A stepper's step moves down only above the range's lower end and up only below its upper: at an end, the
    /// button of that way stands disabled.
    func testAStepMovesOnlyAwayFromTheRangesEnd() {
        XCTAssertTrue(ValueArithmetic.stepsWay(0, lower: 0, upper: 10) == (false, true))
        XCTAssertTrue(ValueArithmetic.stepsWay(5, lower: 0, upper: 10) == (true, true))
        XCTAssertTrue(ValueArithmetic.stepsWay(10, lower: 0, upper: 10) == (true, false))
    }

    /// A stepper's one step moves a whole step down or up, and stops at the range's end.
    func testAStepMovesAWholeStepAndStopsAtTheEnd() {
        XCTAssertEqual(ValueArithmetic.step(from: 4, up: true, step: 2, lower: 0, upper: 10), 6)
        XCTAssertEqual(ValueArithmetic.step(from: 4, up: false, step: 2, lower: 0, upper: 10), 2)
        XCTAssertEqual(ValueArithmetic.step(from: 9, up: true, step: 2, lower: 0, upper: 10), 10, "at the end")
        XCTAssertEqual(ValueArithmetic.step(from: 0, up: false, step: 2, lower: 0, upper: 10), 0)
        XCTAssertEqual(ValueArithmetic.step(from: 3, up: true, step: 0, lower: 0, upper: 10), 4, "a step that moves")
    }

    /// A step lands on the decimals of its step and of the value it left: what binary arithmetic adds up to is held
    /// there, and a number typed with more decimals than those keeps them.
    func testAStepLandsOnItsDecimals() {
        XCTAssertEqual(ValueArithmetic.step(from: 0.2, up: true, step: 0.1, lower: 0, upper: 1), 0.3)
        XCTAssertEqual(ValueArithmetic.step(from: 0.7, up: false, step: 0.1, lower: 0, upper: 1), 0.6)
        XCTAssertEqual(ValueArithmetic.landed(0.2 + 0.1, from: 0.2, step: 0.1), 0.3)
        XCTAssertEqual(ValueArithmetic.landed(0.25 + 0.1, from: 0.25, step: 0.1), 0.35)
        XCTAssertEqual(ValueArithmetic.landed(0.123, from: 0.2, step: 0.1), 0.123, "typed, it stands as typed")
        XCTAssertEqual(ValueArithmetic.landed(7, from: 6, step: 1), 7)
    }
}
