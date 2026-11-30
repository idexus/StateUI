// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUIStackViewTests: XCTestCase {
    func testAWrappingStackMeasuresEachHeightOfferedByItsPanel() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                Stack(.vertical) {
                    Rectangle().width(40).height(20)
                    Rectangle().width(40).height(30)
                    Rectangle().width(40).height(12)
                }
                .wraps(true)
                .spacing(8)
            }
            let stack = try XCTUnwrap(host.views(WinUIStackView.self).first)
            XCTAssertEqual(stack.naturalSize(width: 88, height: 58), Size(width: 88, height: 58))
            XCTAssertEqual(stack.naturalSize(width: 88), Size(width: 40, height: 78))
            XCTAssertEqual(stack.naturalSize(width: 88, height: 58), Size(width: 88, height: 58))
        }
    }
}
