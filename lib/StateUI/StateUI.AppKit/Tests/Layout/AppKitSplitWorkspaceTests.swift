// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit

/// An element whose view counts every time it enters or leaves a window.
private enum WorkspaceProbeContract: ElementContract {
    static let nodeType: NodeType = "WorkspaceTest.Probe"
    static let tiers: [any Tier.Type] = [ViewContract.self]
    static let members: [any ContractMember] = []
}

private final class WorkspaceProbeView: NSView {
    var windowMoves = 0
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        windowMoves += 1
    }
}

private struct WorkspaceProbe: ElementView {
    var node = Node(contract: WorkspaceProbeContract.self)
}

private enum Note: SplitItem, Hashable {
    case document(Int), tool(Int)

    var splitDomain: Kind {
        switch self {
        case .document: .document
        case .tool: .tool
        }
    }

    enum Kind: Hashable { case document, tool }

    var name: String {
        switch self {
        case .document(let number): "doc\(number)"
        case .tool(let number): "tool\(number)"
        }
    }
}

@MainActor
final class AppKitSplitWorkspaceTests: XCTestCase {
    private static func studio() -> SplitLayout<Note> {
        SplitLayout(regions: .columns(
            .region("docs", title: "Documents", accepting: .document, content: .group([.document(1), .document(2)])),
            .rows(
                .region("bottom", title: "Bottom", accepting: .tool, content: .group([.tool(1), .tool(2)])),
                .region("side", title: "Side", accepting: .tool, content: .group([.tool(3)]))
            )
        ))
    }

    private func running(_ layout: State<SplitLayout<Note>>, texts: State<[String]>, enabled: State<Bool>? = nil) -> AppKitRuntime {
        StateUIControls.add(WorkspaceProbeContract.self, create: { _ in WorkspaceProbeView() })
        return AppKitRuntime.running(reducesMotion: true) {
            SplitWorkspace(layout.projectedValue) { tab in
                SplitTab(tab.item.name) {
                    Surface().id("fill-\(tab.item.name)")
                    VStack {
                        if case .document(let number) = tab.item {
                            TextEditor(texts.projectedValue[number - 1]).id("editor-\(number)")
                        }
                        WorkspaceProbe().id("probe-\(tab.item.name)")
                    }
                }
            }
            .panelShape(.roundedRectangle(12))
            .dividerThickness(8)
            .isEnabled(enabled?.wrappedValue ?? true)
            .width(1000).height(600).id("workspace")
        }
    }

    private func arrange(_ host: AppKitRuntime) throws -> AppKitSplitView {
        host.runtime.pump.turn()
        let surface = try XCTUnwrap(host.viewForTesting(id: .named("workspace")) as? AppKitSplitView)
        surface.frame = NSRect(x: 0, y: 0, width: 1000, height: 600)
        surface.layoutSubtreeIfNeeded()
        return surface
    }

    private func frame(of id: String, in host: AppKitRuntime, to surface: NSView) throws -> NSRect {
        let view = try XCTUnwrap(host.viewForTesting(id: .named(id)))
        return view.convert(view.bounds, to: surface)
    }

