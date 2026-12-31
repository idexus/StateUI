// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUIHost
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

    /// A toggle's words stand in the Mac's own font where the tree says none, and a font said larger stands them
    /// larger, the control measured anew, in every form - a toggle button wider, its push bezel of one height as a
    /// button's is.
    @MainActor
    func testAToggleSaysItsWordsInTheMacsFontUnlessToldAnother() {
        let plain = NSFont.systemFont(ofSize: NSFont.systemFontSize), large = NSFont.systemFont(ofSize: 28)

        let toggle = AppKitSwitchView()
        toggle.apply(toggled: false, enabled: true, text: "Grid", textColor: nil)
        XCTAssertEqual(toggle.caption.font, plain)
        let switchHeight = toggle.intrinsicContentSize.height
        toggle.apply(toggled: false, enabled: true, text: "Grid", textColor: nil, font: large)
        XCTAssertEqual(toggle.caption.font?.pointSize, 28)
        XCTAssertGreaterThan(toggle.intrinsicContentSize.height, switchHeight, "a switch")

        let box = AppKitCheckBoxView()
        box.apply(checked: false, enabled: true, tint: nil, text: "Grid", textColor: nil)
        XCTAssertEqual(box.font, plain)
        let boxHeight = box.intrinsicContentSize.height
        box.apply(checked: false, enabled: true, tint: nil, text: "Grid", textColor: nil, font: large)
        XCTAssertGreaterThan(box.intrinsicContentSize.height, boxHeight, "a check box")

        let button = AppKitToggleButtonView()
        let face = ToggleFace<NSImage>(said: nil, form: .button, hasText: true)
        button.apply(on: false, enabled: true, tint: nil, text: "Grid", textColor: nil, font: nil, face: face)
        XCTAssertEqual(button.font, plain)
        let buttonWidth = button.intrinsicContentSize.width
        button.apply(on: false, enabled: true, tint: nil, text: "Grid", textColor: nil, font: large, face: face)
        XCTAssertGreaterThan(button.intrinsicContentSize.width, buttonWidth, "a toggle button")
    }
}

#endif
