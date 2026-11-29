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

    private func running() throws -> (HostRuntime, MountedElement) {
        heard = []
        PointerApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, try XCTUnwrap(runtime.tree.root?.first(id: .named("view"))))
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
