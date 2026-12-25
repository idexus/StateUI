// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

private enum Pane: String { case files }

extension PersistentKey where Value == SplitViewLayout {
    fileprivate static let editor = PersistentKey("test.editorSplit")
}

/// A split lent a layout, and a body that never reads it - only lends it.
@MainActor
private struct Editor: View {
    static var bodies = 0
    @State var split = SplitViewLayout()

    var body: some View {
        Editor.bodies += 1
        return SplitView(.horizontal, layout: $split) {
            Text("Source").id("source")
            Text("Preview").id("preview")
        }
    }
}

/// A split view's layout lent by a state: what the user sizes lands in it under each panel's key, what it holds is
/// shown for the panels standing now, and it is written down and read back as text.
@MainActor
final class SplitViewLayoutTests: XCTestCase {
    override func setUp() async throws {
        PersistentStore.shared.forgetAll()
    }

    override func tearDown() async throws {
        PersistentStore.shared.forgetAll()
    }

    private func split(_ layout: State<SplitViewLayout>, _ orientation: Orientation = .horizontal, third: Bool = true,
                       sourceLength: GridLength = .fill) -> Node {
        SplitView(orientation, layout: layout.projectedValue) {
            Text("Source").id("source").splitLength(sourceLength)
            Text("Seven").id(7)
            if third { Text("Third") }
            Text("Files").id(Pane.files)
        }.node
    }

    private func panels(_ patch: HostPatch) -> [ElementID] {
        patch.children.filter { $0.type != SplitDividerContract.nodeType }.map(\.id)
    }

    /// The user's sizes along `orientation` for `ids`, `values` in order, made against `ids` as they stand.
    private func made(_ ids: [ElementID], _ values: [Double], _ orientation: Orientation = .horizontal,
                      slack: Double = 0) -> MemberValue {
        SplitViewAdjustment(panels: ids, adjustment: SplitAdjustment(orientation: orientation, sizes: zip(ids, values).map {
            SplitElementAdjustment(element: $0, declared: .fill, value: .proportional($1))
        }, slackWeight: slack)).memberValue
    }

    /// A resize the user completes lands in the lent layout, each panel under its key: its id's own text, its
    /// number, the raw value of the case it is, else its place.
    func testAResizeLandsInTheLentLayoutUnderEachPanelsKey() throws {
        let layout = State(wrappedValue: SplitViewLayout())
        let renders = Renders()
        let first = renders.render(split(layout))
        let ids = panels(first)
        XCTAssertTrue(renders.fire(try XCTUnwrap(first.events?[.resized]), with: [made(ids, [1.5, 0.5, 1, 1])]))

        let axis = try XCTUnwrap(layout.wrappedValue.axes.first)
        XCTAssertEqual(axis.panels.map(\.key), [.text("source"), .number(7), .position(2), .text("files")])
        XCTAssertEqual(axis.panels.map(\.adjustment.value), [.proportional(1.5), .proportional(0.5), .proportional(1), .proportional(1)])
    }

    /// A layout the program writes - one read back from text another launch wrote - is shown on the panels its keys
    /// name, as the split's adjustments.
    func testALayoutWrittenIsShownOnThePanelsItsKeysName() throws {
        let layout = State(wrappedValue: SplitViewLayout())
        let renders = Renders()
        let ids = panels(renders.render(split(layout)))
        let text = """
            {"version":1,"axes":[{"orientation":"horizontal","slack":0,"panels":[\
            {"text":"source","declared":{"kind":"proportional","value":1},"size":{"kind":"proportional","value":2}},\
            {"number":7,"declared":{"kind":"proportional","value":1},"size":{"kind":"proportional","value":1}},\
            {"position":2,"declared":{"kind":"proportional","value":1},"size":{"kind":"proportional","value":1}},\
            {"text":"files","declared":{"kind":"proportional","value":1},"size":{"kind":"proportional","value":3}}]}]}
            """
        layout.wrappedValue = try XCTUnwrap(JSONText.read(SplitViewLayout.self, from: text))
        let shown = try XCTUnwrap(renders.revisit(changed: [ObjectIdentifier(layout.storage)]).properties[.adjustments])

        let sizes = try XCTUnwrap([SplitAdjustment](memberValue: shown)?.first?.sizes)
        XCTAssertEqual(sizes.map(\.element), ids)
        XCTAssertEqual(sizes.map(\.value), [.proportional(2), .proportional(1), .proportional(1), .proportional(3)])
    }