    func testTheSurfacePlacesEveryPanelAndADividerMovesItsNeighborsWithOneWrite() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        var writes = 0
        layout.storage.keep = { _ in writes += 1 }
        let host = running(layout, texts: texts)
        defer { host.finish() }
        let surface = try arrange(host)
        let docs = try frame(of: "fill-doc1", in: host, to: surface)
        XCTAssertEqual(docs.minX, 5, accuracy: 0.5, "the content stands inside its rounded panel")
        XCTAssertEqual(docs.width, 486, accuracy: 0.5, "half of 1000 past one divider, less the panel's insets")
        XCTAssertGreaterThan(docs.minY, 20, "under the group's header")
        let side = try frame(of: "fill-tool3", in: host, to: surface)
        XCTAssertEqual(side.minX, 509, accuracy: 0.5, "the side region stands in the right column")
        XCTAssertGreaterThan(side.minY, 304, "under the bottom region")

        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        let dividers = owner.children.filter { $0.type == SplitDividerContract.nodeType }
        XCTAssertEqual(dividers.count, 2)
        let columns = try XCTUnwrap(dividers.first { $0.splitDividerInfo?.orientation == .vertical })
        XCTAssertTrue(columns.hear(.drag(.began, x: 0, y: 0, from: .zero), in: host.runtime))
        XCTAssertTrue(columns.hear(.drag(.changed, x: -40, y: 0, from: .zero), in: host.runtime))
        XCTAssertEqual(try frame(of: "fill-tool3", in: host, to: surface).width, side.width + 40, accuracy: 0.5)
        XCTAssertEqual(writes, 0, "the preview writes nothing")
        XCTAssertTrue(columns.hear(.drag(.ended, x: -40, y: 0, from: .zero), in: host.runtime))
        XCTAssertEqual(writes, 1)
        _ = try arrange(host)
        XCTAssertEqual(try frame(of: "fill-tool3", in: host, to: surface).width, side.width + 40, accuracy: 0.5,
                       "the committed layout stands where the hand let go")

