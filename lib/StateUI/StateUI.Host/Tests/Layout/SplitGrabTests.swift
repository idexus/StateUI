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
}
