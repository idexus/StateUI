// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

@MainActor
final class SplitGrabTests: XCTestCase {
    private final class Divider: PlacedView {
        var placedFrame = Rect.zero
    }

    func testGrabUsesTheStandingDividerAndIncludesTheLastMovementOnRelease() throws {
        Renderer.shared.setApplication(OneWindowApplication {
            SplitView(.horizontal) { Rectangle(); Rectangle() }.dividerThickness(8)
        })
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let node = try XCTUnwrap(runtime.tree.root?.first(type: .splitView))
        let divider = try XCTUnwrap(node.first(type: .splitDivider))
        let split = try XCTUnwrap(node.splitPresentation)
        let room = Rect(x: 0, y: 0, width: 208, height: 60)
        _ = split.places(in: room)
        let destination = try XCTUnwrap(divider.splitDividerInfo?.hit)
        let view = Divider()
        var previous = destination
        previous.x -= 40
        let animation = ArrangementMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
        for frame in [previous, destination] {
            runtime.travelingLayouts.place(view, mount: divider.mount, at: frame, stated: [], words: .none,
                natural: { _ in .zero }, enter: nil, in: animation, room: nil)
        }
        XCTAssertEqual(view.placedFrame, previous)
        XCTAssertNotNil(runtime.travelingLayouts.travel(of: divider.mount))
        XCTAssertTrue(split.hear(.drag(.began, x: 0, y: 0, from: .zero), on: divider, in: runtime))
        XCTAssertTrue(split.hear(.drag(.changed, x: 5, y: 0, from: .zero), on: divider, in: runtime))
        _ = split.places(in: room)
        XCTAssertEqual(split.slots[0]?.width, 65)
        XCTAssertTrue(split.hear(.drag(.ended, x: 12, y: 0, from: .zero), on: divider, in: runtime))
        _ = split.places(in: room)
        XCTAssertEqual(split.slots[0]?.width, 72)
    }

    /// A resize made against panes standing otherwise when it lands is refused, and the panes stand as the record
    /// keeps them, not where the hand left them.
    func testAResizeRefusedForPanesStandingOtherwisePutsThePanesBack() async throws {
        let order = State(wrappedValue: ["a", "b"])
        Renderer.shared.setApplication(OneWindowApplication {
            SplitView(.horizontal) { ForEach(order.wrappedValue) { Text($0).id($0) } }.dividerThickness(8)
        })
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let node = try XCTUnwrap(runtime.tree.root?.first(type: .splitView))
        let divider = try XCTUnwrap(node.first(type: .splitDivider))
        let split = try XCTUnwrap(node.splitPresentation)
        let room = Rect(x: 0, y: 0, width: 208, height: 60)
        _ = split.places(in: room)
        XCTAssertEqual(split.slots[0]?.width, 100)
        XCTAssertTrue(split.hear(.drag(.began, x: 0, y: 0, from: .zero), on: divider, in: runtime))
        order.wrappedValue = ["b", "a"]
        runtime.pump.turn()
        XCTAssertTrue(split.hear(.drag(.ended, x: 30, y: 0, from: .zero), on: divider, in: runtime))
        XCTAssertNil(node.value(SplitViewContract.adjustments.token), "refused: no record")
        for _ in 0..<5 {
            runtime.pump.turn()
            await Task.yield()
        }
        _ = split.places(in: room)
        XCTAssertEqual(split.slots.compactMap { $0?.width }, [100, 100], "the panes as the record keeps them")
    }

