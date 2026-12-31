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

    /// A SPLIT TAKING A VIEW HAS THE LAYOUT IT STOOD IN LET IT GO: the view stands in the split's pane, and the layout
    /// it left takes nothing back as either lays itself out.
    func testASplitTakingAViewHasItsFormerLayoutLetGo() {
        let (former, split) = (UIKitLayoutView(), UIKitSplitView())
        let view = UIView()
        former.setItems([UIKitLayoutChild(view: view)])
        var item = UIKitLayoutChild(view: view)
        item.mount = 7
        split.setItems([item])
        XCTAssertTrue(view.isDescendant(of: split), "in the split's pane")
        XCTAssertTrue(former.items.isEmpty, "the layout it stood in let it go")
        for _ in 0..<3 {
            former.layoutSubviews()
            split.layoutSubviews()
            XCTAssertTrue(view.isDescendant(of: split), "nothing takes it back")
        }
    }

    /// A VIEW TAKEN FROM A SPLIT LEAVES NO EMPTY PANE: the split lets the view go with the pane that held it.
    func testAViewTakenFromASplitLeavesNoEmptyPane() {
        let (split, taking) = (UIKitSplitView(), UIKitLayoutView())
        let view = UIView()
        var item = UIKitLayoutChild(view: view)
        item.mount = 7
        split.setItems([item])
        XCTAssertEqual(Self.panes(in: split), 1)
        taking.setItems([UIKitLayoutChild(view: view)])
        split.setItems([])
        XCTAssertTrue(view.superview === taking, "the view stands where it was taken")
        XCTAssertEqual(Self.panes(in: split), 0, "and the split keeps no pane of it")
    }

    /// How many of a split's panes stand in it.
    private static func panes(in view: UIView) -> Int {
        view.subviews.reduce(String(describing: type(of: view)) == "UIKitSplitViewport" ? 1 : 0) { $0 + panes(in: $1) }
    }
}
