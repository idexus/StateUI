// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class SplitViewTests: XCTestCase {
    func testTheSplitAddsADividerOnlyBetweenPanels() throws {
        let renders = Renders()
        XCTAssertNil(renders.render(SplitView(.horizontal).node).arrangement?.first)
        let one = renders.render(SplitView(.horizontal) { Text("One").id("one") }.node)
        XCTAssertEqual(one.arrangement, [.named("one")])

        let split = SplitView(.horizontal) {
            Text("One").id("one")
            Text("Two").id("two").splitLength(.proportional(2))
            Text("Three").id("three")
        }
        .dividerThickness(9)
        .toolbar { ToolbarButton("Save").onClicked {} }
        let full = renders.renderFromScratch(split.node)
        let boundaries = full.children.filter { $0.type == .splitDivider }
        XCTAssertEqual(boundaries.map { $0.properties[.after] }, [.string("one"), .string("two")])
        XCTAssertTrue(boundaries.allSatisfy { $0.children.isEmpty })
        XCTAssertEqual(full.child("two")?.properties[.splitLength], GridLength.proportional(2).memberValue)
        XCTAssertEqual(full.properties[.dividerThickness], .number(9))
    }

    func testReorderingKeyedPanelsKeepsTheDividersWithTheirFirstPanels() throws {
        func split(_ ids: [String], axis: Orientation = .horizontal) -> Node {
            SplitView(axis) { ForEach(ids) { TextField($0) } }.node
        }
        let renders = Renders()
        let first = renders.render(split(["a", "b", "c"]))
        let old = first.children.filter { $0.type == .splitDivider }
        XCTAssertEqual(old.count, 2)

        let turned = renders.render(split(["a", "b", "c"], axis: .vertical))
        XCTAssertNil(turned.arrangement)
        XCTAssertFalse(turned.replace)
        let changed = renders.render(split(["b", "a", "c"], axis: .vertical))
        XCTAssertEqual(changed.arrangement, [.named("b"), old[1].id, .named("a"), old[0].id, .named("c")])
    }

    func testPositionalPanelsKeepTheirControlsBesideGeneratedDividers() {
        func split(_ suffix: String) -> Node {
            var node = SplitView(.horizontal).node
            node.children = [TextField("First").node, TextField("Second" + suffix).node, TextField("Third").node]
            return node
        }
        let renders = Renders()
        let initial = renders.render(split(""))
        XCTAssertEqual(initial.children.compactMap(\.type), [.textField, .splitDivider, .textField, .splitDivider, .textField])
        let edited = renders.render(split("!"))
        XCTAssertNil(edited.arrangement)
        XCTAssertFalse(edited.subtree.contains(where: \.replace))
    }

    func testADividerReportUpdatesOnlyItsDecorativeSubtree() throws {
        let renders = Renders()
        let split = SplitView(.horizontal) {
            Text("First").id("first")
            Text("Second").id("second")
            Text("Third").id("third")
        }.divider { context in
            Text(context.isHovered ? "Hover" : "Idle")
        }
        let first = renders.render(split.node)
        let divider = try XCTUnwrap(first.children.first { $0.type == .splitDivider })
        let drawing = try XCTUnwrap(divider.children.first)
        XCTAssertEqual(drawing.properties[.ignoresInput], .bool(true))
        XCTAssertEqual(drawing.properties[.accessibilityPresence], AccessibilityPresence.hiddenWithContents.memberValue)
        let event = try XCTUnwrap(divider.events?[.contextChanged])
        let hovered = SplitDividerContext(orientation: .vertical, isHovered: true, isFocused: false, isResizing: false,
                                         isRevealed: true, isDropTarget: false, isAdjustable: true)
        XCTAssertTrue(renders.fire(event, with: [hovered.memberValue]))
        let update = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))
        XCTAssertEqual(update.children.map(\.id), [divider.id])
        XCTAssertTrue(update.subtree.contains { $0.properties[.text] == .string("Hover") })
        XCTAssertFalse(update.subtree.contains(where: \.replace))
    }

    func testACommittedSizeSurvivesARedescriptionAndIsForgottenWhenItsPanelLeaves() throws {
        func split(_ ids: [String]) -> Node { SplitView(.horizontal) { ForEach(ids) { Text($0) } }.node }
        let renders = Renders()
        let first = renders.render(split(["a", "b"]))
        let change = SplitAdjustment(orientation: .horizontal, sizes: [
            SplitElementAdjustment(element: .named("a"), declared: .fill, value: .proportional(1.5)),
            SplitElementAdjustment(element: .named("b"), declared: .fill, value: .proportional(0.5)),
        ], slackWeight: 0)
        let event = try XCTUnwrap(first.events?[.resized])
        XCTAssertTrue(renders.fire(event, with: [SplitViewAdjustment(panels: [.named("a"), .named("b")], adjustment: change).memberValue]))
        XCTAssertEqual(renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys)).properties[.adjustments], [change].memberValue)
        XCTAssertNil(renders.render(split(["a", "b"])).properties[.adjustments])

        let pruned = try XCTUnwrap(renders.render(split(["a"])).properties[.adjustments])
        XCTAssertEqual([SplitAdjustment](memberValue: pruned)?.first?.sizes.map(\.element), [.named("a")])
        let stale = SplitAdjustment(orientation: .horizontal, sizes: change.sizes, slackWeight: 4)
        XCTAssertTrue(renders.fire(event, with: [SplitViewAdjustment(panels: [.named("a"), .named("b")], adjustment: stale).memberValue]))
        XCTAssertNil(renders.render(split(["a"])).properties[.adjustments])
    }

    /// A resize made against panels that stand otherwise now - another order, a panel between the pair - records
    /// nothing; one made against the panels as they stand records.
    func testAResizeMadeAgainstPanelsStandingOtherwiseNowRecordsNothing() throws {
        func split(_ ids: [String]) -> Node { SplitView(.horizontal) { ForEach(ids) { Text($0) } }.node }
        let change = SplitAdjustment(orientation: .horizontal, sizes: [
            SplitElementAdjustment(element: .named("a"), declared: .fill, value: .proportional(1.5)),
            SplitElementAdjustment(element: .named("b"), declared: .fill, value: .proportional(0.5)),
        ], slackWeight: 0)
        let made = SplitViewAdjustment(panels: [.named("a"), .named("b"), .named("c")], adjustment: change)
        for standing in [["a", "c", "b"], ["a", "x", "b", "c"]] {
            let renders = Renders()
            let event = try XCTUnwrap(renders.render(split(["a", "b", "c"])).events?[.resized])
            _ = renders.render(split(standing))
            XCTAssertTrue(renders.fire(event, with: [made.memberValue]))
            XCTAssertNil(renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys)).properties[.adjustments],
                         "made against a, b, c; standing \(standing)")
        }
        let renders = Renders()
        let event = try XCTUnwrap(renders.render(split(["a", "b", "c"])).events?[.resized])
        XCTAssertTrue(renders.fire(event, with: [made.memberValue]))
        XCTAssertEqual(renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys)).properties[.adjustments],
                       [change].memberValue, "made against the panels as they stand")
    }

    func testAChildChangingItsOwnLengthClearsOnlyItsAdjustment() throws {
        let length = State(wrappedValue: GridLength.fill)
        let renders = Renders()
        let first = renders.render(SplitView(.horizontal) {
            SizedPane(length: length.projectedValue).id("a")
            Text("B").id("b")
        }.node)
        let change = SplitAdjustment(orientation: .horizontal, sizes: [
            SplitElementAdjustment(element: .named("a"), declared: .fill, value: .proportional(1.5)),
            SplitElementAdjustment(element: .named("b"), declared: .fill, value: .proportional(0.5)),
        ], slackWeight: 0)
        let made = SplitViewAdjustment(panels: [.named("a"), .named("b")], adjustment: change)
        XCTAssertTrue(renders.fire(try XCTUnwrap(first.events?[.resized]), with: [made.memberValue]))
        _ = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))
        length.wrappedValue = .automatic
        let update = renders.revisit(changed: [ObjectIdentifier(length.storage)])
        XCTAssertEqual(update.child("a")?.properties[.splitLength], GridLength.automatic.memberValue)
        let value = try XCTUnwrap(update.properties[.adjustments])
        XCTAssertEqual([SplitAdjustment](memberValue: value)?.first?.sizes.map(\.element), [.named("b")])
    }

    func testAReportedPanelIdentityKeepsEveryBitAndItsNamespace() {
        let ids: [ElementID] = [.named("7"), .numbered(7), .numbered(Int.max), .numbered(Int.min)]
        for id in ids { XCTAssertEqual(ElementID(memberValue: id.memberValue), id) }
        XCTAssertNil(ElementID(memberValue: .number(1.5)))
        XCTAssertNil(ElementID(memberValue: .number(.nan)))
    }
}

private struct SizedPane: View {
    @Binding var length: GridLength
    var body: some View { Text("A").splitLength(length) }
}
