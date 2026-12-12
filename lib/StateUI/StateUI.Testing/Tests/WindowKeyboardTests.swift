// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUITesting

@MainActor
final class WindowKeyboardTests: XCTestCase {
    struct Page: View {
        @Environment(\.window) private var window

        var body: some View {
            Text(window.isOnScreenKeyboardVisible ? "Covered" : "Clear").accessibilityIdentifier("state")
        }
    }

    func testTheWindowSessionTracksItsOwnKeyboard() async throws {
        let window = try await TestWindow(motionLaw: .none) { Page() }
        let mount = try XCTUnwrap(window.root?.first(type: WindowContract.nodeType))
        let status = try window.element("state")
        XCTAssertEqual(try status.value(TextElementContract.text), "Clear")
        mount.reportOnScreenKeyboard(true)
        try await window.flush()
        XCTAssertEqual(try status.value(TextElementContract.text), "Covered")
        mount.reportOnScreenKeyboard(false)
        try await window.flush()
        XCTAssertEqual(try status.value(TextElementContract.text), "Clear")
        try await window.close()
    }
}
