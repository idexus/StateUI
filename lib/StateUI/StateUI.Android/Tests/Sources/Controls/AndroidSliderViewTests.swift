// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

final class AndroidSliderViewTests: XCTestCase {
    static var allTests: [(String, (AndroidSliderViewTests) -> () throws -> Void)] {
        [
            ("testASliderShowsItsRangeAndItsValue", testASliderShowsItsRangeAndItsValue),
            ("testARangeTheTreeChangesKeepsTheThumbsValue", testARangeTheTreeChangesKeepsTheThumbsValue),
            ("testAStateWriteIsNotHeardAsTheUsers", testAStateWriteIsNotHeardAsTheUsers),
            ("testAUsersDragTakesTheMovementAndIsHeard", testAUsersDragTakesTheMovementAndIsHeard),
            ("testEachSliderDragKeepsTheTouchUntilReleaseOrCancellation", testEachSliderDragKeepsTheTouchUntilReleaseOrCancellation),
            ("testAnArrowKeyMovesTheThumbAHundredthOfTheRange", testAnArrowKeyMovesTheThumbAHundredthOfTheRange),
        ]
    }

    func testEachSliderDragKeepsTheTouchUntilReleaseOrCancellation() throws {
        try onMainActor {
            let level = State(wrappedValue: 0.5)
            let drags = Received<String>()
            let host = AndroidRuntime.running {
                ScrollView {
                    VStack {
                        Slider(level.projectedValue)
                            .onPressed { drags.values.append("start") }
                            .onReleased { drags.values.append("end") }
                        Rectangle().height(1500)
                    }
                }
            }
            defer { host.finish() }
            host.layOut()
            let scroll = try XCTUnwrap(host.views(AndroidScrollView.self).first)
            let slider = try XCTUnwrap(host.views(AndroidSliderView.self).first)
            let y = Float(slider.frame.height) / 2
            let scroller = try XCTUnwrap(scroll.scrollers.first)
            for (index, end) in [Int32(1), 3, 1].enumerated() {
                let right = index.isMultiple(of: 2)
                let x: Float = index == 0 ? 540 : right ? 220 : 860
                scroll.touch(0, x: x, y: y)
                scroll.touch(2, x: right ? 700 : 410, y: y, at: 40)
                scroll.touch(2, x: 550, y: y + 100, at: 80)
                scroll.touch(2, x: right ? 860 : 220, y: y + 140, at: 120)
                XCTAssertEqual(drags.values.last, "start", "drag \(index) was cancelled by the scroller")
                XCTAssertEqual(slider.value, right ? 0.82 : 0.18, accuracy: 0.06)
                scroll.touch(end, x: right ? 860 : 220, y: y + 140, at: 160)
                XCTAssertEqual(drags.values, Array(repeating: ["start", "end"], count: index + 1).flatMap { $0 })
                XCTAssertEqual(Java.callInt(scroller.reference, JavaAPI.getScrollY), 0)
            }
            scroll.touch(0, x: 500, y: 600)
            scroll.touch(2, x: 500, y: 500, at: 40)
            scroll.touch(2, x: 500, y: 350, at: 80)
            scroll.touch(1, x: 500, y: 350, at: 120)
            XCTAssertGreaterThan(Java.callInt(scroller.reference, JavaAPI.getScrollY), 0)
        }
    }

    func testASliderShowsItsRangeAndItsValue() throws {
        try onMainActor {
            let level = State(wrappedValue: 2.5)
            let host = AndroidRuntime.running { VStack { Slider(level.projectedValue).minimum(0).maximum(10) } }
            let slider = try XCTUnwrap(host.views(AndroidSliderView.self).first)

            XCTAssertEqual(slider.minimum, 0)
            XCTAssertEqual(slider.maximum, 10)
            XCTAssertEqual(slider.value, 2.5, accuracy: 1e-9)
        }
    }

    /// An arrow key moves the thumb a hundredth of the range, as on every host (`RangeArithmetic.sliderSteps`).
    func testAnArrowKeyMovesTheThumbAHundredthOfTheRange() throws {
        try onMainActor {
            let level = State(wrappedValue: 5.0)
            let host = AndroidRuntime.running { VStack { Slider(level.projectedValue).minimum(0).maximum(10) } }
            let slider = try XCTUnwrap(host.views(AndroidSliderView.self).first)

            let right: Int32 = 22
            let event = Java.new(TestJava.keyEvent, TestJava.newKeyEvent, .int(0), .int(right))
            withExtendedLifetime(event) {
                _ = Java.callBool(slider.reference, Self.onKeyDown, .int(right), .object(event.reference))
            }

            XCTAssertEqual(slider.value, 5.1, accuracy: 1e-9)
        }
    }

    @MainActor private static let onKeyDown = Java.method(JavaAPI.seekBar, "onKeyDown", "(ILandroid/view/KeyEvent;)Z")

    /// A new range leaves the thumb's value alone, kept inside the range.
    func testARangeTheTreeChangesKeepsTheThumbsValue() throws {
        try onMainActor {
            let top = State(wrappedValue: 10.0)
            let level = State(wrappedValue: 4.0)
            let host = AndroidRuntime.running {
                VStack {
                    Slider(level.projectedValue).minimum(0).maximum(top.wrappedValue)
                    Button("Narrow") { top.wrappedValue = 8 }
                }
            }
            let slider = try XCTUnwrap(host.views(AndroidSliderView.self).first)

            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()

            XCTAssertEqual(slider.maximum, 8)
            XCTAssertEqual(slider.value, 4, accuracy: 1e-9)
        }
    }

    /// The state a button writes travels to the thumb on the display's frames, and none of them is heard as the user's.
    func testAStateWriteIsNotHeardAsTheUsers() throws {
        try onMainActor {
            let clock = DriverClock()
            let level = State(wrappedValue: 0.25)
            let heard = Received<Double>()
            let host = AndroidRuntime.running(clock: clock) {
                VStack {
                    Slider(level.projectedValue).onValueChanged { heard.values.append($0) }
                    Button("Full") { level.wrappedValue = 1 }
                }
            }
            let slider = try XCTUnwrap(host.views(AndroidSliderView.self).first)

            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()
            for time in stride(from: 16.0, through: 2_000, by: 16) {
                clock.now = time
                host.frame()
            }

            XCTAssertEqual(slider.value, 1, accuracy: 1e-9)
            XCTAssertEqual(heard.values, [])
        }
    }

    /// A drag reaches both halves: the channel takes the value the hand left, and the handlers hear it.
    func testAUsersDragTakesTheMovementAndIsHeard() throws {
        try onMainActor {
            let level = State(wrappedValue: 0.0)
            let moves = Received<Double>()
            let drags = Received<String>()
            let host = AndroidRuntime.running {
                VStack {
                    Slider(level.projectedValue)
                        .onValueChanged { moves.values.append($0) }
                        .onPressed { drags.values.append("started") }
                        .onReleased { drags.values.append("completed") }
                }
            }
            host.layOut()
            let slider = try XCTUnwrap(host.views(AndroidSliderView.self).first)

            slider.drag(from: 0.2, to: 0.75)

            XCTAssertEqual(drags.values, ["started", "completed"])
            XCTAssertGreaterThan(slider.value, 0.6)
            XCTAssertEqual(level.wrappedValue, slider.value, accuracy: 1e-9, "the channel took the thumb's value")
            XCTAssertEqual(moves.values.last ?? -1, slider.value, accuracy: 1e-9, "and the handler heard it")
        }
    }
}
