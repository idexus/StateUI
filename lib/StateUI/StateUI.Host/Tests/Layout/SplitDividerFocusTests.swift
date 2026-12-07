// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A hand moving a divider leaves the keyboard where it stands, and Escape still puts the panes back while it moves,
/// wherever the keyboard stands.
@MainActor
final class SplitDividerFocusTests: XCTestCase {
    /// A toolkit counting what it is asked to focus.
    private final class Focusing: RuntimeToolkit {
        var focused: [ElementID] = []
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) { focused.append(element.id) }
    }

    private let toolkit = Focusing()

    private func running() throws -> (HostRuntime, field: MountedElement, divider: MountedElement, SplitPresentation) {
        let words = State(wrappedValue: "")
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                TextField(words.projectedValue).id("field")
                SplitView(.horizontal) { Rectangle(); Rectangle() }.dividerThickness(8)
            }
        })
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let node = try XCTUnwrap(runtime.tree.root?.first(type: .splitView))
        let field = try XCTUnwrap(runtime.tree.root?.first(id: .named("field")))
        let split = try XCTUnwrap(node.splitPresentation)
        _ = split.places(in: Rect(x: 0, y: 0, width: 208, height: 60))
        return (runtime, field, try XCTUnwrap(node.first(type: .splitDivider)), split)
    }

    func testADragAsksForNoFocus() throws {
        let (runtime, _, divider, split) = try running()
        XCTAssertTrue(split.hear(.drag(.began, x: 0, y: 0, from: .zero), on: divider, in: runtime))
        XCTAssertTrue(split.hear(.drag(.changed, x: 20, y: 0, from: .zero), on: divider, in: runtime))
        XCTAssertTrue(split.hear(.drag(.ended, x: 20, y: 0, from: .zero), on: divider, in: runtime))
        XCTAssertEqual(toolkit.focused, [], "the keyboard stays where it stood")
    }

    func testEscapePutsThePanesBackWhereverTheKeyboardStands() throws {
        let (runtime, field, divider, split) = try running()
        let room = Rect(x: 0, y: 0, width: 208, height: 60)
        XCTAssertFalse(KeyPresses.taken(focused: field, front: nil).contains(.escape), "no drag: Escape is no split's")
        XCTAssertFalse(KeyPresses.press(.escape, modifiers: [], focused: field, front: nil, in: runtime))

        XCTAssertTrue(split.hear(.drag(.began, x: 0, y: 0, from: .zero), on: divider, in: runtime))
        XCTAssertTrue(split.hear(.drag(.changed, x: 30, y: 0, from: .zero), on: divider, in: runtime))
        _ = split.places(in: room)
        XCTAssertEqual(split.slots[0]?.width, 130)
        XCTAssertTrue(KeyPresses.taken(focused: field, front: nil).contains(.escape), "a drag under way takes Escape")
        XCTAssertTrue(KeyPresses.press(.escape, modifiers: [], focused: field, front: nil, in: runtime))
        _ = split.places(in: room)
        XCTAssertEqual(split.slots.compactMap { $0?.width }, [100, 100], "the panes back")
        XCTAssertNil(split.drag)
        XCTAssertNil(try XCTUnwrap(runtime.tree.root?.first(type: .splitView)).value(SplitViewContract.adjustments.token),
                     "nothing written")
        XCTAssertFalse(KeyPresses.taken(focused: field, front: nil).contains(.escape), "the drag over, Escape goes on")
    }
}