    /// A size that fits no panel standing now - its panel gone, or declared otherwise - is not shown, and the render
    /// writes nothing into the layout: the panel standing so again shows it again.
    func testASizeThatFitsNoPanelIsNotShownAndNotDropped() throws {
        let layout = State(wrappedValue: SplitViewLayout())
        let renders = Renders()
        let first = renders.render(split(layout))
        XCTAssertTrue(renders.fire(try XCTUnwrap(first.events?[.resized]), with: [made(panels(first), [1.5, 0.5, 1, 1])]))
        _ = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))
        let kept = layout.wrappedValue

        let narrowed = renders.render(split(layout, third: false, sourceLength: .fixed(200)))
        let shown = try XCTUnwrap([SplitAdjustment](memberValue: try XCTUnwrap(narrowed.properties[.adjustments])))
        XCTAssertEqual(shown.first?.sizes.count, 2, "seven and files: the source declared otherwise, the third gone")
        XCTAssertEqual(shown.first?.slackWeight, 0)
        XCTAssertEqual(layout.wrappedValue, kept, "nothing dropped by a render")

        let again = renders.render(split(layout))
        let back = try XCTUnwrap([SplitAdjustment](memberValue: try XCTUnwrap(again.properties[.adjustments])))
        XCTAssertEqual(back.first?.sizes.count, 4, "every panel standing as sized again")
    }

    func testEditedAdjustmentsFollowPanelKeysAndReachTheRenderedSplit() throws {
        let state = State(wrappedValue: SplitViewLayout())
        let renders = Renders()
        let root = renders.render(split(state))
        let ids = panels(root)
        XCTAssertTrue(renders.fire(try XCTUnwrap(root.events?[.resized]), with: [made(ids, [2, 1, 1, 1], slack: 0.5)]))
        var kept = state.wrappedValue
        let source = try XCTUnwrap(kept[panel: .text("source"), along: .horizontal])
        XCTAssertEqual(source.declared, .fill)
        XCTAssertEqual(source.value, .proportional(2))
        XCTAssertEqual(kept[slackAlong: .horizontal], 0.5)

        kept[panel: .number(7), along: .vertical] = source
        kept[panel: .text("source"), along: .horizontal] = SplitPanelAdjustment(declared: .fill, value: .proportional(3))
        kept[slackAlong: .horizontal] = 0.75
        let restored = try XCTUnwrap(SplitViewLayout(persistentValue: kept.persistentValue))
        XCTAssertEqual(restored[panel: .number(7), along: .vertical], source)
        XCTAssertEqual(restored, kept)
        state.wrappedValue = restored
        let rendered = renders.revisit(changed: [ObjectIdentifier(state.storage)])
        let shown = try XCTUnwrap(rendered.properties[.adjustments].flatMap([SplitAdjustment].init(memberValue:)))
        XCTAssertEqual(shown.first?.sizes.first?.value, .proportional(3))
        XCTAssertEqual(shown.first?.slackWeight, 0.75)
        kept[panel: .number(7), along: .vertical] = nil
        XCTAssertNil(kept[panel: .number(7), along: .vertical])
        XCTAssertNil(SplitPanelAdjustment(declared: .fixed(10), value: .fixed(20)))
        XCTAssertNil(SplitPanelAdjustment(declared: .proportional(0), value: .fill))
        XCTAssertNil(SplitPanelAdjustment(declared: .fill, value: .proportional(.infinity)))
        XCTAssertNil(SplitPanelAdjustment(declared: .automatic, value: .fixed(-1)))
        XCTAssertNotNil(SplitPanelAdjustment(declared: .automatic, value: .proportional(0)))
    }

    /// The sizes of each axis are kept: a split sized across, turned and sized down, keeps both, and shows each
    /// along its own axis.
    func testEachAxisKeepsItsOwnSizes() throws {
        let layout = State(wrappedValue: SplitViewLayout())
        let renders = Renders()
        let across = renders.render(split(layout))
        let resized = try XCTUnwrap(across.events?[.resized])
        let ids = panels(across)
        XCTAssertTrue(renders.fire(resized, with: [made(ids, [2, 1, 1, 1])]))
        _ = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))
        _ = renders.render(split(layout, .vertical))
        XCTAssertTrue(renders.fire(resized, with: [made(ids, [1, 1, 1, 3], .vertical)]))
        let shown = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))

        XCTAssertEqual(layout.wrappedValue.axes.map(\.orientation), [.horizontal, .vertical])
        let both = try XCTUnwrap([SplitAdjustment](memberValue: try XCTUnwrap(shown.properties[.adjustments])))
        XCTAssertEqual(both.map(\.orientation), [.horizontal, .vertical], "each shown along its own axis")
        XCTAssertEqual(both.first?.sizes.map(\.value).first, .proportional(2), "the horizontal sizes kept")
    }

    /// One layout is always one text, read back as itself; text of another version, or no layout, leaves the layout
    /// declared under a persistent key.
    func testALayoutIsOneTextAndBrokenTextLeavesTheDeclaredOne() throws {
        let layout = State(wrappedValue: SplitViewLayout())
        let renders = Renders()
        let first = renders.render(split(layout))
        XCTAssertTrue(renders.fire(try XCTUnwrap(first.events?[.resized]), with: [made(panels(first), [1.5, 0.5, 1, 1])]))
        let text = try JSONText.write(layout.wrappedValue)
        XCTAssertEqual(try JSONText.write(layout.wrappedValue), text)
        XCTAssertEqual(JSONText.read(SplitViewLayout.self, from: text), layout.wrappedValue)

        let other = text.replacing("\"version\":1", with: "\"version\":2")
        for broken in ["{", "", other, "{\"version\":1,\"axes\":[{\"orientation\":\"up\",\"slack\":0,\"panels\":[]}]}"] {
            PersistentStore.shared.forgetAll()
            PersistentStore.shared.reads { name, _ in name == "test.editorSplit" ? .string(broken) : nil }
            let kept = State(wrappedValue: SplitViewLayout(), persistentKey: .editor)
            XCTAssertEqual(kept.wrappedValue, SplitViewLayout(), broken)
        }
    }

    /// A resize the user completes rebuilds no body that only lends the layout: the split alone shows it.
    func testAResizeRebuildsNoBodyThatOnlyLendsTheLayout() throws {
        let renders = Renders()
        Editor.bodies = 0
        let first = renders.render(Editor().node)
        XCTAssertEqual(Editor.bodies, 1)
        let splitPatch = first.type == SplitViewContract.nodeType
            ? first : try XCTUnwrap(first.children.first { $0.type == SplitViewContract.nodeType })
        XCTAssertTrue(renders.fire(try XCTUnwrap(splitPatch.events?[.resized]), with: [made(panels(splitPatch), [1.5, 0.5])]))
        let update = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))

        XCTAssertEqual(Editor.bodies, 1, "no body rebuilt")
        let splitUpdate = update.type == SplitViewContract.nodeType
            ? update : update.children.first { $0.type == SplitViewContract.nodeType }
        XCTAssertNotNil(splitUpdate?.properties[.adjustments], "the split shows it")
    }

    /// WHAT A SPLIT WRITES IT READS BACK, two ids of one saved name told apart by their places.
    func testDistinctPanelIDsCannotProduceAnUnreadableLayout() throws {
        let layout = State(wrappedValue: SplitViewLayout())
        let renders = Renders()
        let first = renders.render(
            SplitView(.horizontal, layout: layout.projectedValue) {
                ItemsView(["A"]) { Text($0) }
                    .id(Pane.files).onCreated {}
                Text("Preview").id("files")
            }.node)

        let ids = panels(first)
        XCTAssertEqual(Set(ids).count, 2)
        XCTAssertTrue(renders.fire(try XCTUnwrap(first.events?[.resized]),
                                   with: [made(ids, [1.5, 0.5])]))
        let saved = layout.wrappedValue
        let axis = try XCTUnwrap(saved.axes.first)
        XCTAssertEqual(Set(axis.panels.map(\.key)).count, 2,
                       "two panels were saved under one key")
        XCTAssertEqual(SplitViewLayout(persistentValue: saved.persistentValue),
                       saved, "the split cannot read what it wrote")
    }

    /// A PANEL IS KNOWN BY ITS NUMBER WHATEVER INTEGER IT IS WRITTEN IN.
    func testAnIntegerBackedPanelKeepsItsNumber() throws {
        enum Document: Int16 { case draft = 7 }

        let layout = State(wrappedValue: SplitViewLayout())
        let renders = Renders()
        let first = renders.render(
            SplitView(.horizontal, layout: layout.projectedValue) {
                Text("Draft").id(Document.draft)
                Text("Preview").id("preview")
            }.node)
        XCTAssertTrue(renders.fire(try XCTUnwrap(first.events?[.resized]),
                                   with: [made(panels(first), [1.5, 0.5])]))

        let saved = layout.wrappedValue
        XCTAssertEqual(saved[panel: .number(7), along: .horizontal]?.value,
                       .proportional(1.5),
                       "the integer-backed panel was saved by position")
        XCTAssertNil(saved[panel: .position(0), along: .horizontal])
    }

    /// A PANEL KEPT FOLDED THROUGH A CHANGE OF ITS PLACE is not told to open.
    func testATransferredPositionDoesNotClearTheSameAdjustment() throws {
        enum Document: Hashable { case draft }
        let layout = State(wrappedValue: SplitViewLayout())
        let renders = Renders()
        let folded = try XCTUnwrap(SplitPanelAdjustment(
            declared: .fill, value: .proportional(0)))

        func tree(_ tools: Bool) -> Node {
            SplitView(.horizontal, layout: layout.projectedValue) {
                if tools { Text("Tools").id("tools") }
                Text("Draft").id(Document.draft)
                Text("Preview").id("preview")
            }.node
        }

        layout.wrappedValue[panel: .position(0), along: .horizontal] = folded
        let first = renders.render(tree(false))
        let original = try XCTUnwrap(first.properties[.adjustments])

        var next = SplitViewLayout()
        next[panel: .position(1), along: .horizontal] = folded
        layout.wrappedValue = next
        let update = renders.render(
            tree(true), changed: [ObjectIdentifier(layout.storage)])

        XCTAssertEqual(renders.elements.first?.properties[.adjustments],
                       original)
        XCTAssertFalse(update.clearedProperties.contains(.adjustments),
                       "the same folded panel was told to open")
    }
}
