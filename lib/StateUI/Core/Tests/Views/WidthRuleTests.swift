// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import XCTest

final class WidthRuleTests: XCTestCase {
    func testOneChoiceAtEachInclusiveThreshold() {
        let rule = ByWidth(1).from(910, 3).from(640, 7).from(640, 2)
        XCTAssertEqual(rule, ByWidth(1).from(640, 2).from(910, 3))
        XCTAssertEqual(rule.value(at: 639.99), 1)
        XCTAssertEqual(rule.value(at: 640), 2)
        XCTAssertEqual(rule.value(at: 910), 3)
        XCTAssertEqual(rule.value(at: .infinity), 1)
        XCTAssertEqual(rule.map { $0 * 6 }.value(at: 700), 12)
        XCTAssertEqual(ByWidth<Int>(memberValue: rule.memberValue), rule)
        XCTAssertEqual(ByWidth(4).memberValue, 4.memberValue)
        XCTAssertEqual(rule.from(-1, 0).from(.nan, 8), rule)
    }

    func testMotionVectorRequiresExactlyItsOwnFiniteCoordinates() {
        XCTAssertNil(MotionVector<0>([]))
        XCTAssertNil(MotionVector<2>([1]))
        XCTAssertNil(MotionVector<2>([.nan, 4]))
        XCTAssertEqual(MotionVector<2>(carried: .lanes([2, 4]))?.values, [2, 4])
    }
}
