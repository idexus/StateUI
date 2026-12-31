// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import StateUITooling
import XCTest

final class AndroidLaunchTests: XCTestCase {
    /// A run wakes the device's screen before it starts the application - a key, no setting changed - so a device that
    /// dozed shows the activity it waits for; then it starts the activity, waited for.
    func testARunWakesTheDeviceBeforeItStarts() {
        let steps = AndroidLaunch.starting(
            package: "dev.app", activity: ".Main", on: "190a991d", switches: ["-e", "NAME", "'value'"])

        XCTAssertEqual(steps.map(\.arguments), [
            ["-s", "190a991d", "shell", "input", "keyevent", "KEYCODE_WAKEUP"],
            ["-s", "190a991d", "shell", "am", "start", "-W", "-n", "dev.app/.Main", "-e", "NAME", "'value'"],
        ])
        XCTAssertEqual(steps.map(\.limit), [.seconds(30), .seconds(120)])
    }
}
