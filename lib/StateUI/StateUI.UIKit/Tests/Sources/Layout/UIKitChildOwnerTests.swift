// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

/// One view stands in one layout: the layout taking it has the one it stood in let it go.
@MainActor
final class UIKitChildOwnerTests: XCTestCase {
    /// A VIEW ANOTHER LAYOUT TAKES STAYS THERE: the layout it stood in lets it go, and laying itself out again takes
    /// nothing back - as a page's bar passes from the page that showed it to the page shown now.
    func testAViewAnotherLayoutTakesStaysThere() {
        let (former, taking) = (UIKitLayoutView(), UIKitLayoutView())
        let bar = UIView()
        former.setItems([UIKitLayoutChild(view: bar)])
        XCTAssertTrue(bar.superview === former)

        taking.setItems([UIKitLayoutChild(view: bar)])
        XCTAssertTrue(bar.superview === taking, "the layout taking it holds it")
        XCTAssertTrue(former.items.isEmpty, "the one it stood in let it go")
        for _ in 0..<3 {
            former.layoutSubviews()
            XCTAssertTrue(bar.superview === taking, "the former takes nothing back as it lays itself out")
            taking.layoutSubviews()
        }
    }
}
