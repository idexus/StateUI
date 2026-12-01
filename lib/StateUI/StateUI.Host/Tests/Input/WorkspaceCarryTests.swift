// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

private enum Sheet: SplitItem, Hashable {
    case first, second
}

/// The parts a workspace carries are its tabs and groups' headers alone: what a tab shows, a panel's frame and a
/// divider - which hears drags of its own, to resize - are not, nor a view inside a tab hearing drags.
@MainActor
final class WorkspaceCarryTests: XCTestCase {
    func testOnlyAWorkspacesTabsAndHeadersAreCarriedByIt() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.first]), .group([.second]))))
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab("\(tab.item)") { Rectangle().onPanUpdated { _ in }.id("canvas-\(tab.item)") }
            }
        })
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let node = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let arrangement = try XCTUnwrap(node.value(SplitWorkspaceContract.arrangement.token)
            .flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        var tabs: [ElementID] = [], headers: [ElementID] = [], frames: [ElementID] = []
        func walk(_ shown: SplitWorkspaceNode) {
            switch shown {
            case .group(let group):
                tabs += group.tabs
                headers += [group.header].compactMap { $0 }
                frames += [group.frame].compactMap { $0 }
            case .branch(let branch): branch.children.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        let carried = Set(node.children.filter(\.isCarriedByWorkspace).map(\.id))
        XCTAssertEqual(carried, Set(tabs + headers), "every tab and header, and nothing else of the workspace")
        XCTAssertTrue(Set(frames).isDisjoint(with: carried), "a panel's frame is no part the hand carries")
        let canvas = try XCTUnwrap(runtime.tree.root?.first(id: .named("canvas-first")))
        XCTAssertFalse(canvas.isCarriedByWorkspace, "a view in a tab hearing drags of its own is the tab's")
    }
}
