// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
import XCTest

final class ThresholdsTests: XCTestCase {
    func testTheIntervalStopsAtADifferentValueAndIncludesItsLowerBound() {
        let rule = Thresholds(0).from(0, 1).from(240, 1).from(480, 2).from(500, 2).from(680, 1)
        XCTAssertEqual(rule.interval(at: 0), 0..<480)
        XCTAssertEqual(rule.interval(at: 479.9), 0..<480)
        XCTAssertEqual(rule.interval(at: 480), 480..<680)
        XCTAssertEqual(rule.interval(at: 520), 480..<680)
        XCTAssertEqual(rule.interval(at: 680), 680..<Double.infinity)
        XCTAssertEqual(rule.map { _ in 1 }.interval(at: 520), (-Double.infinity)..<Double.infinity)
    }

    func testSignedThresholdsKeepTheirOrderAndIdentityAcrossTheHostBoundary() {
        let rule = Thresholds(0).from(4, 3).from(-5, 1).from(-10, 4).from(-10, 2)
        XCTAssertEqual(rule.value(at: -11), 0)
        XCTAssertEqual(rule.value(at: -10), 2)
        XCTAssertEqual(rule.value(at: -5), 1)
        XCTAssertEqual(rule.value(at: 4), 3)
        XCTAssertEqual(rule.value(at: .nan), 0)
        XCTAssertEqual(rule.interval(at: -8), -10 ..< -5)
        XCTAssertEqual(rule.map { $0 * 2 }.value(at: -5), 2)
        XCTAssertEqual(Thresholds<Int>(memberValue: rule.memberValue), rule)
        for invalid in [Double.nan, -.infinity, .infinity, -10, -11] {
            let input: MemberValue = .values([.nothing, .number(1), .number(-10), .number(2), .number(invalid), .number(3)])
            XCTAssertNil(Thresholds<Int>(memberValue: input))
        }
    }

    func testMapConvertsStoredAnswersOnceAndLookupSelectsOneResult() {
        let sideBySide = Thresholds(false).from(480, true)
        var calls: [Bool] = []
        let secondRow: Thresholds<Int> = sideBySide.map { across in
            calls.append(across)
            return across ? 0 : 1
        }
        XCTAssertEqual(calls, [false, true])
        XCTAssertEqual(secondRow, Thresholds(1).from(480, 0))
        XCTAssertEqual([479.0, 480, 500, 300].map { secondRow.value(at: $0) }, [1, 0, 0, 1])
        XCTAssertEqual(calls, [false, true])
    }

    func testOneChoiceAtEachInclusiveThreshold() {
        let rule = Thresholds(1).from(910, 3).from(640, 7).from(640, 2)
        XCTAssertEqual(rule, Thresholds(1).from(640, 2).from(910, 3))
        XCTAssertEqual(rule.value(at: 639.99), 1)
        XCTAssertEqual(rule.value(at: 640), 2)
        XCTAssertEqual(rule.value(at: 910), 3)
        XCTAssertEqual(rule.value(at: .infinity), 1)
        XCTAssertEqual(rule.map { $0 * 6 }.value(at: 700), 12)
        XCTAssertEqual(Thresholds<Int>(memberValue: rule.memberValue), rule)
        XCTAssertEqual(Thresholds(4).memberValue, 4.memberValue)
        XCTAssertEqual(rule.from(.infinity, 0).from(.nan, 8), rule)
    }

    func testMotionVectorRequiresExactlyItsOwnFiniteCoordinates() {
        XCTAssertNil(MotionVector<0>([]))
        XCTAssertNil(MotionVector<2>([1]))
        XCTAssertNil(MotionVector<2>([.nan, 4]))
        XCTAssertEqual(MotionVector<2>(carried: .lanes([2, 4]))?.values, [2, 4])
    }
}
