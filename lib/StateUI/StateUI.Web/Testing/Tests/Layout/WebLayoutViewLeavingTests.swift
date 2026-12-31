// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A child let go of before its layout arranges again - a page popped off a stack - is left alone.
@MainActor
final class WebLayoutViewLeavingTests: XCTestCase {
    func testAChildLetGoOfFirstLeavesItsLayoutAlone() {
        let layout = WebLayoutView(arrangement: .single)
        let (kept, gone) = (WebTextView(), WebTextView())
        defer { for view in [layout, kept] { view.release() } }

        layout.setItems([kept, gone].map { ($0, { LayoutValues() }) })
        gone.release()
        layout.setItems([(kept, { LayoutValues() })])

        XCTAssertEqual(WebPage.children(of: layout.node), [kept.node])
    }
}
