// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A spacer's preferred lengths: written on the spacer or in a style of spacers, and read by their keys.
@MainActor
final class SpacerPropertiesTests: XCTestCase {
    /// The spacer and a style of spacers write the same members.
    func testASpacerAndItsStyleWriteItsPreferredLengths() {
        let style = Style<Spacer>().preferredWidth(24).preferredHeight(8).erased
        XCTAssertEqual(style.target, "Spacer")
        XCTAssertEqual(style.properties["preferredWidth"], .number(24))
        XCTAssertEqual(style.properties["preferredHeight"], .number(8))

        let node = Spacer().preferredWidth(24).preferredHeight(8).node
        XCTAssertEqual(node.properties["preferredWidth"], .number(24))
        XCTAssertEqual(node.properties["preferredHeight"], .number(8))
    }

    /// A spacer is read as it shows its preferred lengths, each key naming its member.
    func testASpacersKeysNameItsPreferredLengths() {
        let keys = SampleKeys<Spacer>()
        XCTAssertEqual(keys.preferredWidth.property, SpacerContract.preferredWidth.token)
        XCTAssertEqual(keys.preferredHeight.property, SpacerContract.preferredHeight.token)
        XCTAssertEqual(keys.preferredWidth.reading(.number(12)), 12)
    }
}
