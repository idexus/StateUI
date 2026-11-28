// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIConformance
import XCTest

/// An ability as a driver names it, taken apart into its act and the element it bears on.
final class AbilityTests: XCTestCase {
    /// An act is done on an element: "tap on Text" taps a Text.
    func testAnActNamesTheElementItIsDoneOn() {
        XCTAssertEqual(Ability("tap on Text").act, "tap")
        XCTAssertEqual(Ability("tap on Text").element, "Text")
        XCTAssertEqual(Ability("activate on an item of ItemsView").element, "an item of ItemsView")
    }

    /// A read is of an element - "read background of Surface" reads a Surface - and stays whole as its act; a read
    /// of no element bears on none.
    func testAReadNamesTheElementItIsOf() {
        XCTAssertEqual(Ability("read background of Surface").act, "read background of Surface")
        XCTAssertEqual(Ability("read background of Surface").element, "Surface")
        XCTAssertEqual(Ability("read the bar at the foot of Page").element, "Page")
        XCTAssertEqual(Ability("read what was launched").element, "")
    }
}
