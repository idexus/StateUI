// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The pointer as every host takes it: a mouse or a pen comes over a view, moves over it and leaves it; a finger
/// presses and lets go, and hovers over nothing - as a platform made for the finger tells it.
@MainActor
final class PointerHoverTests: XCTestCase {
    func testAFingerHoversOverNothing() throws {
        let (runtime, view) = try running()

        view.hear(.pointer(.pointerEntered, Point(x: 4, y: 4), byFinger: true), in: runtime)
        view.hear(.pointer(.pointerMoved, Point(x: 6, y: 4), byFinger: true), in: runtime)
        view.hear(.pointer(.pointerPressed, Point(x: 6, y: 4), byFinger: true), in: runtime)
        view.hear(.pointer(.pointerReleased, Point(x: 6, y: 40), byFinger: true), in: runtime)
        view.hear(.pointer(.pointerExited, Point(x: 6, y: 40), byFinger: true), in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }

        XCTAssertEqual(heard, ["pressed", "released"], "a finger presses and lets go, and hovers over nothing")
    }

    func testAMouseComesOverMovesAndLeaves() throws {
        let (runtime, view) = try running()

        view.hear(.pointer(.pointerEntered, Point(x: 4, y: 4)), in: runtime)
        view.hear(.pointer(.pointerMoved, Point(x: 6, y: 4)), in: runtime)
        view.hear(.pointer(.pointerExited, Point(x: 6, y: 40)), in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }

        XCTAssertEqual(heard, ["entered", "moved", "exited"])
    }

    /// A move to where the pointer last moved to is no move - a toolkit tells one after each layout under a still
    /// pointer, and a body laid out again by its own move would hear it for ever; a pointer come over the view again
    /// moves anew.
    func testAMoveToWhereThePointerStandsIsNoMove() throws {
        let (runtime, view) = try running()

        view.hear(.pointer(.pointerEntered, Point(x: 4, y: 4)), in: runtime)
        for _ in 0..<3 { view.hear(.pointer(.pointerMoved, Point(x: 6, y: 4)), in: runtime) }
        view.hear(.pointer(.pointerMoved, Point(x: 7, y: 4)), in: runtime)
        view.hear(.pointer(.pointerExited, Point(x: 7, y: 40)), in: runtime)
        view.hear(.pointer(.pointerEntered, Point(x: 7, y: 4)), in: runtime)
        view.hear(.pointer(.pointerMoved, Point(x: 7, y: 4)), in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }

        XCTAssertEqual(heard, ["entered", "moved", "moved", "exited", "entered", "moved"])
    }

    /// A press and its letting go where the pointer stands move it nowhere: a move there after them is no move.
    func testAPressWhereThePointerStandsMovesItNowhere() throws {
        let (runtime, view) = try running()
        let point = Point(x: 5, y: 11)

        for event in [EventKey.pointerEntered, .pointerMoved, .pointerPressed, .pointerReleased, .pointerMoved] {
            view.hear(.pointer(event, point), in: runtime)
        }
        for _ in 0..<5 { runtime.pump.turn() }

        XCTAssertEqual(heard, ["entered", "moved", "pressed", "released"])
    }

    /// Each view keeps where the pointer last moved to over it, and a finger leaving leaves the mouse's place kept.
    func testEachViewKeepsWhereThePointerMovedOverIt() throws {
        heard = []
        NestedApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let inner = try XCTUnwrap(runtime.tree.root?.first(id: .named("inner")))
        let outer = try XCTUnwrap(runtime.tree.root?.first(id: .named("outer")))
        let point = Point(x: 7, y: 3)

        for view in [outer, inner] { view.hear(.pointer(.pointerEntered, point), in: runtime) }
        inner.hear(.pointer(.pointerMoved, point), in: runtime)
        outer.hear(.pointer(.pointerMoved, point), in: runtime)
        inner.hear(.pointer(.pointerExited, point, byFinger: true), in: runtime)
        inner.hear(.pointer(.pointerMoved, point), in: runtime)
        for _ in 0..<5 { runtime.pump.turn() }

        XCTAssertEqual(heard, ["inner moved", "outer moved"])
    }

    private func running() throws -> (HostRuntime, MountedElement) {
        heard = []
        PointerApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, try XCTUnwrap(runtime.tree.root?.first(id: .named("view"))))
    }

    /// A NEW PEN STROKE IS HEARD FROM ITS FIRST MOVE, though it goes where the last one ended: the press began elsewhere.
    func testANewPenStrokeMovesBackToTheLastStrokesEnd() throws {
        let (runtime, view) = try running()
        let start = Point(x: 10, y: 20)
        let end = Point(x: 15, y: 20)

        for _ in 0..<2 {
            view.hear(.pointer(.pointerPressed, start), in: runtime)
            view.hear(.pointer(.pointerMoved, end), in: runtime)
            view.hear(.pointer(.pointerReleased, end), in: runtime)
        }
        for _ in 0..<5 { runtime.pump.turn() }

        XCTAssertEqual(heard, [
            "pressed", "moved", "released",
            "pressed", "moved", "released",
        ], "a press elsewhere began another stroke")
    }
}

/// What the view heard of the pointer, in order.
@MainActor private var heard: [String] = []

private struct PointerApplication: Application {
    var body: some Scene {
        WindowGroup {
            Text("Over")
                .onPointerEntered { @MainActor in heard.append("entered") }
                .onPointerMoved { @MainActor _ in heard.append("moved") }
                .onPointerExited { @MainActor in heard.append("exited") }
                .onPointerPressed { @MainActor _ in heard.append("pressed") }
                .onPointerReleased { @MainActor _ in heard.append("released") }
                .id("view")
        }
    }
}

/// A view inside another, each hearing its own moves.
private struct NestedApplication: Application {
    var body: some Scene {
        WindowGroup {
            ZStack {
                Text("Over").onPointerMoved { @MainActor _ in heard.append("inner moved") }.id("inner")
            }
            .onPointerMoved { @MainActor _ in heard.append("outer moved") }
            .id("outer")
        }
    }
}
