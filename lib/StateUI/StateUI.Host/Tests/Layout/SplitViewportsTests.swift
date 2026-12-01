// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

private enum Sheet: SplitItem, Hashable {
    case first, second, third
}

@MainActor
final class SplitViewportsTests: XCTestCase {
    private final class Pane {}

    private final class Box: PlacedView {
        var placedFrame = Rect.zero
        var shown = true
    }

    /// A pane the arrangement no longer places is told it is hidden, its place stops, and the place it is shown at
    /// next it takes at once: a tab selected away and then shown in another panel appears there, not on its way.
    func testAPaneTheArrangementLeavesOutIsHiddenAndTakesItsNextPlaceAtOnce() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.first, .second]), .group([.third]))))
        Renderer.shared.setApplication(OneWindowApplication {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }
        })
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let node = try XCTUnwrap(runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let split = try XCTUnwrap(node.splitPresentation)
        let viewports = SplitViewports<Box>()
        let places = TravelingPlaces()
        places.travelingLayouts = runtime.travelingLayouts
        places.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        let room = Rect(x: 0, y: 0, width: 600, height: 400)
        func pass() {
            runtime.pump.turn()
            let children = node.arrangedChildren
            for child in children where child.type != SplitDividerContract.nodeType {
                _ = viewports.pane(for: child.mount, make: Box.init)
            }
            let mounts = children.map(\.mount)
            _ = viewports.present(frames: split.places(in: room), from: split, mounts: mounts,
                                  pane: { box, placement in box.shown = placement != nil }, divider: { _ in })
            places.patchArrived()
            places.begin(width: room.width, height: room.height)
            viewports.arrange(mounts: mounts, in: places) { index, frame in
                if let box = viewports[mounts[index]] {
                    places.place(box, mount: mounts[index], at: frame, values: LayoutValues(), natural: { .zero }, enter: nil)
                }
            }
        }
        // A shown tab's content place, found where the arrangement names it.
        func content(_ item: Sheet) throws -> (mount: UInt64, box: Box) {
            let tab = try XCTUnwrap(layout.wrappedValue.openTabs.first { $0.item == item }?.id)
            let arrangement = try XCTUnwrap(node.value(SplitWorkspaceContract.arrangement.token)
                .flatMap(SplitWorkspaceArrangement.init(memberValue:)))
            var found: ElementID?
            func walk(_ part: SplitWorkspaceNode) {
                switch part {
                case .group(let group): if group.selected.map({ group.tabIDs[$0] }) == tab { found = group.content }
                case .branch(let branch): branch.children.forEach { walk($0.content) }
                }
            }
            walk(arrangement.root)
            let child = try XCTUnwrap(node.arrangedChildren.first { $0.id == found })
            return (child.mount, try XCTUnwrap(viewports[child.mount]))
        }
        pass()
        let first = try content(.first)
        XCTAssertTrue(first.box.shown)

        let groups = layout.wrappedValue.allGroups
        let tabs = layout.wrappedValue.tabs(in: groups[0]).map(\.id)
        try layout.wrappedValue.select(tabs[1])
        pass()
        XCTAssertFalse(first.box.shown, "a tab selected away hides its pane")
        XCTAssertNil(runtime.travelingLayouts.travel(of: first.mount), "and its place stops")

        try layout.wrappedValue.move(.tab(tabs[0]), to: .group(groups[1]))
        pass()
        XCTAssertTrue(first.box.shown)
        XCTAssertNil(runtime.travelingLayouts.travel(of: first.mount), "shown in another panel, it stands there at once")
        XCTAssertGreaterThan(first.box.placedFrame.x, room.width / 2)
    }

    func testMovingDividersAbovePanesPreservesThePlaceOfAnExitingPane() {
        let places = TravelingPlaces()
        places.isOverlay = { [11, 21].contains($0) }
        let mounts: [UInt64] = [10, 11, 20, 21, 30, 40]
        let order = places.drawingOrder(of: mounts, kept: [20, 21], placedBy: [])
        XCTAssertEqual(order.map { mounts[$0] }, [10, 20, 30, 40, 11, 21])
    }

    func testAPaneInTwoScrolledDocumentsCountsBothOffsetsOnce() {
        let pane = SplitPaneFrame(slot: Rect(x: 200, y: 100, width: 50, height: 30),
                                  contentOffset: Point(x: 12, y: 20), documentOffset: Point(x: 40, y: 3))
        XCTAssertEqual(pane.place(Point(x: 7, y: 9)), Point(x: 155, y: 86))
    }

    func testViewportsSurviveReorderingAndExitOnlyAsLongAsTheirMount() {
        let viewports = SplitViewports<Pane>()
        let first = viewports.pane(for: 10, make: Pane.init)
        weak let leaving = viewports.pane(for: 20, make: Pane.init)
        viewports.keep(mounts: [20, 10], exiting: [])
        XCTAssertTrue(viewports.pane(for: 10, make: Pane.init) === first)
        viewports.keep(mounts: [10], exiting: [20])
        XCTAssertNotNil(leaving)
        viewports.keep(mounts: [10], exiting: [])
        XCTAssertNil(leaving)
        XCTAssertNotNil(viewports[10])
    }
}
