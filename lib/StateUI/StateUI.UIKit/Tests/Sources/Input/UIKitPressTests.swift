// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@testable @_spi(Host) import StateUIHost
@testable import StateUIUIKit
import UIKit
import XCTest

/// A press on a view that hears taps, as UIKit tells it.
@MainActor
final class UIKitPressTests: XCTestCase {
    /// A TOUCH CATCHING A SCROLLER STILL MOVING IS THE SCROLLER'S: it stops it, as every list on iOS is stopped, and
    /// presses no row in it - lit by nothing, tapping nothing; a row in a scroller at rest is pressed.
    func testATouchCatchingAMovingScrollerPressesNothing() {
        let (resting, moving) = (UIScrollView(), MovingScroller())
        let (row, rowInMotion) = (UIView(), UIView())
        resting.addSubview(row)
        moving.addSubview(rowInMotion)

        XCTAssertFalse(UIKitPressRecognizer.catchesAScroll(row), "a scroller at rest")
        XCTAssertTrue(UIKitPressRecognizer.catchesAScroll(rowInMotion), "a scroller slowing down from a throw")
    }

    /// A TOUCH CATCHING A SCROLLER SPRINGING BACK IS THE SCROLLER'S: its pan under way as the touch falls - a list a
    /// fraction of a point from its edge, still settling - takes the touch, and no row in it is pressed.
    func testATouchCatchingAScrollerSpringingBackPressesNothing() {
        let springing = SpringingScroller()
        let row = UIView()
        springing.addSubview(row)

        XCTAssertTrue(UIKitPressRecognizer.catchesAScroll(row))
    }

    /// A PEN PRESSED TO THE SCREEN SAYS WHERE IT IS AS IT MOVES, until it lets go; a finger hovers over nothing, so it
    /// presses and lets go alone.
    func testAPenPressedToTheScreenSaysWhereItIs() throws {
        let heard = State(wrappedValue: [String]())
        func say(_ what: String, _ point: Point) { heard.wrappedValue.append("\(what) \(Int(point.x))") }
        let host = UIKitRuntime.running {
            Rectangle()
                .fill(.red).width(100).height(100)
                .onPointerPressed { say("pressed", $0) }
                .onPointerMoved { say("moved", $0) }
                .onPointerReleased { say("released", $0) }
        }
        defer { host.finish() }
        let native = try XCTUnwrap(host.runtime.tree.root?.first(type: .rectangle)?.native as? UIKitElement)
        let (listening, view) = (try XCTUnwrap(native.listening), try XCTUnwrap(native.view))
        let own = try XCTUnwrap(view.gestureRecognizers?.first { type(of: $0) == UILongPressGestureRecognizer.self })

        func stroke(with touch: UITouch) -> [String] {
            heard.wrappedValue = []
            _ = listening.gestureRecognizer(own, shouldReceive: touch)
            for (state, x) in [(UIGestureRecognizer.State.began, 10.0), (.changed, 30), (.changed, 50), (.ended, 50)] {
                let press = DrivenPress(on: view)
                (press.driven, press.point) = (state, CGPoint(x: x, y: 20))
                listening.pressed(press)
            }
            host.settle { heard.wrappedValue.last?.hasPrefix("released") == true }
            return heard.wrappedValue
        }
        XCTAssertEqual(stroke(with: PenTouch()), ["pressed 10", "moved 30", "moved 50", "released 50"], "a pen")
        XCTAssertEqual(stroke(with: FingerTouch()), ["pressed 10", "released 50"], "a finger")
    }
}

/// A touch of a pen, and a finger's.
private final class PenTouch: UITouch {
    override var type: UITouch.TouchType { .pencil }
}
private final class FingerTouch: UITouch {
    override var type: UITouch.TouchType { .direct }
}

/// A scroller still slowing down from a throw.
private final class MovingScroller: UIScrollView {
    override var isDecelerating: Bool { true }
}

/// A scroller whose pan is under way, as one springing back from its edge catches the next touch.
private final class SpringingScroller: UIScrollView {
    override var panGestureRecognizer: UIPanGestureRecognizer { BeganPan() }
}

/// A pan already begun.
private final class BeganPan: UIPanGestureRecognizer {
    override var state: UIGestureRecognizer.State {
        get { .began }
        set {}
    }
}
