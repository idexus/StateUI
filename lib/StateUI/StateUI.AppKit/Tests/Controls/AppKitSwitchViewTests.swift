// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitSwitchViewTests: XCTestCase {
    @MainActor
    func testStateWritesDoNotBecomeUserReports() {
        let toggle = AppKitSwitchView()
        var reports: [Bool] = []
        toggle.onToggled = { reports.append($0) }

        toggle.apply(toggled: true, enabled: true, text: "", textColor: nil)
        toggle.apply(toggled: false, enabled: false, text: "", textColor: nil)

        XCTAssertTrue(reports.isEmpty)
        XCTAssertEqual(toggle.state, .off)
        XCTAssertFalse(toggle.control.isEnabled)
    }

    @MainActor
    func testAUserFlipReportsTheSettledBooleanOnce() {
        let toggle = AppKitSwitchView()
        var reports: [Bool] = []
        toggle.onToggled = { reports.append($0) }
        toggle.apply(toggled: false, enabled: true, text: "", textColor: nil)

        toggle.toggleForTesting()

        XCTAssertEqual(reports, [true])
        XCTAssertEqual(toggle.state, .on)
    }

    @MainActor
    func testCheckBoxSeparatesStateWritesFromUserWrites() {
        let checkBox = AppKitCheckBoxView()
        var reports: [Bool] = []
        checkBox.onToggled = { reports.append($0) }

        checkBox.apply(checked: true, enabled: false, tint: .systemPurple, text: "", textColor: nil)
        XCTAssertTrue(reports.isEmpty)
        XCTAssertEqual(checkBox.state, .on)
        XCTAssertFalse(checkBox.isEnabled)
        XCTAssertEqual(checkBox.contentTintColor, .systemPurple)

        checkBox.apply(checked: false, enabled: true, tint: nil, text: "", textColor: nil)
        checkBox.toggleForTesting()
        XCTAssertEqual(reports, [true])
    }

    /// A check box's words out of sight leave its box at its start - where it stands beside them, not centered in its
    /// row as a picture standing alone is - and come back whole as they changed meanwhile.
    func testACheckBoxsWordsOutOfSightLeaveItsBoxAtItsStart() {
        let checkBox = AppKitCheckBoxView()
        let beside = checkBox.imagePosition
        checkBox.apply(checked: false, enabled: true, tint: nil, text: "Ruler", textColor: nil, wordsShown: false)
        XCTAssertEqual(checkBox.title, "", "no words in sight")
        XCTAssertEqual(checkBox.imagePosition, beside, "the box where it stands beside its words")
        checkBox.apply(checked: false, enabled: true, tint: .systemPurple, text: "Grid", textColor: nil, wordsShown: false)
        XCTAssertEqual(checkBox.attributedTitle.string, "", "tinted, no words either")

        checkBox.apply(checked: false, enabled: true, tint: nil, text: "Grid", textColor: nil, wordsShown: true)
        XCTAssertEqual(checkBox.title, "Grid", "its words beside its box again")
    }
}

#endif
