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
    /// On the phone or the tablet the host reports, a dotted workspace with no room written stands its panels half as
    /// far again apart as a desktop's 4 points, for the finger that adjusts them.
    func testADottedWorkspaceStandsItsPanelsApartForAFinger() throws {
        let device = StandardEnvironment.device.info
        let standing = HostDeviceInfo(formFactor: device.formFactor, platform: device.platform, model: device.model,
                                      manufacturer: device.manufacturer, name: device.name,
                                      platformVersion: device.platformVersion, isVirtual: device.isVirtual)
        defer { HostBoundary.setDeviceInfo(standing) }
        HostBoundary.setDeviceInfo(UIKitRuntime.deviceReport)
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one]), .group([.two]))))
        let host = UIKitRuntime.running(reducesMotion: true) {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Surface().id("fill-\(tab.item)") } }
                .dividerStyle(.dots)
                .width(400).height(300).id("workspace")
        }
        defer { host.finish() }
        func view(_ id: String) throws -> UIView {
            try XCTUnwrap((host.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement)?.view)
        }
        let surface = try view("workspace")
        func frame(_ id: String) throws -> CGRect { let shown = try view(id); return shown.convert(shown.bounds, to: surface) }
        let one = try frame("fill-one"), two = try frame("fill-two")
        XCTAssertEqual(two.minX - one.maxX - 2 * one.minX, 6, accuracy: 0.5, "the room between the panels, less each one's inset")
    }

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

    /// A tab lifted for its drag stands in its own outline on nothing - its rounded box, not the system's rectangle,
    /// which a dark theme shows black.
    func testATabLiftedStandsInItsOwnOutline() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one, .two]), .group([.three]))))
        let host = UIKitRuntime.running(reducesMotion: true) {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }.id("workspace")
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        host.layOut()
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token)
            .flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        guard case .branch(let columns) = arrangement.root, case .group(let left) = columns.children[0].content
        else { return XCTFail("two groups side by side") }
        let tab = try XCTUnwrap(owner.children.first { $0.id == left.tabs.first })
        let native = try XCTUnwrap(tab.native as? UIKitElement)
        let preview = try XCTUnwrap(native.dragAndDrop?.liftedPreview())
        let bounds = try XCTUnwrap(native.view).bounds
        let outline = try XCTUnwrap(preview.parameters.visiblePath)
        XCTAssertTrue(outline.contains(CGPoint(x: bounds.midX, y: bounds.midY)), "the tab inside")
        XCTAssertFalse(outline.contains(CGPoint(x: 0.5, y: 0.5)), "its corner cut round")
        XCTAssertEqual(preview.parameters.backgroundColor, .clear, "on nothing")
    }

    /// A tab is dragged as UIKit's own drag and drop: no pan of its own, a drag carrying nothing another view takes,
    /// over a surface taking its own parts. Taken away, the drag writes nothing; let go where the workspace takes it,
    /// it moves the tab with one write.
    func testATabIsDraggedAsUIKitsOwnDragAndDropAndOneTakenAwayWritesNothing() throws {
        let layout = State(wrappedValue: SplitLayout<Sheet>(.columns(.group([.one, .two]), .group([.three]))))
        var writes = 0
        layout.storage.keep = { _ in writes += 1 }
        let host = UIKitRuntime.running(reducesMotion: true) {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab("\(tab.item)") { Rectangle() } }.id("workspace")
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        host.layOut()
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(type: SplitWorkspaceContract.nodeType))
        let surface = try XCTUnwrap((owner.native as? UIKitElement)?.view)
        XCTAssertTrue(surface.interactions.contains { $0 is UIDropInteraction }, "the surface takes its parts")
        let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token)
            .flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        guard case .branch(let columns) = arrangement.root, case .group(let left) = columns.children[0].content,
              case .group(let right) = columns.children[1].content else { return XCTFail("two groups side by side") }
        let tab = try XCTUnwrap(owner.children.first { $0.id == left.tabs.first })
        let native = try XCTUnwrap(tab.native as? UIKitElement)
        XCTAssertFalse(native.listening?.hearing.contains(.drags) ?? false, "no pan of its own")
        let source = try XCTUnwrap(native.dragAndDrop)
        XCTAssertTrue(source.carriesPart)

        let plan = try XCTUnwrap(owner.splitPresentation?.surface)
        let place = try XCTUnwrap(plan.places[tab.id]), panel = try XCTUnwrap(plan.groups[right.node])
        let tabView = try XCTUnwrap(native.view)
        let start = tabView.convert(CGPoint(x: 8, y: 8), to: nil)
        let over = CGPoint(x: start.x + panel.x + panel.width / 2 - (place.x + 8), y: start.y + panel.y + panel.height / 2 - (place.y + 8))
        let first = layout.wrappedValue.tabs(in: left.node).first?.id
        source.partBegan(at: start)
        source.partMoved(to: over)
        source.partEnded(taken: false)
        host.runtime.pump.turn()
        XCTAssertEqual(writes, 0, "taken away, the drag writes nothing")
        XCTAssertEqual(layout.wrappedValue.tabs(in: left.node).first?.id, first, "and the tab stands where it stood")

        source.partBegan(at: start)
        source.partMoved(to: over)
        source.partEnded(taken: true)
        host.runtime.pump.turn()
        XCTAssertEqual(writes, 1, "let go where the workspace takes it, one write")
        XCTAssertEqual(layout.wrappedValue.tabs(in: right.node).map(\.item), [.three, .one])
    }
}
