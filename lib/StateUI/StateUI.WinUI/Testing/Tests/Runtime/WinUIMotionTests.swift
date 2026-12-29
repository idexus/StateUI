// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

/// A red box cut to its outline, which a click moves.
private struct CutPage: View {
    @State private var moved = false

    var body: some View {
        VStack {
            VStack { Text("cut") }
                .width(40)
                .height(40)
                .background(Color(hex: 0xFF0000))
                .clipsContent(true)
                .alignment(horizontal: .start)
                .translationX(moved ? 50 : 0)
            Button("Move") { moved = true }
        }
        .width(100)
        .alignment(horizontal: .start, vertical: .top)
    }
}

final class WinUIMotionTests: XCTestCase {
    func testAWidthReadBackDuringMotionTracksTheSliderInBothDirections() throws {
        try onUIThread {
            let clock = DriverClock()
            let width = State(wrappedValue: 220.0)
            let measured = State(wrappedValue: 0.0)
            let host = WinUIRuntime.running(clock: clock) {
                VStack {
                    GeometryReader { geometry in
                        Text("\(Int(geometry.size.width))")
                    }
                    .width(width.projectedValue)
                    .height(120)
                    .samples(\.layoutFrame.width) { measured.wrappedValue = $0 }
                    Slider(width.projectedValue).minimum(140).maximum(340)
                    Text(measured.projectedValue.convert { "Measured \(Int($0))" })
                    Button("Animate") { width.wrappedValue = width.wrappedValue < 240 ? 340 : 140 }
                }
                .motionLaw(.eased(.milliseconds(500), curve: .linear), for: width.projectedValue)
            }
            let slider = try XCTUnwrap(host.views(WinUISliderView.self).first)
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            for (start, end) in [(220.0, 340.0), (340.0, 140.0), (140.0, 340.0)] {
                button.invoke()
                let began = clock.now
                for step in 1...5 {
                    clock.now = began + Double(step) * 100
                    host.runtime.displayFrame(now: clock.now)
                    clock.now += 35
                    XCTAssertEqual(host.layOut(), 0)
                    let expected = start + (end - start) * Double(step) / 5
                    XCTAssertEqual(slider.value, expected, accuracy: 1)
                    XCTAssertEqual(measured.wrappedValue, expected, accuracy: 1)
                }
            }
        }
    }

    /// A rectangle whose fill and width change under a motion stands halfway at half its time, and lands - the
    /// Gallery's Motion sample: what travels is the host layer's list.
    func testAColorAndAWidthTravelHalfwayAndLand() throws {
        try onUIThread {
            let clock = DriverClock()
            let wide = State(wrappedValue: false)
            let host = WinUIRuntime.running(clock: clock) {
                VStack {
                    Rectangle()
                        .fill(wide.wrappedValue ? Color(red: 255, green: 0, blue: 0) : Color(red: 0, green: 0, blue: 255))
                        .width(wide.wrappedValue ? 300 : 100)
                        .height(60)
                        .alignment(horizontal: .start)
                        .motionLaw(.eased(.milliseconds(1000), curve: .linear))
                        .id("box")
                }
            }
            let box = try XCTUnwrap(host.view(id: .named("box")))
            XCTAssertEqual(box.laidOutFrame.width, 100, accuracy: 0.5)

            wide.wrappedValue = true
            host.runtime.pump.turn()
            clock.now = 500
            host.frame()
            XCTAssertEqual(box.laidOutFrame.width, 200, accuracy: 1, "halfway across")
            let halfway = box.pixels(at: [(20, 30)])[0]
            XCTAssertEqual(Double((halfway >> 16) & 0xFF), 127.5, accuracy: 8, "halfway to red")
            XCTAssertEqual(Double(halfway & 0xFF), 127.5, accuracy: 8, "halfway from blue")

            clock.now = 1000
            host.frame()
            XCTAssertEqual(box.laidOutFrame.width, 300, accuracy: 0.5, "landed")
            XCTAssertEqual((box.pixels(at: [(20, 30)])[0] >> 16) & 0xFF, 255)
        }
    }

