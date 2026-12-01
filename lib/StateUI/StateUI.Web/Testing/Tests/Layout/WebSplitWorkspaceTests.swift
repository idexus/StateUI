// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

private enum Note: String, SplitItem {
    case readme, todo
}

/// A view's own size is read whether or not a holder stands hidden: a tab and a panel's tools a narrow room had no
/// place for stand at their own size once it widens.
@MainActor
final class WebSplitWorkspaceTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A room for the selected tab alone hides the other tab and the tools; widened, one layout stands them at their
    /// own size.
    func testATabAndToolsWithNoRoomStandAtTheirOwnSizeOnceTheRoomWidens() throws {
        let room = State(wrappedValue: 120.0)
        let layout = State(wrappedValue: SplitLayout<Note>(.group([.readme, .todo])))
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitWorkspace(layout.projectedValue) { tab in SplitTab(tab.item.rawValue) { Rectangle() } }
                    .panelToolbar { _ in Button("Save") }
                    .width(room.projectedValue).height(200)
            }
        }
        let workspace = try XCTUnwrap(host.runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let arrangement = try XCTUnwrap(workspace.value(SplitWorkspaceContract.arrangement.token)
            .flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        guard case .group(let group) = arrangement.root, group.tabs.count == 2 else { return XCTFail("one group of two tabs") }
        @MainActor func node(_ id: ElementID?) throws -> Int32 {
            try XCTUnwrap((workspace.children.first { $0.id == id }?.native as? WebElement)?.view?.node)
        }
        let other = try node(group.tabs[1]), tools = try node(group.tools)
        let width = "e.hidden || e.closest('[hidden]') ? 0 : parseFloat(getComputedStyle(e).width)"
        let own = """
            (() => { const s = e.style, held = [s.width, s.maxWidth]; s.width = 'max-content'; s.maxWidth = 'none';
              const read = parseFloat(getComputedStyle(e).width); s.width = held[0]; s.maxWidth = held[1]; return read })()
            """
        host.settle { (try? WebBrowser.number(width, on: try node(group.tabs[0]))).map { $0 > 0 } == true }
        XCTAssertEqual(try WebBrowser.number(width, on: other), 0, "a room for the selected tab alone hides the other")

        room.wrappedValue = 600
        host.settle { (try? WebBrowser.number(width, on: other)).map { $0 > 0 } == true }
        let natural = try XCTUnwrap(WebBrowser.number(own, on: other))
        XCTAssertEqual(try XCTUnwrap(WebBrowser.number(width, on: other)), natural, accuracy: 1, "the other tab at its own size")
        XCTAssertGreaterThan(try XCTUnwrap(WebBrowser.number(width, on: tools)), 0, "and the tools beside it")
    }
}
