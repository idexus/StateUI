// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

@MainActor
final class UIKitKeyboardGeometryTests: XCTestCase {
    func testTheWindowAndItsContentSeeTheDockedKeyboard() throws {
        let driver = UIKitDriver()
        _ = driver.start(clock: nil, reducesMotion: true) { Text("Keyboard") }
        defer { driver.close() }
        let window = try XCTUnwrap(driver.runtime?.roster.windows.first?.controller.window)
        let content = try XCTUnwrap(window.rootViewController?.view)
        for height in [240.0, 0.0] {
            try driver.standUnderKeyboard(height: height)
            driver.step()
            XCTAssertEqual(UIKitKeyboardPlace.height(over: window), height, accuracy: 1)
            XCTAssertEqual(UIKitKeyboardPlace.height(over: content), height, accuracy: 1)
        }
    }

    /// PAGES THAT WENT WAIT FOR NO KEYBOARD, though none ever showed: the next to follow finds none of them.
    func testFollowingAnotherPageForgetsPagesAlreadyGone() {
        let before = UIKitKeyboardPlace.followers.count
        for _ in 0..<100 {
            autoreleasepool {
                let view = UIView()
                UIKitKeyboardPlace.follow(view)
            }
        }
        let live = UIView()
        UIKitKeyboardPlace.follow(live)
        XCTAssertLessThanOrEqual(UIKitKeyboardPlace.followers.count,
                                 before + 1, "dead pages wait for no keyboard")
        withExtendedLifetime(live) {}
    }
}
