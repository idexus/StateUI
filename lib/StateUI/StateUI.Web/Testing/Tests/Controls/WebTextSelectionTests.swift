// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A text selection crosses whole where a count is thirty-two bits wide, as it is in a page.
@MainActor
final class WebTextSelectionTests: XCTestCase {
    func testASelectionCrossesWholeWhereACountIsThirtyTwoBitsWide() {
        let selection = TextSelection(start: 2, count: 3)

        XCTAssertEqual(selection.memberValue.numbers, [2, 3])
        XCTAssertEqual(TextSelection(memberValue: selection.memberValue), selection)
        XCTAssertEqual(TextSelection(carried: selection.carried), selection)
        XCTAssertEqual(TextSelection(start: 0, count: .max).memberValue.numbers?.first, 0)
    }
}
