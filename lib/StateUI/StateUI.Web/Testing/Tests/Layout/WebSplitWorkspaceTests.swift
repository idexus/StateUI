// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

private enum Note: String, SplitItem {
    case readme, todo
}

/// A view's own size is the browser's to a fraction of a pixel, read whether or not a holder stands hidden: a tab and
/// a panel's tools a narrow room had no place for stand whole once it widens.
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
        XCTAssertEqual(try XCTUnwrap(WebBrowser.number(width, on: other)), natural, accuracy: 0.001, "the other tab whole")
        XCTAssertGreaterThan(try XCTUnwrap(WebBrowser.number(width, on: tools)), 0, "and the tools beside it")
    }

    /// A panel's scroller stands where the user left it as the workspace lays its panels out again.
    func testAPanelsScrollerStandsWhereItWasAsThePanelsAreLaidOutAgain() throws {
        let layout = State(wrappedValue: SplitLayout<Note>(.group([.readme])))
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                SplitWorkspace(layout.projectedValue) { tab in
                    SplitTab(tab.item.rawValue) {
                        Grid { ScrollView { VStack { ForEach(0..<20) { _ in Rectangle().height(40) } } }.id("scroller") }
                    }
                }
                .width(240).height(300)
            }
        }
        let workspace = try XCTUnwrap(host.runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let split = try XCTUnwrap((workspace.native as? WebElement)?.view as? WebSplitView)
        let scroller = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("scroller"))?.native as? WebElement)?.view)
        host.settle { (try? WebBrowser.number("e.scrollHeight - e.clientHeight", on: scroller.node)).map { $0 > 100 } == true }
        try WebBrowser.run("e.scrollTo(0, 30)", on: scroller.node)
        host.settle { (try? WebBrowser.number("e.scrollTop", on: scroller.node)) == 30 }
        // The panels measured and placed again at once, their contents read at their own size on the way.
        split.arrange()
        XCTAssertEqual(try WebBrowser.number("e.scrollTop", on: scroller.node), 30, "where the user left it")
    }

    /// Two panels whose numbers differ only above their lowest 32 bits are two panels where an integer has 32 bits.
    func testPanelsWhoseNumbersDifferAboveThirtyTwoBitsAreTwo() throws {
        let low = try XCTUnwrap(SplitNodeID(memberValue: .numbers([0, 5])))
        let high = try XCTUnwrap(SplitNodeID(memberValue: .numbers([1, 5])))
        func panel(_ id: SplitNodeID) -> SplitWorkspaceChild {
            SplitWorkspaceChild(node: id, length: .fill, minimum: 0, maximum: nil, adjusted: nil, content: .group(
                SplitWorkspaceGroup(node: id, frame: nil, header: nil, tools: nil, menu: nil, tabIDs: [], tabs: [],
                                    selected: nil, content: nil)))
        }
        let branch = try XCTUnwrap(SplitNodeID(memberValue: .numbers([0, 9])))
        let root = SplitWorkspaceNode.branch(SplitWorkspaceBranch(node: branch, orientation: .horizontal,
                                                                  children: [panel(low), panel(high)], dividers: [nil],
                                                                  slackWeight: 0))
        var sizings: [SplitNodeID: SplitSizing] = [:]
        let placed = SplitWorkspaceArithmetic.places(
            of: SplitWorkspaceArrangement(root: root, inset: 0, preview: .named("preview")),
            in: Rect(x: 0, y: 0, width: 200, height: 100), padding: Insets(0), direction: .leftToRight,
            sizings: &sizings, dividerThickness: 0, measure: { _, _, _ in .zero })
        XCTAssertEqual(placed.groups[low]?.width, 100)
        XCTAssertEqual(placed.groups[high]?.width, 100)
    }

    /// A view is measured to the browser's fraction of a pixel, so one placed at its measure shows its words whole.
    func testAViewIsMeasuredToTheBrowsersFractionOfAPixel() throws {
        let host = WebRuntime.running(reducesMotion: true) {
            VStack { Button("Files").padding(horizontal: 0.3, vertical: 0).id("fraction") }
        }
        let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("fraction")))
        let web = try XCTUnwrap(element.native as? WebElement)
        let node = try XCTUnwrap(web.view?.node)
        let own = """
            (() => { const s = e.style, held = [s.width, s.maxWidth]; s.width = 'max-content'; s.maxWidth = 'none';
              const read = parseFloat(getComputedStyle(e).width); s.width = held[0]; s.maxWidth = held[1]; return read })()
            """
        let browser = try XCTUnwrap(WebBrowser.number(own, on: node))
        XCTAssertNotEqual(browser, browser.rounded(), "the words take a fraction of a pixel")
        XCTAssertEqual(web.measured(width: nil, height: nil).size.width, browser, accuracy: 0.001)
    }
}
