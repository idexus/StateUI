// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@testable import StateUIWeb
import XCTest

/// A time field writes its seconds, and steps by them, while its time has some.
@MainActor
final class WebTimePickerViewTests: XCTestCase {
    func testATimeWithSecondsStepsBySeconds() {
        var told: [ClockTime] = []
        let picker = WebTimePickerView()
        picker.onSelectionChanged = { told.append($0) }
        defer { picker.release() }

        picker.setTime(ClockTime(hour: 7, minute: 30))
        XCTAssertEqual(WebPage.value(of: picker.node), "07:30")
        XCTAssertNil(WebPage.attribute(of: picker.node, "step"))

        WebPage.enter("06:45:30", into: picker.node)
        XCTAssertEqual(told, [ClockTime(hour: 6, minute: 45, second: 30)])
        XCTAssertEqual(WebPage.attribute(of: picker.node, "step"), "1", "a time the user typed steps as one written")
    }
}
