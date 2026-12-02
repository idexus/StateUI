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

    /// A standard look draws as the library's: `.dots` three dots and `.capsule` one capsule, shown while the dividers
    /// are revealed and in the accent under the pointer, while dragged or as a drop's destination; `.line` the
    /// platform's own line at rest - no drawing - and an accent line when lit; a drawing of the split's own over any
    /// look, and the platform's line where nothing is said.
    /// On a phone or a tablet, where a finger adjusts a divider, the dots and the capsule stand half as large again -
    /// each dot, the room between them, the dots' divider room where none is written, the capsule - and a desktop
    /// keeps 2, 2, 4 and 3 x 24; the lit line keeps its 2 points on both.
    func testOnAPhoneOrATabletTheMarksStandHalfAsLargeAgain() throws {
        let device = StandardEnvironment.device.info
        let standing = HostDeviceInfo(formFactor: device.formFactor, platform: device.platform, model: device.model,
                                      manufacturer: device.manufacturer, name: device.name,
                                      platformVersion: device.platformVersion, isVirtual: device.isVirtual)
        defer { HostBoundary.setDeviceInfo(standing) }
        func dots(on formFactor: FormFactor) -> (room: Double, workspace: Double, dot: [MemberValue?], spacing: MemberValue?) {
            HostBoundary.setDeviceInfo(HostDeviceInfo(formFactor: formFactor, platform: "", model: "", manufacturer: "",
                                                      name: "", platformVersion: "", isVirtual: nil))
            var stack = ZStack()
            stack.node.children = SplitDividerStyle.dots.drawing(SplitDividerContext(
                orientation: .vertical, isHovered: false, isFocused: false, isResizing: false, isRevealed: true,
                isDropTarget: false, isAdjustable: true))
            let drawing = Renders().render(stack.node)
            let row = drawing.subtree.first { $0.children.contains { $0.type == EllipseContract.nodeType } }
            return (DividedElementContract.defaultThickness(of: SplitViewContract.nodeType, style: .dots),
                    DividedElementContract.defaultThickness(of: SplitWorkspaceContract.nodeType, style: .dots),
                    drawing.subtree.filter { $0.type == EllipseContract.nodeType }.map { $0.properties[VisualElementContract.width.token] },
                    row?.properties[StackElementContract.spacing.token])
        }
        func mark(_ style: SplitDividerStyle, _ type: NodeType, lit: Bool = false) -> [MemberValue?] {
            var stack = ZStack()
            stack.node.children = style.drawing(SplitDividerContext(
                orientation: .vertical, isHovered: lit, isFocused: false, isResizing: false, isRevealed: true,
                isDropTarget: false, isAdjustable: true))
            let shape = Renders().render(stack.node).subtree.first { $0.type == type }
            return [shape?.properties[VisualElementContract.width.token], shape?.properties[VisualElementContract.height.token]]
        }
        for formFactor in [FormFactor.phone, .tablet] {
            let touched = dots(on: formFactor)
            XCTAssertEqual(mark(.capsule, CapsuleContract.nodeType), [.number(4.5), .number(36)], "\(formFactor)")
            XCTAssertEqual(mark(.line, RectangleContract.nodeType, lit: true).first, .number(2), "\(formFactor)")
            XCTAssertEqual(touched.room, 6, "\(formFactor)")
            XCTAssertEqual(touched.workspace, 6, "\(formFactor)")
            XCTAssertEqual(touched.dot, Array(repeating: .number(3), count: 3), "\(formFactor)")
            XCTAssertEqual(touched.spacing, .number(3), "\(formFactor)")
            HostBoundary.setPanelInset(10)
            XCTAssertEqual(DividedElementContract.defaultThickness(of: SplitWorkspaceContract.nodeType, style: .dots), 10,
                           "\(formFactor): a stated panel inset still comes first in a workspace")
            HostBoundary.setPanelInset(nil)
        }
        for formFactor in [FormFactor.desktop, .unknown] {
            let pointed = dots(on: formFactor)
            XCTAssertEqual(mark(.capsule, CapsuleContract.nodeType), [.number(3), .number(24)], "\(formFactor)")
            XCTAssertEqual(pointed.room, 4, "\(formFactor)")
            XCTAssertEqual(pointed.dot, Array(repeating: .number(2), count: 3), "\(formFactor)")
            XCTAssertEqual(pointed.spacing, .number(2), "\(formFactor)")
        }
    }

    func testADividerStyleDrawsTheStandardLook() throws {
        let accent = Renders().render(Rectangle().fill(Color.accent).node).properties[FilledShapeContract.fill.token]
        func context(hovered: Bool = false, focused: Bool = false, resizing: Bool = false, revealed: Bool) -> SplitDividerContext {
            SplitDividerContext(orientation: .vertical, isHovered: hovered, isFocused: focused, isResizing: resizing,
                                isRevealed: revealed, isDropTarget: false, isAdjustable: true)
        }
        func look(_ style: SplitDividerStyle, _ told: SplitDividerContext) -> HostPatch {
            var stack = ZStack()
            stack.node.children = style.drawing(told)
            return Renders().render(stack.node)
        }
        func shapes(_ drawing: HostPatch?, _ type: NodeType) -> [HostPatch] { drawing?.subtree.filter { $0.type == type } ?? [] }
        func fills(_ drawing: HostPatch?, _ type: NodeType) -> [MemberValue?] {
            shapes(drawing, type).map { $0.properties[FilledShapeContract.fill.token] }
        }

        XCTAssertEqual(shapes(look(.dots, context(revealed: true)), EllipseContract.nodeType).count, 3, "three dots")
        XCTAssertEqual(shapes(look(.dots, context(revealed: true)), EllipseContract.nodeType)
            .map { $0.properties[VisualElementContract.width.token] }, Array(repeating: .number(2), count: 3), "two points each")
        XCTAssertFalse(fills(look(.dots, context(revealed: true)), EllipseContract.nodeType).contains(accent), "quiet at rest")
        XCTAssertEqual(Set(fills(look(.dots, context(hovered: true, revealed: true)), EllipseContract.nodeType).map { $0 == accent }),
                       [true], "the accent under the pointer")
        XCTAssertTrue(look(.dots, context(revealed: false)).subtree.contains { $0.properties[.opacity] == .number(0) },
                      "gone till revealed")
        XCTAssertFalse(fills(look(.dots, context(focused: true, revealed: true)), EllipseContract.nodeType).contains(accent),
                       "a divider keeping the focus after a drag is quiet again")
        XCTAssertEqual(fills(look(.capsule, context(resizing: true, revealed: false)), CapsuleContract.nodeType), [accent],
                       "one capsule, in the accent while dragged")
        XCTAssertTrue(look(.line, context(revealed: true)).children.isEmpty, "the platform's line at rest")
        XCTAssertEqual(fills(look(.line, context(hovered: true, revealed: false)), RectangleContract.nodeType), [accent],
                       "an accent line under the pointer")
        XCTAssertEqual(shapes(look(.line, context(hovered: true, revealed: false)), RectangleContract.nodeType)
            .map { $0.properties[.verticalAlignment] }, [Alignment.fill.memberValue], "the divider's whole length")

        func drawn(_ split: SplitView) -> HostPatch? {
            Renders().render(split.node).children.first { $0.type == .splitDivider }?.children.first
        }
        let two = SplitView(.horizontal) { Text("First"); Text("Second") }
        XCTAssertEqual(shapes(drawn(two.dividerStyle(.dots)), EllipseContract.nodeType).count, 3, "the split draws its look")
        XCTAssertEqual(drawn(two.dividerStyle(.dots))?.properties[VisualElementContract.width.token], .number(4),
                       "in the dots' own narrower room where none is written")
        XCTAssertEqual(drawn(two.dividerStyle(.dots).dividerThickness(10))?.properties[VisualElementContract.width.token],
                       .number(10), "and in the room written")
        XCTAssertEqual(drawn(two.dividerStyle(.capsule))?.properties[VisualElementContract.width.token], .number(6),
                       "a capsule in a split's own 6")
        XCTAssertNil(drawn(two.dividerStyle(.line)), "the platform's line where the look draws nothing")
        let own = drawn(two.dividerStyle(.dots).divider { _ in Text("Own") })
        XCTAssertTrue(own?.subtree.contains { $0.properties[.text] == .string("Own") } == true, "the split's own drawing")
        XCTAssertTrue(shapes(own, EllipseContract.nodeType).isEmpty, "over any look")
        XCTAssertNil(drawn(two), "the platform's line where nothing is said")
    }

    /// A line at rest draws nothing - the platform's line stands - and still hears the pointer: hovered, it draws the
    /// accent line, and left, nothing again.
    func testALineAtRestHearsThePointerAndLightsUp() throws {
        let renders = Renders()
        let split = SplitView(.horizontal) { Text("First"); Text("Second") }.dividerStyle(.line)
        let first = renders.render(split.node)
        let divider = try XCTUnwrap(first.children.first { $0.type == .splitDivider })
        XCTAssertTrue(divider.children.isEmpty, "the platform's line at rest")
        let event = try XCTUnwrap(divider.events?[.contextChanged], "a line at rest still hears the pointer")
        let hovered = SplitDividerContext(orientation: .vertical, isHovered: true, isFocused: false, isResizing: false,
                                          isRevealed: true, isDropTarget: false, isAdjustable: true)
        XCTAssertTrue(renders.fire(event, with: [hovered.memberValue]))
        let update = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))
        XCTAssertTrue(update.subtree.contains { $0.type == RectangleContract.nodeType }, "the accent line under the pointer")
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