    /// A PANEL ON AN ANCHOR IS A PANEL AS ANY: the divider after it is dragged.
    func testAnAnchoredPanelKeepsAnAdjustableDivider() throws {
        Renderer.shared.setApplication(OneWindowApplication {
            SplitView(.horizontal) {
                ItemsView(["A"]) { Text($0) }
                    .id("files")
                    .onCreated {}
                Text("Preview").id("preview")
            }
            .dividerThickness(8)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let owner = try XCTUnwrap(runtime.tree.root?.first(type: .splitView))
        let divider = try XCTUnwrap(owner.first(type: .splitDivider))
        let split = try XCTUnwrap(owner.splitPresentation)
        let room = Rect(x: 0, y: 0, width: 208, height: 60)

        _ = split.places(in: room)
        XCTAssertEqual(divider.splitDividerInfo?.isAdjustable, true,
                       "the divider could not find the anchored panel")

        divider.setSplitDividerValue(120, in: runtime)
        XCTAssertNotNil(owner.value(SplitViewContract.adjustments.token), "the resize is recorded")
        runtime.pump.turn()
        _ = split.places(in: room)
        XCTAssertEqual(split.slots[0]?.width ?? 0, 120, accuracy: 0.01)
    }

    /// ONE COMPONENT STANDS IN TWO PANELS, the name it gives its own view the same in both.
    func testTwoPanelsCanHaveTheSameNameInsideTheirOwnAnchors() throws {
        Renderer.shared.setApplication(OneWindowApplication {
            SplitView(.horizontal) {
                Files()
                Files()
            }
            .dividerThickness(8)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let owner = try XCTUnwrap(runtime.tree.root?.first(type: .splitView))
        let panels = owner.children.filter { $0.type != .splitDivider }
        XCTAssertEqual(panels.count, 2)
        XCTAssertEqual(Set(panels.map(\.id)).count, 2)

        let split = try XCTUnwrap(owner.splitPresentation)
        _ = split.places(in: Rect(x: 0, y: 0, width: 208, height: 60))
        XCTAssertEqual(split.slots.compactMap { $0?.width }, [100, 100])
    }

    /// A PANEL'S LENGTH IS ITS VIEW'S, however many anchors it stands on and whoever says it: the divider after it is dragged, and
    /// stays where it was let go.
    func testAnAnchoredPanelsDividerIsDraggedWhateverSaysItsLength() async throws {
        for (anchored, turned) in [(false, false), (false, true), (true, false), (true, true)] {
            let said = "anchored \(anchored), from a state \(turned)"
            let length = State(wrappedValue: GridLength.fill)
            Renderer.shared.setApplication(OneWindowApplication {
                SplitView(.horizontal) {
                    if anchored {
                        if turned {
                            Files().splitLength(length.projectedValue)
                        } else {
                            Files().splitLength(.proportional(3)).onCreated {}
                        }
                    } else {
                        if turned {
                            Text("Files").splitLength(length.projectedValue)
                        } else {
                            Text("Files").splitLength(.proportional(3))
                        }
                    }
                    Text("Preview").id("preview")
                }
                .dividerThickness(8)
            })
            let runtime = HostRuntime.still()
            runtime.connectWindow()
            runtime.pump.turn()
            if turned {
                length.wrappedValue = .proportional(3)
                runtime.pump.turn()
            }
            let owner = try XCTUnwrap(runtime.tree.root?.first(type: .splitView))
            let divider = try XCTUnwrap(owner.first(type: .splitDivider))
            let split = try XCTUnwrap(owner.splitPresentation)
            let room = Rect(x: 0, y: 0, width: 208, height: 60)
            _ = split.places(in: room)
            XCTAssertEqual(split.slots[0]?.width ?? 0, 150, accuracy: 0.01, said)

            divider.setSplitDividerValue(120, in: runtime)
            XCTAssertNotNil(owner.value(SplitViewContract.adjustments.token), "refused: no record, \(said)")
            // A refusal is told in a task of its own, and puts the panes back.
            for _ in 0..<5 {
                runtime.pump.turn()
                await Task.yield()
            }
            _ = split.places(in: room)
            XCTAssertEqual(split.slots[0]?.width ?? 0, 120, accuracy: 0.01, "it sprang back, \(said)")
        }
    }

    /// A DIVIDER BEHIND A FOLD TAKES NO ADJUSTMENT, assistive technology's either.
    func testAnAdjustmentCannotResizeAnInnerSplitBehindAFold() throws {
        Renderer.shared.setApplication(OneWindowApplication {
            SplitView(.horizontal) {
                SplitView(.vertical) {
                    Rectangle().id("top")
                    Rectangle().id("bottom")
                }
                .dividerThickness(8)
                .splitLength(.fixed(0))
                .id("inner")

                Rectangle().id("preview")
            }
            .id("outer")
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()

        let outer = try XCTUnwrap(runtime.tree.root?.first(id: .named("outer")))
        let inner = try XCTUnwrap(outer.first(id: .named("inner")))
        let divider = try XCTUnwrap(inner.first(type: .splitDivider))
        let outside = try XCTUnwrap(outer.splitPresentation)
        let inside = try XCTUnwrap(inner.splitPresentation)

        _ = outside.places(in: Rect(x: 0, y: 0, width: 300, height: 208))
        _ = inside.places(in: Rect(x: 0, y: 0, width: 0, height: 208))

        XCTAssertTrue(outside.shuts(inner.id))
        XCTAssertFalse(divider.standsInSight)
        XCTAssertEqual(divider.splitDividerInfo?.isAdjustable, true)

        divider.setSplitDividerValue(120, in: runtime)
        runtime.pump.turn()

        XCTAssertNil(inner.value(SplitViewContract.adjustments.token),
                     "a folded panel accepted an accessibility resize")
    }
}

/// A panel of an application's own, its list named and its lifetime heard.
private struct Files: View {
    var body: some View {
        ItemsView(["One"]) { Text($0) }.id("files").onCreated {}
    }
}