        XCTAssertTrue(columns.hear(.drag(.began, x: 0, y: 0, from: .zero), in: host.runtime))
        XCTAssertTrue(columns.hear(.drag(.changed, x: 30, y: 0, from: .zero), in: host.runtime))
        XCTAssertTrue(columns.hear(.drag(.cancelled, x: 30, y: 0, from: .zero), in: host.runtime))
        XCTAssertEqual(writes, 1, "a cancelled drag writes nothing")
    }

    func testTheRowDividerMovesItsNeighborsDownByDragAndByKey() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        var writes = 0
        layout.storage.keep = { _ in writes += 1 }
        let host = running(layout, texts: texts)
        defer { host.finish() }
        let surface = try arrange(host)
        let bottom = try frame(of: "fill-tool1", in: host, to: surface)
        let side = try frame(of: "fill-tool3", in: host, to: surface)
        let docs = try frame(of: "fill-doc1", in: host, to: surface)
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        let rows = try XCTUnwrap(owner.children.first { $0.splitDividerInfo?.orientation == .horizontal })
        XCTAssertEqual(rows.splitDividerInfo?.axis, .vertical)

        XCTAssertTrue(rows.hear(.drag(.began, x: 0, y: 0, from: .zero), in: host.runtime))
        XCTAssertTrue(rows.hear(.drag(.changed, x: 30, y: 30, from: .zero), in: host.runtime))
        XCTAssertTrue(rows.hear(.drag(.ended, x: 30, y: 30, from: .zero), in: host.runtime))
        _ = try arrange(host)
        XCTAssertEqual(try frame(of: "fill-tool1", in: host, to: surface).height, bottom.height + 30, accuracy: 0.5,
                       "the row above takes the room the vertical drag gives it")
        XCTAssertEqual(try frame(of: "fill-tool3", in: host, to: surface).height, side.height - 30, accuracy: 0.5)
        XCTAssertEqual(try frame(of: "fill-tool1", in: host, to: surface).width, bottom.width, accuracy: 0.5,
                       "a sideways movement moves no row")
        XCTAssertEqual(try frame(of: "fill-doc1", in: host, to: surface), docs, "the other column stands still")
        XCTAssertEqual(writes, 1)

        let split = try XCTUnwrap(owner.splitPresentation)
        XCTAssertFalse(split.press(.leftArrow, on: rows, in: host.runtime), "a row divider ignores the other axis's keys")
        XCTAssertTrue(split.press(.downArrow, on: rows, in: host.runtime))
        _ = try arrange(host)
        XCTAssertEqual(try frame(of: "fill-tool1", in: host, to: surface).height, bottom.height + 38, accuracy: 0.5)
        XCTAssertEqual(writes, 2, "each key step writes the layout once")
    }

    func testACarriedTabLandsInTheGroupItsPreviewShowedAndKeepsItsEditor() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        var writes = 0
        layout.storage.keep = { _ in writes += 1 }
        let host = running(layout, texts: texts)
        defer { host.finish() }
        let surface = try arrange(host)
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("editor-1")))
        let probe = try XCTUnwrap(host.viewForTesting(id: .named("probe-doc1")) as? WorkspaceProbeView)
        let moves = probe.windowMoves
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        let split = try XCTUnwrap(owner.splitPresentation)
        let docs = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0]
        let tabs = layout.wrappedValue.tabs(in: docs).map(\.id)
        let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        var places: [ElementID] = []
        func walk(_ node: SplitWorkspaceNode) {
            switch node {
            case .group(let group): if group.node == docs { places = group.tabs }
            case .branch(let branch): branch.slots.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        let tab = try XCTUnwrap(owner.children.first { $0.id == places.first })
        let plan = try XCTUnwrap(split.surface)
        let panel = try XCTUnwrap(plan.groups[docs]), place = try XCTUnwrap(plan.places[tab.id])
        let from = Point(x: 8, y: 8)
        let start = Point(x: place.x + from.x, y: place.y + from.y)
        let aim = Point(x: panel.x + panel.width - 20 - start.x, y: panel.y + panel.height / 2 - start.y)
        XCTAssertTrue(tab.hear(.drag(.began, x: 0, y: 0, from: from), in: host.runtime))
        XCTAssertTrue(tab.hear(.drag(.changed, x: aim.x, y: aim.y, from: from), in: host.runtime))
        _ = try arrange(host)
        let preview = try XCTUnwrap(owner.value(SplitWorkspaceContract.preview.token).flatMap(SplitWorkspacePreview.init(memberValue:)))
        XCTAssertNotEqual(preview.focus, docs, "the tab would stand in a new group beside its own")
        let shown = try XCTUnwrap(owner.children.first { $0.id == arrangement.preview }.flatMap { $0.native as? AppKitElement }?.view)
        XCTAssertFalse(shown.isHiddenOrHasHiddenAncestor, "the preview stands while the hand carries")
        XCTAssertEqual(writes, 0)
        XCTAssertTrue(tab.hear(.drag(.ended, x: aim.x, y: aim.y, from: from), in: host.runtime))
        _ = try arrange(host)
        XCTAssertEqual(writes, 1)
        XCTAssertEqual(layout.wrappedValue.groups(in: layout.wrappedValue.regions[0]).count, 2)
        XCTAssertEqual(layout.wrappedValue.tabs(in: layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[1]).map(\.id), [tabs[0]])
        XCTAssertIdentical(host.viewForTesting(id: .named("editor-1")), editor, "the carried tab keeps its editor")
        XCTAssertEqual(probe.windowMoves, moves, "and its content never left the window")
        XCTAssertGreaterThan(try frame(of: "fill-doc1", in: host, to: surface).minX, panel.x + panel.width / 3,
                             "the content stands in the new group to the right")
    }

    func testACarryThatLosesItsTabEndsWithNoWriteAndNoPreview() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"]), enabled = State(wrappedValue: true)
        var writes = 0
        layout.storage.keep = { _ in writes += 1 }
        let host = running(layout, texts: texts, enabled: enabled)
        defer { host.finish() }
        _ = try arrange(host)
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        let split = try XCTUnwrap(owner.splitPresentation)
        let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        guard case .branch(let columns) = arrangement.root, case .group(let docs) = columns.slots[0].content else { return XCTFail("Expected the documents group") }
        let tab = try XCTUnwrap(owner.children.first { $0.id == docs.tabs.first })
        let panel = try XCTUnwrap(split.surface?.groups[docs.node])
        let from = Point(x: 8, y: 8)
        XCTAssertTrue(tab.hear(.drag(.began, x: 0, y: 0, from: from), in: host.runtime))
        XCTAssertTrue(tab.hear(.drag(.changed, x: panel.width - 40, y: panel.height / 2, from: from), in: host.runtime))
        _ = try arrange(host)
        XCTAssertNotNil(split.carrying)
        enabled.wrappedValue = false
        _ = try arrange(host)
        _ = tab.hear(.drag(.changed, x: panel.width - 30, y: panel.height / 2, from: from), in: host.runtime)
        _ = tab.hear(.drag(.ended, x: panel.width - 30, y: panel.height / 2, from: from), in: host.runtime)
        _ = try arrange(host)
        XCTAssertNil(split.carrying, "the carry ends when its tab can no longer be carried")
        let preview = try XCTUnwrap(owner.children.first { $0.id == arrangement.preview }.flatMap { $0.native as? AppKitElement }?.view)
        XCTAssertTrue(preview.isHiddenOrHasHiddenAncestor)
        XCTAssertEqual(writes, 0)
    }

    func testACarriedHeaderTakesItsWholeGroup() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        var writes = 0
        layout.storage.keep = { _ in writes += 1 }
        let host = running(layout, texts: texts)
        defer { host.finish() }
        _ = try arrange(host)
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        let split = try XCTUnwrap(owner.splitPresentation)
        let model = layout.wrappedValue
        let bottom = model.groups(in: model.regions[1])[0], side = model.groups(in: model.regions[2])[0]
        let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        var header: ElementID?
        func walk(_ node: SplitWorkspaceNode) {
            switch node {
            case .group(let group): if group.node == bottom { header = group.header }
            case .branch(let branch): branch.slots.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        let strip = try XCTUnwrap(owner.children.first { $0.id == header })
        let plan = try XCTUnwrap(split.surface)
        let place = try XCTUnwrap(plan.places[strip.id]), target = try XCTUnwrap(plan.groups[side])
        let from = Point(x: place.width - 4, y: 4)
        let start = Point(x: place.x + from.x, y: place.y + from.y)
        let aim = Point(x: target.x + target.width / 2 - start.x, y: target.y + target.height / 2 - start.y)
        XCTAssertTrue(strip.hear(.drag(.began, x: 0, y: 0, from: from), in: host.runtime))
        XCTAssertTrue(strip.hear(.drag(.changed, x: aim.x, y: aim.y, from: from), in: host.runtime))
        XCTAssertTrue(strip.hear(.drag(.ended, x: aim.x, y: aim.y, from: from), in: host.runtime))
        _ = try arrange(host)
        XCTAssertEqual(writes, 1)
        XCTAssertEqual(layout.wrappedValue.tabs(in: side).count, 3, "the side group took both of the bottom group's tabs")
        XCTAssertTrue(layout.wrappedValue.tabs(in: layout.wrappedValue.groups(in: layout.wrappedValue.regions[1])[0]).isEmpty)
    }

    func testShownContentKeepsItsNativeViewThroughEditsSelectionAndANewGroup() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        let host = running(layout, texts: texts)
        defer { host.finish() }
        let surface = try arrange(host)
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("editor-1")))
        let probe = try XCTUnwrap(host.viewForTesting(id: .named("probe-doc1")) as? WorkspaceProbeView)
        let moves = probe.windowMoves
        let docs = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0]
        let tabs = layout.wrappedValue.tabs(in: docs).map(\.id)

        try layout.wrappedValue.select(tabs[1])
        _ = try arrange(host)
        XCTAssertNotNil(host.viewForTesting(id: .named("editor-2")))
        XCTAssertIdentical(host.viewForTesting(id: .named("editor-1")), editor, "a hidden tab keeps its editor")
        XCTAssertTrue(editor.isHiddenOrHasHiddenAncestor)

        let bottom = layout.wrappedValue.groups(in: layout.wrappedValue.regions[1])[0]
        _ = try layout.wrappedValue.split(bottom, toward: .end)
        try layout.wrappedValue.move(.tab(tabs[1]), to: .group(docs, before: tabs[0]))
        try layout.wrappedValue.select(tabs[0])
        _ = try arrange(host)
        XCTAssertIdentical(host.viewForTesting(id: .named("editor-1")), editor)
        XCTAssertFalse(editor.isHiddenOrHasHiddenAncestor)
        XCTAssertEqual(probe.windowMoves, moves, "no edit took the content out of its window")
        XCTAssertNotNil(editor.window)
        XCTAssertGreaterThan(try frame(of: "fill-doc1", in: host, to: surface).width, 100)
    }
}
#endif
