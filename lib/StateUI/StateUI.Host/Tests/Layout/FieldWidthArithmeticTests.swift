// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import XCTest

/// A field nothing sizes asks for twenty digits and its placeholder, the platform's own width standing where wider.
final class FieldWidthArithmeticTests: XCTestCase {
    func testAFieldIsAtLeastAsWideAsTwentyDigitsAndItsPlaceholder() {
        XCTAssertEqual(
            FieldWidthArithmetic.leastWords(placeholder: "Search every note"), [String(repeating: "0", count: 20),
                "Search every note"])
    }

    func testAFieldWithNoPlaceholderIsAtLeastTwentyDigitsWide() {
        XCTAssertEqual(FieldWidthArithmetic.leastWords(placeholder: nil), [String(repeating: "0", count: 20)])
        XCTAssertEqual(FieldWidthArithmetic.leastWords(placeholder: ""), [String(repeating: "0", count: 20)])
    }

    func testThePlatformsOwnWidthStandsWhereItIsWider() {
        XCTAssertEqual(FieldWidthArithmetic.width(own: 150, measured: [120], chrome: 12), 150)
        XCTAssertEqual(FieldWidthArithmetic.width(own: 2, measured: [120], chrome: 12), 132)
        XCTAssertEqual(FieldWidthArithmetic.width(own: nil, measured: [100, 140], chrome: 0), 140)
    }
}
