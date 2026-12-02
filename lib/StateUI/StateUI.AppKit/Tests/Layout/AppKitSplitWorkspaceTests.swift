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

    private static func studioVariants() -> SplitLayout<Note> {
        SplitLayout(
            openings: [.init("d1", .document(1)), .init("d2", .document(2)), .init("t1", .tool(1)), .init("t2", .tool(2)),
                       .init("t3", .tool(3))],
            landscape: .columns(
                .region("docs", title: "Documents", accepting: .document, content: .group(["d1", "d2"])),
                .rows(
                    .region("bottom", title: "Bottom", accepting: .tool, content: .group(["t1", "t2"]))
                        .maximizationScope(),
                    .region("side", title: "Side", accepting: .tool, content: .group(["t3"])))),
            portrait: .rows(
                .region("docs", title: "Documents", accepting: .document, content: .group(["d1", "d2"])),
                .region("bottom", title: "Bottom", accepting: .tool, content: .group(["t1", "t2"]))))
    }

    private func running(_ layout: State<SplitLayout<Note>>, texts: State<[String]>, enabled: State<Bool>? = nil,
                         reducesMotion: Bool = true, clock: (() -> Double)? = nil, fills: Bool = false,
                         direction: LayoutDirection = .leftToRight) -> AppKitRuntime {
        StateUIControls.add(WorkspaceProbeContract.self, create: { _ in WorkspaceProbeView() })
        return AppKitRuntime.running(reducesMotion: reducesMotion, clock: clock) {
            let workspace = SplitWorkspace(layout.projectedValue) { tab in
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
            .layoutDirection(direction)
            if fills {
                workspace.id("workspace")
            } else {
                workspace.width(1000).height(600).id("workspace")
            }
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

    /// Where nothing sets the room, a workspace's panels stand as far apart as macOS's floating sidebar stands from
    /// the window's edge - the dots' too, which elsewhere take a narrower divider.
    func testAWorkspaceKeepsTheSidebarsInsetBetweenItsPanelsInEveryLook() throws {
        let layout = State(wrappedValue: Self.studio())
        let host = AppKitRuntime.running {
            SplitWorkspace(layout.projectedValue) { tab in SplitTab(tab.item.name) { Surface().id("fill-\(tab.item.name)") } }
                .dividerStyle(.dots)
                .width(1000).height(600).id("workspace")
        }
        defer { host.finish() }
        let surface = try arrange(host)
        let docs = try frame(of: "fill-doc1", in: host, to: surface)
        let side = try frame(of: "fill-tool3", in: host, to: surface)
        XCTAssertEqual(side.minX - docs.maxX - 2 * docs.minX, AppKitSidebarView.floatingInset, accuracy: 0.5,
                       "the room between the columns, less each panel's own inset")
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
            case .branch(let branch): branch.children.forEach { walk($0.content) }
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

    /// A tab is dragged as AppKit's own drag and drop: no pan of its own, a drag carrying its kind alone - no words
    /// an editor it passes over could take - over a surface taking it. Taken away, the drag writes nothing; let go
    /// where the workspace takes it, it moves the tab with one write.
    func testATabIsDraggedAsAppKitsOwnDragAndDropAndOneTakenAwayWritesNothing() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        var writes = 0
        layout.storage.keep = { _ in writes += 1 }
        let host = running(layout, texts: texts)
        defer { host.finish() }
        let surface = try arrange(host)
        XCTAssertTrue(surface.registeredDraggedTypes.contains(.workspacePart), "the surface takes its parts")
        let carried = AppKitDragSource.carriedPart()
        XCTAssertEqual(carried.types, [.workspacePart], "a drag of a part carries its kind alone")
        XCTAssertNil(carried.string(forType: .string), "and no words")

        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        let docs = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0]
        let first = try XCTUnwrap(layout.wrappedValue.tabs(in: docs).first?.id)
        let group = try groupPlaces(host, docs)
        let tab = try XCTUnwrap(owner.children.first { $0.id == group.tabs.first })
        let native = try XCTUnwrap(tab.native as? AppKitElement)
        XCTAssertNil(native.panRecognizer, "no pan of its own")
        let source = try XCTUnwrap(native.dragSource)
        XCTAssertTrue(source.carriesPart)

        let plan = try XCTUnwrap(owner.splitPresentation?.surface)
        let panel = try XCTUnwrap(plan.groups[docs]), place = try XCTUnwrap(plan.places[tab.id])
        let tabView = try XCTUnwrap(native.view)
        let start = tabView.convert(NSPoint(x: 8, y: tabView.isFlipped ? 8 : tabView.bounds.height - 8), to: nil)
        // Toward the panel's right edge, in the window, whose y grows up.
        let across = panel.x + panel.width - 20 - (place.x + 8), down = panel.y + panel.height / 2 - (place.y + 8)
        let over = NSPoint(x: start.x + across, y: start.y - down)
        source.partBegan(at: start)
        source.partMoved(to: over)
        _ = try arrange(host)
        XCTAssertNotNil(owner.value(SplitWorkspaceContract.preview.token), "the landing shows while the hand carries")
        source.partEnded(at: over, taken: false)
        _ = try arrange(host)
        XCTAssertEqual(writes, 0, "taken away, the drag writes nothing")
        XCTAssertNil(owner.value(SplitWorkspaceContract.preview.token).flatMap(SplitWorkspacePreview.init(memberValue:)))
        XCTAssertEqual(layout.wrappedValue.tabs(in: docs).first?.id, first, "and the tab stands where it stood")

        source.partBegan(at: start)
        source.partMoved(to: over)
        source.partEnded(at: over, taken: true)
        _ = try arrange(host)
        XCTAssertEqual(writes, 1, "let go where the workspace takes it, one write")
        XCTAssertEqual(layout.wrappedValue.groups(in: layout.wrappedValue.regions[0]).count, 2)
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
        guard case .branch(let columns) = arrangement.root, case .group(let docs) = columns.children[0].content else { return XCTFail("Expected the documents group") }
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
            case .branch(let branch): branch.children.forEach { walk($0.content) }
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

    private func settle(_ host: AppKitRuntime, size: NSSize) {
        let window = host.windowsForTesting.first?.window
        window?.setContentSize(size)
        for _ in 0..<6 {
            host.runtime.pump.turn()
            window?.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        host.runtime.pump.turn()
        window?.contentView?.layoutSubtreeIfNeeded()
    }

    func testTheEditorKeepsItsViewThroughARotationAMaximizationAndARestore() throws {
        let note = String(repeating: "A line of the note\n", count: 200)
        let layout = State(wrappedValue: Self.studioVariants()), texts = State(wrappedValue: [note, "B"])
        var writes = 0
        layout.storage.keep = { _ in writes += 1 }
        let host = running(layout, texts: texts, reducesMotion: false, fills: true)
        defer { host.finish() }
        host.runtime.pump.turn()
        XCTAssertNotNil(host.viewForTesting(id: .named("workspace")) as? AppKitSplitView)
        settle(host, size: NSSize(width: 1000, height: 600))
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("editor-1")) as? AppKitTextEditorView)
        let window = try XCTUnwrap(editor.window)
        let selection = NSRange(location: 40, length: 5)
        func focus() {
            XCTAssertTrue(window.makeFirstResponder(editor.textView))
            editor.textView.setSelectedRange(selection)
            editor.scrollView.contentView.scroll(to: NSPoint(x: 0, y: 120))
            editor.scrollView.reflectScrolledClipView(editor.scrollView.contentView)
        }
        func holds(_ step: String) {
            XCTAssertIdentical(window.firstResponder, editor.textView, "\(step): the editor keeps the focus")
            XCTAssertEqual(editor.textView.selectedRange(), selection, "\(step): and its selection")
            XCTAssertEqual(editor.scrollView.contentView.bounds.origin.y, 120, accuracy: 0.5, "\(step): and its scroll")
        }
        focus()
        let probe = try XCTUnwrap(host.viewForTesting(id: .named("probe-doc1")) as? WorkspaceProbeView)
        let side = try XCTUnwrap(host.viewForTesting(id: .named("probe-tool3")) as? WorkspaceProbeView)
        let moves = (probe.windowMoves, side.windowMoves)
        let revision = layout.wrappedValue.revision

        settle(host, size: NSSize(width: 600, height: 1000))
        XCTAssertEqual(layout.wrappedValue.variant, .portrait)
        holds("turned tall")
        XCTAssertEqual(writes, 1, "one write for the crossing")
        XCTAssertEqual(layout.wrappedValue.revision, revision, "and no edit")
        settle(host, size: NSSize(width: 600, height: 1000))
        XCTAssertEqual(writes, 1, "the same side of the line writes nothing")
        XCTAssertIdentical(host.viewForTesting(id: .named("editor-1")), editor)
        XCTAssertIdentical(host.viewForTesting(id: .named("probe-tool3")), side, "a tool the tall tree leaves out stays mounted")
        XCTAssertTrue(side.isHiddenOrHasHiddenAncestor)

        settle(host, size: NSSize(width: 1000, height: 600))
        XCTAssertEqual(layout.wrappedValue.variant, .landscape)
        XCTAssertFalse(side.isHiddenOrHasHiddenAncestor, "and shows again where the wide tree places it")
        holds("turned wide")
        let d1 = try XCTUnwrap(layout.wrappedValue.openTabs.first { $0.item == .document(1) }?.id)
        try layout.wrappedValue.maximize(d1)
        settle(host, size: NSSize(width: 1000, height: 600))
        XCTAssertTrue(side.isHiddenOrHasHiddenAncestor, "a maximized editor covers the whole workspace")
        holds("maximized")
        try layout.wrappedValue.restore(d1)
        settle(host, size: NSSize(width: 1000, height: 600))
        XCTAssertFalse(side.isHiddenOrHasHiddenAncestor)
        holds("restored")

        let t3 = try XCTUnwrap(layout.wrappedValue.openTabs.first { $0.item == .tool(3) }?.id)
        try layout.wrappedValue.maximize(t3)
        settle(host, size: NSSize(width: 1000, height: 600))
        XCTAssertTrue(editor.isHiddenOrHasHiddenAncestor, "a tool filling the workspace covers the editor")
        XCTAssertNotIdentical(window.firstResponder, editor.textView, "a covered editor gives up the focus")
        try layout.wrappedValue.restore(t3)
        settle(host, size: NSSize(width: 1000, height: 600))
        XCTAssertIdentical(host.viewForTesting(id: .named("editor-1")), editor, "one editor through it all")
        XCTAssertEqual(probe.windowMoves, moves.0, "never out of its window")
        XCTAssertEqual(side.windowMoves, moves.1)
    }

    /// The view standing at the place `id` of the workspace.
    private func placed(_ id: ElementID?, in host: AppKitRuntime, to surface: NSView) throws -> NSView {
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        return try XCTUnwrap(owner.children.first { $0.id == id }.flatMap { $0.native as? AppKitElement }?.view)
    }

    private func groupPlaces(_ host: AppKitRuntime, _ node: SplitNodeID) throws -> SplitWorkspaceGroup {
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        var found: SplitWorkspaceGroup?
        func walk(_ part: SplitWorkspaceNode) {
            switch part {
            case .group(let group): if group.node == node { found = group }
            case .branch(let branch): branch.children.forEach { walk($0.content) }
            }
        }
        walk(arrangement.root)
        return try XCTUnwrap(found)
    }

    /// A tab wears the library's styles where the application files no sheet, and a tab left for another loses the
    /// ground its shown style gave it once the change has run its course.
    func testATabLeftForAnotherLosesItsShownGround() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        let host = running(layout, texts: texts, reducesMotion: false)
        defer { host.finish() }
        let surface = try arrange(host)
        let docs = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0]
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        func ground(_ id: ElementID) -> Int {
            guard case .color(_, _, _, let alpha)? = owner.children.first(where: { $0.id == id })?.value(.background)
            else { return 0 }
            return Int(alpha)
        }
        let first = try groupPlaces(host, docs).tabs[0]
        XCTAssertGreaterThan(ground(first), 0, "the shown tab on its ground")

        let second = try XCTUnwrap(layout.wrappedValue.tabs(in: docs).last?.id)
        try layout.wrappedValue.select(second)
        for _ in 0..<120 {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
            host.displayFrameForTesting()
            surface.layoutSubtreeIfNeeded()
        }
        XCTAssertEqual(ground(try groupPlaces(host, docs).tabs[0]), 0, "the tab left for another stands plain")
    }

    func testANarrowRoomShowsTheActivePanelAloneWithItsPickerAndResizingWritesNothing() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        var writes = 0
        layout.storage.keep = { _ in writes += 1 }
        let host = running(layout, texts: texts)
        defer { host.finish() }
        let surface = try arrange(host)
        func lay(_ width: CGFloat) {
            host.runtime.pump.turn()
            surface.frame = NSRect(x: 0, y: 0, width: width, height: 600)
            surface.layoutSubtreeIfNeeded()
        }
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("workspace")))
        let arrangement = try XCTUnwrap(owner.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:)))
        let picker = try placed(arrangement.picker, in: host, to: surface)
        let docs = try XCTUnwrap(host.viewForTesting(id: .named("fill-doc1"))), side = try XCTUnwrap(host.viewForTesting(id: .named("fill-tool3")))
        // The panels' minimums decide, whatever their headers measure: the least room the workspace asks for.
        let least = try XCTUnwrap(owner.splitPresentation?.size(width: 0, height: 600).width)
        for width in [least, 1000.0] {
            lay(width)
            XCTAssertTrue(picker.isHiddenOrHasHiddenAncestor, "\(width): every panel fits, no picker")
            XCTAssertFalse(side.isHiddenOrHasHiddenAncestor)
        }
        let inset = docs.convert(docs.bounds, to: surface).minX
        XCTAssertGreaterThan(least, 8 + 4 * inset, "every column's header takes room of its own")

        lay(least - 1)
        XCTAssertFalse(docs.isHiddenOrHasHiddenAncestor, "the active panel alone")
        XCTAssertTrue(side.isHiddenOrHasHiddenAncestor)
        XCTAssertFalse(picker.isHiddenOrHasHiddenAncestor)
        // Before what shows the tabs in the room left: the tabs, their button, or the `…` listing them.
        let active = try XCTUnwrap(layout.wrappedValue.active)
        let group = try groupPlaces(host, active)
        let tabs = try [group.tabs.first, group.tabPicker, group.menuWithTabs].compactMap { $0 }
            .map { try placed($0, in: host, to: surface) }.first { !$0.isHiddenOrHasHiddenAncestor }
        let shown = try XCTUnwrap(tabs, "the tabs, their button or the menu listing them stands")
        XCTAssertLessThan(picker.convert(picker.bounds, to: surface).maxX, shown.convert(shown.bounds, to: surface).minX + 0.5,
                          "the picker before the tabs")
        XCTAssertEqual(writes, 0, "a narrow room is a way of showing, no edit")

        let sideGroup = layout.wrappedValue.groups(in: layout.wrappedValue.regions[2])[0]
        try layout.wrappedValue.activate(sideGroup)
        lay(least - 1)
        XCTAssertFalse(side.isHiddenOrHasHiddenAncestor, "the chosen panel shows")
        XCTAssertTrue(docs.isHiddenOrHasHiddenAncestor)
        lay(1000)
        XCTAssertFalse(docs.isHiddenOrHasHiddenAncestor, "a wide room shows every panel again")
        XCTAssertTrue(picker.isHiddenOrHasHiddenAncestor)
        XCTAssertEqual(writes, 1, "the choice alone wrote")
    }

    func testEscapeReturnsTheMaximizationWhileTheEditorKeepsTheKeyboard() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        let host = running(layout, texts: texts)
        defer { host.finish() }
        _ = try arrange(host)
        let d1 = try XCTUnwrap(layout.wrappedValue.openTabs.first { $0.item == .document(1) }?.id)
        try layout.wrappedValue.maximize(d1)
        _ = try arrange(host)
        let editor = try XCTUnwrap(host.viewForTesting(id: .named("editor-1")) as? AppKitTextEditorView)
        let window = try XCTUnwrap(editor.window)
        XCTAssertTrue(window.makeFirstResponder(editor.textView))
        let escape = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53))
        XCTAssertNil(AppKitWindow.offered(escape), "the workspace takes Escape from the editor holding the keyboard")
        _ = try arrange(host)
        XCTAssertFalse(layout.wrappedValue.isMaximized(d1), "and returns the maximization")
        XCTAssertIdentical(window.firstResponder, editor.textView, "the editor keeps the keyboard")
        XCTAssertNotNil(AppKitWindow.offered(escape), "with nothing maximized, Escape goes on as before")
    }

    func testRightToLeftTheMenuStandsAtTheHeadersLogicalEnd() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        let host = running(layout, texts: texts, direction: .rightToLeft)
        defer { host.finish() }
        let surface = try arrange(host)
        let docs = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0]
        let places = try groupPlaces(host, docs)
        let menuFrame = try placed(places.menu, in: host, to: surface)
        let first = try placed(places.tabs.first, in: host, to: surface)
        XCTAssertLessThan(menuFrame.convert(menuFrame.bounds, to: surface).maxX, first.convert(first.bounds, to: surface).minX,
                          "the menu at the left, where a right-to-left header ends")
        let fill = try frame(of: "fill-doc1", in: host, to: surface)
        XCTAssertGreaterThan(fill.minX, 400, "the documents' column stands at the right")
    }

    func testAClosedTabReleasesItsContent() throws {
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        let host = running(layout, texts: texts)
        defer { host.finish() }
        weak var editor: NSView?, probe: NSView?
        let second = try autoreleasepool { () throws -> SplitTabID in
            _ = try arrange(host)
            let docs = layout.wrappedValue.groups(in: layout.wrappedValue.regions[0])[0]
            let second = layout.wrappedValue.tabs(in: docs)[1].id
            try layout.wrappedValue.select(second)
            _ = try arrange(host)
            editor = host.viewForTesting(id: .named("editor-2"))
            probe = host.viewForTesting(id: .named("probe-doc2"))
            return second
        }
        XCTAssertNotNil(editor)
        XCTAssertNotNil(probe)

        try autoreleasepool {
            try layout.wrappedValue.close(.tab(second))
            _ = try arrange(host)
            host.runtime.pump.turn()
        }
        XCTAssertNil(editor, "a closed tab's editor is released")
        XCTAssertNil(probe, "and every view of its content")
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

    /// An edit carries each shown place from where it stands to where the edit puts it, a new destination bends it
    /// from where it has reached, and a place that stood hidden takes its new place at once rather than fly there.
    func testAnEditCarriesShownPlacesAndAPlaceShownAgainTakesItsPlaceAtOnce() throws {
        var now = 0.0
        let layout = State(wrappedValue: Self.studio()), texts = State(wrappedValue: ["A", "B"])
        let host = running(layout, texts: texts, reducesMotion: false, clock: { now })
        defer { host.finish() }
        let surface = try arrange(host)
        func minimum(_ id: String) throws -> NSPoint { try frame(of: id, in: host, to: surface).origin }
        func wind(to time: Double) {
            now = time
            host.advanceAnimationsForTesting()
            surface.layoutSubtreeIfNeeded()
        }
        XCTAssertEqual(try minimum("fill-tool3").x, 509, accuracy: 0.5, "the first arrangement stands in place")

        let model = layout.wrappedValue
        let bottom = model.groups(in: model.regions[1])[0], side = model.groups(in: model.regions[2])[0]
        let tool1 = model.tabs(in: bottom)[0].id, tool2 = model.tabs(in: bottom)[1].id
        let tool3 = model.tabs(in: side)[0].id
        try layout.wrappedValue.maximize(tool3)
        _ = try arrange(host)
        XCTAssertEqual(try minimum("fill-tool3").x, 509, accuracy: 0.5, "a place sets out from where it stood")
        wind(to: 100)
        let midway = try minimum("fill-tool3").x
        XCTAssertLessThan(midway, 508)
        XCTAssertGreaterThan(midway, 6)
        try layout.wrappedValue.restore(tool3)
        _ = try arrange(host)
        XCTAssertEqual(try minimum("fill-tool3").x, midway, accuracy: 0.5, "a new destination bends it where it stands")
        wind(to: 1000)
        XCTAssertEqual(try minimum("fill-tool3").x, 509, accuracy: 0.5, "and it lands in its slot")

        try layout.wrappedValue.select(tool2)
        _ = try arrange(host)
        wind(to: 2000)
        let below = try minimum("fill-tool2")
        try layout.wrappedValue.move(.tab(tool1), to: .group(side))
        XCTAssertEqual(layout.wrappedValue.selected(in: side), tool1)
        _ = try arrange(host)
        let shown = try minimum("fill-tool1")
        wind(to: 3000)
        XCTAssertEqual(shown.y, try minimum("fill-tool1").y, accuracy: 0.5, "a hidden tab shown elsewhere stands there at once")

        try layout.wrappedValue.move(.tab(tool2), to: .group(side))
        _ = try arrange(host)
        XCTAssertEqual(try minimum("fill-tool2").y, below.y, accuracy: 0.5, "a shown tab sets out from where it stood")
        wind(to: 4000)
        XCTAssertEqual(try minimum("fill-tool2").y, shown.y, accuracy: 0.5, "and lands in its new group")
    }
}
#endif
