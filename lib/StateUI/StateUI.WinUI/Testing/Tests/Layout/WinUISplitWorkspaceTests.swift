// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
import XCTest
@testable import StateUIWinUIDriver

/// A workspace the tree disables keeps the hand from itself alone: a control beside it still takes a press.
final class WinUISplitWorkspaceTests: XCTestCase {
    @MainActor
    private final class Count {
        var value = 0
    }

    func testAButtonBesideADisabledWorkspaceTakesItsPress() throws {
        let pressed = try onUIThread { () -> Int in
            let driver = WinUIDriver()
            let count = Count()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                Specimens.page("SplitWorkspace", [Write(EnabledElementContract.isEnabled, false)], beside: [
                    Button("Change").onClicked { count.value += 1 }.id("change"),
                ])
            }
            let change = try XCTUnwrap(tree.root?.first(id: .named("change")))
            try driver.perform(.activate, on: change)
            for _ in 0..<150 {
                guard count.value == 0 else { break }
                driver.step()
            }
            return count.value
        }
        XCTAssertEqual(pressed, 1, "the button beside the workspace takes the press")
    }
}
