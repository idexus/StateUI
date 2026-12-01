// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIUIKit

/// An element whose view counts every time it enters or leaves a window.
private enum WorkspaceProbeContract: ElementContract {
    static let nodeType: NodeType = "UIKitWorkspaceTest.Probe"
    static let tiers: [any Tier.Type] = [ViewContract.self]
    static let members: [any ContractMember] = []
}

private final class WorkspaceProbeView: UIView {
    var windowMoves = 0
    override func didMoveToWindow() {
        super.didMoveToWindow()
        windowMoves += 1
    }
}

private struct WorkspaceProbe: ElementView {
    var node = Node(contract: WorkspaceProbeContract.self)
}

private enum Sheet: SplitItem, Hashable { case one, two, three }

/// A workspace keeps each tab's content the native view it was made as, in its window, through every edit.
@MainActor
final class UIKitSplitWorkspaceTests: XCTestCase {
    func testShownContentKeepsItsViewThroughSelectionAMoveAMaximizationAndARestore() throws {
        StateUIControls.add(WorkspaceProbeContract.self, create: { _ in WorkspaceProbeView() })
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one, .two]), .group([.three]))))
        let host = UIKitRuntime.running(reducesMotion: true) {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab("\(tab.item)") { WorkspaceProbe().id("probe-\(tab.item)") }
            }
        }
        defer { host.finish() }
        func probe(_ id: String) -> WorkspaceProbeView? {
            (host.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement)?.view as? WorkspaceProbeView
        }
        let one = try XCTUnwrap(probe("probe-one"))
        XCTAssertNotNil(one.window)
        let moves = one.windowMoves
        let model = layout.wrappedValue
        let groups = model.regions.flatMap { model.groups(in: $0) }
        let first = model.tabs(in: groups[0])[0].id, second = model.tabs(in: groups[0])[1].id
        func settle(_ edit: () throws -> Void) rethrows {
            try edit()
            for _ in 0..<3 {
                host.runtime.pump.turn()
                host.layOut()
            }
        }

        try settle { try layout.wrappedValue.select(second) }
        try settle { try layout.wrappedValue.move(.tab(first), to: .group(groups[1])) }
        try settle { try layout.wrappedValue.maximize(first) }
        XCTAssertTrue(layout.wrappedValue.isMaximized(first))
        try settle { try layout.wrappedValue.restore(first) }

        XCTAssertIdentical(probe("probe-one"), one, "one view through it all")
        XCTAssertNotNil(one.window)
        XCTAssertFalse(one.isHidden || one.superview?.isHidden == true)
        XCTAssertEqual(one.windowMoves, moves, "never out of its window")
    }
}