    func testAPropertyTransitionBeginsWhereItStandsAndLandsExactly() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = WinUIRuntime.bare(clock: clock)
            var initial = HostPatch(id: .named("label"), type: .text)
            initial.properties[.opacity] = .number(0.25)
            host.apply(initial)

            var changed = HostPatch(id: .named("label"), type: .text)
            changed.properties[.opacity] = .number(0.75)
            changed.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
            host.apply(changed)

            let label = try XCTUnwrap(host.view(id: .named("label")))
            XCTAssertEqual(label.drawnOpacity, 0.25, accuracy: 1e-6)

            clock.now = 100
            host.frame()
            XCTAssertEqual(label.drawnOpacity, 0.5, accuracy: 1e-6)

            clock.now = 200
            host.frame()
            XCTAssertEqual(label.drawnOpacity, 0.75, accuracy: 1e-6)
            XCTAssertFalse(host.runtime.describedMotions.isActive)
        }
    }

    func testLessMotionPutsThePropertyAtItsValueAtOnce() throws {
        try onUIThread {
            let host = WinUIRuntime.bare(clock: DriverClock(), reducesMotion: true)
            var initial = HostPatch(id: .named("label"), type: .text)
            initial.properties[.opacity] = .number(0.25)
            host.apply(initial)

            var changed = HostPatch(id: .named("label"), type: .text)
            changed.properties[.opacity] = .number(0.75)
            changed.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
            host.apply(changed)

            XCTAssertEqual(try XCTUnwrap(host.view(id: .named("label"))).drawnOpacity, 0.75, accuracy: 1e-6)
            XCTAssertFalse(host.runtime.animator.isMoving)
        }
    }

    /// A still page holds no frames: WinUI's frames are subscribed to only while something moves, and let go once it
    /// stands again.
    func testAStillPageHoldsNoFramesTillSomethingMoves() throws {
        try onUIThread {
            let level = State(wrappedValue: 0.0)
            let arrived = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                VStack {
                    Slider(level.projectedValue)
                    Button("Go", policy: .ignoreWhileRunning) {
                        let result = try await XCTUnwrap(level.projectedValue.motionChannel).move(to: 1, .eased(.milliseconds(100), curve: .linear)).result()
                        arrived.wrappedValue = result == .reached
                    }
                }
            }
            for _ in 0..<10 { host.step() }
            XCTAssertFalse(host.frameClock.held, "a still page")
            XCTAssertFalse(stateui_winui_holds_frames(), "no frame of WinUI's heard")

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            host.step()
            XCTAssertTrue(stateui_winui_holds_frames(), "frames while it moves")
            host.settle(until: { arrived.wrappedValue })
            XCTAssertTrue(arrived.wrappedValue, "the movement reached its destination")
            for _ in 0..<10 { host.step() }
            XCTAssertFalse(host.frameClock.held)
            XCTAssertFalse(stateui_winui_holds_frames(), "and none once it stands again")
        }
    }

    /// A step runs the frame a held clock waits for, as every host's driver does: a settle reaches an arrival at the
    /// test clock's time with no frame of its own.
    func testAStepRunsTheFrameAHeldClockWaitsFor() throws {
        try onUIThread {
            let clock = DriverClock()
            let level = State(wrappedValue: 0.0)
            let arrived = State(wrappedValue: false)
            let host = WinUIRuntime.running(clock: clock) {
                VStack {
                    Slider(level.projectedValue)
                    Button("Go", policy: .ignoreWhileRunning) {
                        let result = try await XCTUnwrap(level.projectedValue.motionChannel).move(to: 1, .eased(.milliseconds(200), curve: .linear)).result()
                        arrived.wrappedValue = result == .reached
                    }
                }
            }

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            host.step()
            clock.now = 300
            host.settle(until: { arrived.wrappedValue })

            XCTAssertTrue(arrived.wrappedValue, "no step ran the frame the moving slider holds the clock for")
        }
    }

    /// One state, one channel: both sliders stand at the same value on every frame, and the waiter hears the arrival.
    func testAChannelMovesEveryBoundControlOnTheSameFrames() throws {
        try onUIThread {
            let clock = DriverClock()
            let level = State(wrappedValue: 0.0)
            let arrived = State(wrappedValue: false)
            let host = WinUIRuntime.running(clock: clock) {
                VStack {
                    Text(arrived.wrappedValue ? "arrived" : "away")
                    Slider(level.projectedValue)
                    Slider(level.projectedValue)
                    Button("Go", policy: .ignoreWhileRunning) {
                        let result = try await XCTUnwrap(level.projectedValue.motionChannel).move(to: 1, .eased(.milliseconds(200), curve: .linear)).result()
                        arrived.wrappedValue = result == .reached
                    }
                }
            }
            let sliders = host.views(WinUISliderView.self)
            XCTAssertEqual(sliders.count, 2)

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            clock.now = 100
            host.frame()
            XCTAssertEqual(sliders.map(\.value), [0.5, 0.5])

            clock.now = 200
            host.frame()
            XCTAssertEqual(sliders.map(\.value), [1, 1])

            host.settle { arrived.wrappedValue }
            XCTAssertEqual(host.views(WinUITextView.self).map(\.text), ["arrived"])
        }
    }

    /// The transform stands on the element where its layout put it, turning and scaling about its pivot.
    func testTheViewIsMovedTurnedAndScaledWhereItsLayoutPutIt() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Text("turned")
                        .width(100)
                        .height(40)
                        .translationX(10)
                        .rotation(30)
                        .scale(2)
                        .scaleX(1.5)
                        .pivotX(0)
                }
            }
            let label = try XCTUnwrap(host.views(WinUITextView.self).first)
            let drawn = label.drawnTransform

            XCTAssertEqual(drawn.translationX, 10)
            XCTAssertEqual(drawn.rotation, 30)
            XCTAssertEqual(drawn.scaleX, 3)
            XCTAssertEqual(drawn.scaleY, 2)
            XCTAssertEqual(drawn.centerX, 0, "the pivot's left edge")
            XCTAssertEqual(drawn.centerY, 20, "halfway down the 40 DIPs it was placed at")
            XCTAssertEqual(label.frame.y, 0, "the layout's place stays where the layout put it")
        }
    }

    func testAMoveCarriedByAChannelTravelsOnTheDisplaysFrames() throws {
        try onUIThread {
            let clock = DriverClock()
            let offset = State(wrappedValue: 0.0)
            let host = WinUIRuntime.running(clock: clock) {
                VStack {
                    Text("moving").translationX(offset.projectedValue)
                    Button("Go", policy: .ignoreWhileRunning) {
                        try await XCTUnwrap(offset.projectedValue.motionChannel).move(to: 100, .eased(.milliseconds(200), curve: .linear)).result()
                    }
                }
            }
            let label = try XCTUnwrap(host.views(WinUITextView.self).first)

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            clock.now = 100
            host.frame()
            XCTAssertEqual(label.drawnTransform.translationX, 50, accuracy: 0.01)

            clock.now = 200
            host.frame()
            XCTAssertEqual(label.drawnTransform.translationX, 100, accuracy: 0.01)
        }
    }

    /// A layout cut to its outline is still moved, turned and scaled: the cut takes the element's own visual, and
    /// what moves it must be what WinUI still lets move it.
    func testALayoutCutToItsOutlineIsStillMoved() throws {
        try onUIThread {
            let host = WinUIRuntime.running { CutPage() }
            let page = try XCTUnwrap(host.views(WinUIStackView.self).first)
            host.settle { page.pixels(at: [(20, 20)]) == [0xFFFF_0000] }

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            host.settle { page.pixels(at: [(70, 20)]) == [0xFFFF_0000] }

            XCTAssertEqual(page.pixels(at: [(20, 20), (70, 20)]), [0, 0xFFFF_0000])
        }
    }
}
