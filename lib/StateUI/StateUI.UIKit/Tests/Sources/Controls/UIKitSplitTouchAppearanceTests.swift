// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

@MainActor
final class UIKitSplitTouchAppearanceTests: XCTestCase {
    func testDraggingOneSplitThenAnotherKeepsTheTouchGripsAndHighlightsOnlyTheMovingOne() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) { Rectangle(); Rectangle() }.height(80).id("upper")
                SplitView(.horizontal) { Rectangle(); Rectangle(); Rectangle() }
                    .divider { state in
                        Capsule().fill(state.isResizing || state.isFocused || state.isHovered ? Color.accent : Color.gray)
                            .width(3).height(24).opacity(state.isRevealed ? 1 : 0)
                    }
                    .height(100).id("lower")
                Capsule().fill(Color.accent).width(1).height(1).id("tint")
            }
        }
        func element(_ id: String) throws -> MountedElement {
            try XCTUnwrap(host.runtime.tree.root?.first(id: .named(id)))
        }
        let lower = try element("lower")
        let handles = lower.children.filter { $0.type == .splitDivider }
        XCTAssertEqual(handles.count, 2)
        let first = try XCTUnwrap(handles.first)
        let second = try XCTUnwrap(handles.last)
        func shape(_ handle: MountedElement) throws -> UIKitShapeView {
            let capsule = try XCTUnwrap(handle.children.first?.children.first)
            return try XCTUnwrap((capsule.native as? UIKitElement)?.view as? UIKitShapeView)
        }
        let left = try shape(first), right = try shape(second)
        let reference = try XCTUnwrap((try element("tint").native as? UIKitElement)?.view as? UIKitShapeView)
        let accent = try XCTUnwrap(reference.fillForTesting.lineColor)
        let neutral = try XCTUnwrap(right.fillForTesting.lineColor)
        XCTAssertNotEqual(accent, neutral)
        XCTAssertEqual(left.alpha, 1)
        XCTAssertEqual(right.alpha, 1)

        // Give UIKit's queued context, the handler it raises and the resulting native patch their turns before
        // reading the drawing.
        func drain() {
            for _ in 0..<2 {
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.03))
                host.runtime.pump.turn()
            }
            host.layOut()
        }
        func press(_ handle: MountedElement, _ phase: UIGestureRecognizer.State) throws {
            for receiver in [handle, try XCTUnwrap(handle.parent)] {
                let native = try XCTUnwrap((receiver.native as? UIKitElement)?.view)
                let listening = try XCTUnwrap((receiver.native as? UIKitElement)?.listening)
                let installed = try XCTUnwrap(native.gestureRecognizers?.compactMap { $0 as? UILongPressGestureRecognizer }
                    .first { $0.minimumPressDuration == 0 })
                if phase == .began {
                    XCTAssertTrue(listening.gestureRecognizer(installed, shouldReceive: DirectTouch()))
                }
                let press = DrivenPress(on: native)
                press.driven = phase
                listening.pressed(press)
            }
        }
        func drag(_ handle: MountedElement, _ phase: UIGestureRecognizer.State, _ x: CGFloat) throws {
            let view = try XCTUnwrap((handle.native as? UIKitElement)?.view)
            let pan = DrivenPan(on: view)
            pan.start = CGPoint(x: 2, y: 16)
            pan.point = CGPoint(x: 2 + x, y: 16)
            pan.driven = phase
            try XCTUnwrap((handle.native as? UIKitElement)?.listening).dragged(pan)
        }
        try press(first, .began)
        drain()
        XCTAssertEqual(right.alpha, 1, "a finger on the first divider keeps its neighbor visible")
        try drag(first, .began, 12)
        try drag(first, .changed, 30)
        drain()
        XCTAssertEqual(left.fillForTesting.lineColor, accent, "the drawing turns to the native accent while the finger holds the divider")
        XCTAssertEqual(right.fillForTesting.lineColor, neutral)
        XCTAssertEqual(right.alpha, 1)
        try drag(first, .ended, 30)
        try press(first, .ended)
        drain()
        XCTAssertEqual(right.alpha, 1, "lifting the finger keeps the other grip visible")

        let lowerView = try XCTUnwrap((lower.native as? UIKitElement)?.view)
        let outgoingHover = DrivenHover(on: lowerView)
        outgoingHover.driven = .ended
        try XCTUnwrap((lower.native as? UIKitElement)?.listening).hovered(outgoingHover)
        let upper = try XCTUnwrap(try element("upper").children.first { $0.type == .splitDivider })
        try press(upper, .began)
        try drag(upper, .began, 14)
        try drag(upper, .changed, 24)
        drain()
        XCTAssertTrue(try shape(first) === left && shape(second) === right)
        XCTAssertEqual(left.alpha, 1)
        XCTAssertEqual(right.alpha, 1, "the upper split is independent of both lower grips")
        try drag(upper, .ended, 24)
        try press(upper, .ended)
    }
}

private final class DirectTouch: UITouch {
    override var type: UITouch.TouchType { .direct }
}
