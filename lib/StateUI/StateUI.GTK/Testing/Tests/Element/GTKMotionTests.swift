// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import StateUIConformance
import XCTest

@MainActor
final class GTKMotionTests: XCTestCase {
    func testTheTravelingPropertiesAreClosedAroundWhatTheHostPresents() {
        onUIThread {
            XCTAssertTrue(GTKTravelingProperties.presents(.opacity, on: .text))
            XCTAssertTrue(GTKTravelingProperties.presents(.translationX, on: .button))
            XCTAssertTrue(GTKTravelingProperties.presents(.value, on: .slider))
            XCTAssertTrue(GTKTravelingProperties.presents(StackElementContract.spacing.token, on: .stack))
            XCTAssertFalse(GTKTravelingProperties.presents(.value, on: .text))
            XCTAssertTrue(GTKTravelingProperties.presents(.opacity, on: .switch), "every registered view")
            XCTAssertFalse(GTKTravelingProperties.presents(.opacity, on: .map))
            XCTAssertFalse(GTKTravelingProperties.presents(PropertyKey("custom"), on: .text))
        }
    }

    func testAPropertyTransitionBeginsWhereItStandsAndLandsExactly() throws {
        try onUIThread {
            let clock = DriverClock()
            let host = GTKRuntime.bare(clock: clock)
            var initial = HostPatch(id: .named("label"), type: .text)
            initial.properties[.opacity] = .number(0.25)
            host.apply(initial)

            var changed = HostPatch(id: .named("label"), type: .text)
            changed.properties[.opacity] = .number(0.75)
            changed.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
            host.apply(changed)

            let label = try XCTUnwrap(host.view(id: .named("label")))
            XCTAssertEqual(label.drawnOpacity, 0.25, accuracy: GTKView.opacityStep)

            clock.now = 100
            host.frame()
            XCTAssertEqual(label.drawnOpacity, 0.5, accuracy: GTKView.opacityStep)

            clock.now = 200
            host.frame()
            XCTAssertEqual(label.drawnOpacity, 0.75, accuracy: GTKView.opacityStep)
            XCTAssertFalse(host.runtime.describedMotions.isActive)
        }
    }

    /// What a class of the host's style sheet paints on a control's widget - its background, its room, its accent -
    /// arrives at once: on its way it would write the sheet a rule a frame, and parse it whole each time.
    func testAControlsBackgroundArrivesAtOnceAddingNoRuleAFrame() {
        onUIThread {
            let clock = DriverClock()
            let host = GTKRuntime.bare(clock: clock)
            var initial = HostPatch(id: .named("picture"), type: .image)
            initial.properties[.background] = Color(red: 255, green: 0, blue: 0).memberValue
            host.apply(initial)
            let rules = GTKStyleSheet.ruleCount

            var changed = HostPatch(id: .named("picture"), type: .image)
            changed.properties[.background] = Color(red: 0, green: 0, blue: 255).memberValue
            changed.describedMotions[.background] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
            host.apply(changed)
            for now in stride(from: 16.0, through: 240, by: 16) {
                clock.now = now
                host.frame()
            }

            XCTAssertLessThanOrEqual(GTKStyleSheet.ruleCount, rules + 1, "a rule for each color on its way")
            XCTAssertFalse(GTKTravelingProperties.presents(.background, on: .image))
            XCTAssertFalse(GTKTravelingProperties.presents(.tint, on: .checkBox))
            XCTAssertTrue(GTKTravelingProperties.presents(.background, on: .stack), "a layout draws its own box")
        }
    }

    /// A state animated on a control's background, room or words' size writes the host's style sheet no
    /// rule a frame: a class on its way would be a rule a frame, the sheet parsed whole each time.
    func testAMovementToAControlsBoxAddsNoRuleAFrame() throws {
        try onUIThread {
            let clock = DriverClock()
            let fill = State(wrappedValue: Color(red: 255, green: 0, blue: 0))
            let room = State(wrappedValue: Insets(0))
            let size = State(wrappedValue: 12.0)
            let host = GTKRuntime.running(clock: clock) {
                VStack {
                    Text("moving").background(fill.projectedValue).padding(room.projectedValue).fontSize(size.projectedValue)
                    Button("Go").onClicked {
                        let motion = MotionLaw.eased(.milliseconds(200), curve: .linear)
                        _ = try XCTUnwrap(fill.projectedValue.motionChannel).move(to: Color(red: 0, green: 0, blue: 255), motion)
                        _ = try XCTUnwrap(room.projectedValue.motionChannel).move(to: Insets(24), motion)
                        _ = try XCTUnwrap(size.projectedValue.motionChannel).move(to: 24, motion)
                    }
                }
            }
            let rules = GTKStyleSheet.ruleCount

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            for now in stride(from: 16.0, through: 240, by: 16) {
                clock.now = now
                host.frame()
            }

            XCTAssertLessThanOrEqual(GTKStyleSheet.ruleCount, rules + 3, "a rule for each value where it lands")
        }
    }

