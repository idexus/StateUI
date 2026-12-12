// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
import StateUI
import StateUITesting

@MainActor
final class FocusWithinTests: XCTestCase {
    func testMovingInsideAPanelReportsOnlyItsEntryAndExit() async throws {
        var changed: [Bool] = []
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                Grid {
                    TextField("First").accessibilityIdentifier("first")
                    TextField("Second").accessibilityIdentifier("second")
                }
                .onFocusWithinChanged { changed.append($0) }
                TextField("Outside").accessibilityIdentifier("outside")
            }
        }
        try await window.element("first").perform(.focus)
        try await window.element("second").perform(.focus)
        try await window.element("outside").perform(.focus)
        XCTAssertEqual(changed, [true, false])
        try await window.close()
    }
}
