// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CapacityKit
import XCTest

final class CapacityTests: XCTestCase {
    func testLimitDoesNotClipTheAmount() {
        var reading = Capacity(used: 4950, limit: 5000)
        XCTAssertEqual(reading.fraction, 0.99)
        reading.used += 750
        XCTAssertEqual(reading.fraction, 1.14)
        reading.limit = 5700
        XCTAssertEqual(reading.fraction, 1)
        XCTAssertEqual(Capacity(used: 0, limit: 1).fraction, 0)
    }

    func testOnlyDefinedFractionsReachTheDrawing() {
        for limit in [0, -1, .nan, .infinity, Double.leastNonzeroMagnitude] {
            XCTAssertNil(Capacity(used: 50, limit: limit).fraction)
        }
        for amount in [-1, Double.nan, .infinity] {
            XCTAssertNil(Capacity(used: amount, limit: 1).fraction)
        }
    }

    func testChannelKeepsBothValuesInOrder() {
        let reading = Capacity(used: 120, limit: 80)
        XCTAssertEqual(Capacity.lanes, 2)
        XCTAssertEqual(reading.carried, .lanes([120, 80]))
        XCTAssertEqual(Capacity(carried: reading.carried), reading)
        XCTAssertNil(Capacity(carried: .lanes([1])))
        XCTAssertNil(Capacity(carried: .lanes([1, 2, 3])))
    }
}