    /// A state animated on a bar's color writes the host's style sheet no rule a frame.
    func testAMovementToABarsColorAddsNoRuleAFrame() throws {
        try onUIThread {
            let clock = DriverClock()
            let bar = State(wrappedValue: Color(red: 255, green: 0, blue: 0))
            let host = GTKRuntime.running(clock: clock) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Button("Go")
                        .onClicked {
                            _ = try XCTUnwrap(bar.projectedValue.motionChannel).move(
                                to: Color(red: 0, green: 0, blue: 255), .eased(.milliseconds(200), curve: .linear))
                        }
                        .pageTitle("Notes")
                } destination: { _ in
                    Text("Note")
                }
                .barBackground(bar.projectedValue)
            }
            let rules = GTKStyleSheet.ruleCount

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            for now in stride(from: 16.0, through: 240, by: 16) {
                clock.now = now
                host.frame()
            }

            XCTAssertLessThanOrEqual(GTKStyleSheet.ruleCount, rules + 1, "a rule for the color where it lands")
        }
    }

    func testLessMotionPutsThePropertyAtItsValueAtOnce() throws {
        try onUIThread {
            let host = GTKRuntime.bare(clock: DriverClock(), reducesMotion: true)
            var initial = HostPatch(id: .named("label"), type: .text)
            initial.properties[.opacity] = .number(0.25)
            host.apply(initial)

            var changed = HostPatch(id: .named("label"), type: .text)
            changed.properties[.opacity] = .number(0.75)
            changed.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
            host.apply(changed)

            XCTAssertEqual(try XCTUnwrap(host.view(id: .named("label"))).drawnOpacity, 0.75, accuracy: GTKView.opacityStep)
            XCTAssertFalse(host.runtime.animator.isMoving)
        }
    }

    /// One state, one channel: both sliders stand at the same value on every frame, and the waiter hears the arrival.
    func testAChannelMovesEveryBoundControlOnTheSameFrames() throws {
        try onUIThread {
            let clock = DriverClock()
            let level = State(wrappedValue: 0.0)
            let arrived = State(wrappedValue: false)
            let host = GTKRuntime.running(clock: clock) {
                VStack {
                    Text(arrived.wrappedValue ? "arrived" : "away")
                    Slider(level.projectedValue)
                    Slider(level.projectedValue)
                    Button("Go").onClicked(policy: .ignoreWhileRunning) {
                        let result = try await XCTUnwrap(level.projectedValue.motionChannel).move(to: 1, .eased(.milliseconds(200), curve: .linear)).result()
                        arrived.wrappedValue = result == .reached(.animated)
                    }
                }
            }
            let sliders = host.views(GTKSliderView.self)
            XCTAssertEqual(sliders.count, 2)

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            clock.now = 100
            host.frame()
            XCTAssertEqual(sliders.map(\.value), [0.5, 0.5])

            clock.now = 200
            host.frame()
            XCTAssertEqual(sliders.map(\.value), [1, 1])

            host.settle { arrived.wrappedValue }
            XCTAssertEqual(host.views(GTKTextView.self).map(\.text), ["arrived"])
        }
    }

    /// A stepper bound to a state on its way shows its steps on the way, frame by frame with the slider the state
    /// moves too: only what GTK paints at rest waits for the movement to land.
    func testAStepperOnAStatesChannelShowsItsStepsOnTheWay() throws {
        try onUIThread {
            let clock = DriverClock()
            let count = State(wrappedValue: 2.0)
            let host = GTKRuntime.running(clock: clock) {
                VStack {
                    Stepper(count.projectedValue).minimum(0).maximum(10).step(2)
                    Slider(count.projectedValue).minimum(0).maximum(10)
                    Button("Far").onClicked(policy: .ignoreWhileRunning) {
                        try await XCTUnwrap(count.projectedValue.motionChannel).move(to: 9.2, .eased(.milliseconds(400), curve: .linear))
                            .result()
                    }
                }
            }
            let stepper = try XCTUnwrap(host.views(GTKStepperView.self).first)
            let slider = try XCTUnwrap(host.views(GTKSliderView.self).first)
            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            XCTAssertEqual(stepper.value, 3.2, accuracy: 0.001, "the first step on its way, toward where it goes")

            clock.now = 160
            host.frame()
            XCTAssertEqual(slider.value, 4.88, accuracy: 0.001)
            XCTAssertEqual(stepper.value, 5.2, accuracy: 0.001, "the step past where the slider stands")

            clock.now = 400
            host.frame()
            XCTAssertEqual(stepper.value, 9.2, accuracy: 0.001)
        }
    }

    /// The transform stands on the element where its layout put it, turning and scaling about its pivot: GTK draws
    /// the pivot moved by the translation alone, a step along the width three times longer and turned 30 degrees,
    /// and a step down the height twice as long.
    func testTheViewIsMovedTurnedAndScaledWhereItsLayoutPutIt() throws {
        try onUIThread {
            let host = GTKRuntime.running {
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
            let label = try XCTUnwrap(host.views(GTKTextView.self).first)
            let place = try XCTUnwrap(label.placed)
            let pivot = label.drawn((0, 20))
            let along = label.drawn((1, 20))
            let down = label.drawn((0, 21))

            XCTAssertEqual(place.y, 0, "the layout's place stays where the layout put it")
            XCTAssertEqual(pivot.x, place.x + 10, accuracy: 0.01, "the pivot's left edge, moved by the translation")
            XCTAssertEqual(pivot.y, place.y + 20, accuracy: 0.01, "halfway down the 40 it was placed at")
            XCTAssertEqual(along.x - pivot.x, 3 * 0.866_025, accuracy: 0.01)
            XCTAssertEqual(along.y - pivot.y, 3 * 0.5, accuracy: 0.01)
            XCTAssertEqual(down.x - pivot.x, -2 * 0.5, accuracy: 0.01)
            XCTAssertEqual(down.y - pivot.y, 2 * 0.866_025, accuracy: 0.01)
        }
    }

    func testAMoveCarriedByAChannelTravelsOnTheDisplaysFrames() throws {
        try onUIThread {
            let clock = DriverClock()
            let offset = State(wrappedValue: 0.0)
            let host = GTKRuntime.running(clock: clock) {
                VStack {
                    Text("moving").translationX(offset.projectedValue)
                    Button("Go").onClicked(policy: .ignoreWhileRunning) {
                        try await XCTUnwrap(offset.projectedValue.motionChannel).move(to: 100, .eased(.milliseconds(200), curve: .linear)).result()
                    }
                }
            }
            let label = try XCTUnwrap(host.views(GTKTextView.self).first)

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            let place = try XCTUnwrap(label.placed)
            clock.now = 100
            host.frame()
            XCTAssertEqual(label.drawn((0, 0)).x - place.x, 50, accuracy: 0.01)

            clock.now = 200
            host.frame()
            XCTAssertEqual(label.drawn((0, 0)).x - place.x, 100, accuracy: 0.01)
        }
    }

    /// A view moved, turned or scaled draws its own color wherever GSK renders it - the cairo renderer, without GL,
    /// draws a transform of no known kind as hot pink.
    func testAMovedViewDrawsItsOwnColor() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    ZStack {
                        Rectangle()
                            .fill(.red)
                            .width(20)
                            .height(20)
                            .horizontalAlignment(.start)
                            .verticalAlignment(.start)
                            .translationX(30).translationY(30)
                        Rectangle()
                            .fill(.blue)
                            .width(20)
                            .height(20)
                            .horizontalAlignment(.start)
                            .verticalAlignment(.start)
                            .translationX(60).rotation(45)
                    }.width(100).height(100).id("room")
                }.horizontalAlignment(.start).verticalAlignment(.start)
            }
            host.layOut()
            let room = try XCTUnwrap(host.view(id: .named("room")))

            XCTAssertEqual(room.pixels(at: [(40, 40)]), [0xFFFF_0000], "moved")
            XCTAssertEqual(room.pixels(at: [(70, 10)]), [0xFF00_00FF], "moved and turned")
        }
    }
}
