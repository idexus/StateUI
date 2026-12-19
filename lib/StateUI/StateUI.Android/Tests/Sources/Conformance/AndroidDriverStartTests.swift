// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
import XCTest

/// Each case the driver starts stands in touch mode, the state a finger leaves: a key sent from outside the test - a
/// walk's - takes the whole system out of it, and there a focus taken away comes back.
final class AndroidDriverStartTests: XCTestCase {
    static var allTests: [(String, (AndroidDriverStartTests) -> () throws -> Void)] {
        [("testACaseStartsInTouchMode", testACaseStartsInTouchMode)]
    }

    func testACaseStartsInTouchMode() throws {
        onMainActor {
            TestWindow.touchMode(false)
            defer { TestWindow.touchMode(true) }
            let driver = AndroidDriver()
            defer { driver.close() }
            XCTAssertFalse(TestWindow.inTouchMode, "a key left the window out of touch mode")

            _ = driver.start(clock: nil, reducesMotion: true) { Text("Page") }
            XCTAssertTrue(TestWindow.inTouchMode, "the case stands in touch mode")
        }
    }
}
