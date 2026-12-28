// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

final class AndroidGestureTests: XCTestCase {
    static var allTests: [(String, (AndroidGestureTests) -> () throws -> Void)] {
        [
            ("testTapsAreCountedToTheCountAsked", testTapsAreCountedToTheCountAsked),
            ("testAPanSaysHowFarItHasCome", testAPanSaysHowFarItHasCome),
            ("testPuttingAPrivateCardBackDropsNoText", testPuttingAPrivateCardBackDropsNoText),
            ("testAReleaseCannotReplaceTheLastPreview", testAReleaseCannotReplaceTheLastPreview),
            ("testAPlainTextDocumentIsNoEmptyText", testAPlainTextDocumentIsNoEmptyText),
            ("testAPrivateCardIsLiftedWhereTheFingerPressed", testAPrivateCardIsLiftedWhereTheFingerPressed),
            ("testADragEndsThoughItsPageWasCovered", testADragEndsThoughItsPageWasCovered),
            ("testOnlyAnUnclaimedHoldCanLiftItsCurrentRow", testOnlyAnUnclaimedHoldCanLiftItsCurrentRow),
            ("testHoldingAnOrdinaryButtonLiftsTheRowThatCarriesIt", testHoldingAnOrdinaryButtonLiftsTheRowThatCarriesIt),
            ("testACardMovedInItsSurfaceIsDraggedToItsEnd", testACardMovedInItsSurfaceIsDraggedToItsEnd),
            ("testARefusedDragLeavesTheOneUnderWayItsEnd", testARefusedDragLeavesTheOneUnderWayItsEnd),
            ("testACardThatGivesIsDroppedUnderTheFinger", testACardThatGivesIsDroppedUnderTheFinger),
            ("testASwipePastItsThresholdSaysItsDirection", testASwipePastItsThresholdSaysItsDirection),
            ("testAPinchSaysItsScaleAndWhereItIsCentered", testAPinchSaysItsScaleAndWhereItIsCentered),
            ("testAPinchIsNoTapAndACancelledOneIsCancelled", testAPinchIsNoTapAndACancelledOneIsCancelled),
            ("testThePointerPressesMovesReleasesAndHovers", testThePointerPressesMovesReleasesAndHovers),
            ("testAPressOnAViewInFrontIsNotHeardBehindIt", testAPressOnAViewInFrontIsNotHeardBehindIt),
            ("testASecondFingerIsTheViewsItLandsOn", testASecondFingerIsTheViewsItLandsOn),
            ("testAFingerHeldStandsWhereItIsWhileASecondPresses", testAFingerHeldStandsWhereItIsWhileASecondPresses),
            ("testTwoFingersThroughALayoutAreOnePinchOfTheViewTheyBeganOn", testTwoFingersThroughALayoutAreOnePinchOfTheViewTheyBeganOn),
            ("testAHandOnACardThatAnswersATapMovesTheRun", testAHandOnACardThatAnswersATapMovesTheRun),
            ("testAHandOnAScrollerStaysTakenAsItMoves", testAHandOnAScrollerStaysTakenAsItMoves),
            ("testAViewThrownShortAndFastIsDismissed", testAViewThrownShortAndFastIsDismissed),
        ]
    }

    /// Two taps near each other, soon after each other, are a double tap; one alone, or two slow ones, are not.
    func testTapsAreCountedToTheCountAsked() throws {
        try onMainActor {
            let heard = Received<String>()
            let (host, box) = try Self.box { $0.onTapped(count: 2) { heard.values.append("double") } }

            box.touch(0, x: 50, y: 50, at: 0)
            box.touch(1, x: 50, y: 50, at: 50)
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, [])
            box.touch(0, x: 52, y: 50, at: 150)
            box.touch(1, x: 52, y: 50, at: 200)
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["double"])

            box.touch(0, x: 50, y: 50, at: 1000)
            box.touch(1, x: 50, y: 50, at: 1050)
            box.touch(0, x: 50, y: 50, at: 2000)
            box.touch(1, x: 50, y: 50, at: 2050)
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["double"])
        }
    }

    /// A pan says how far it has come in points, from where it began - its end the totals it reached.
    func testAPanSaysHowFarItHasCome() throws {
        try onMainActor {
            let heard = Received<String>()
            let (host, box) = try Self.box {
                $0.onPanUpdated { heard.values.append("\($0.phase) \(Int($0.total.x)) \(Int($0.total.y))") }
            }

            box.touch(0, x: 10, y: 10, at: 0)
            box.touch(2, x: 110, y: 10, at: 20)
            box.touch(2, x: 170, y: 30, at: 40)
            box.touch(1, x: 170, y: 30, at: 60)
            host.settle { heard.values.count == 4 }

            XCTAssertEqual(heard.values, ["began 0 0", "changed 50 0", "changed 80 10", "ended 80 10"])
        }
    }

    /// A swipe in a direction asked for, past its threshold, says the direction; one the other way, or too short,
    /// says nothing.
    func testASwipePastItsThresholdSaysItsDirection() throws {
        try onMainActor {
            let heard = Received<Int32>()
            let (host, box) = try Self.box {
                $0.onSwiped(directions: [.left, .up], threshold: 40) { heard.values.append($0.rawValue) }
            }

            for (fromX, fromY, toX, toY) in [(50, 150, 150, 150), (150, 150, 50, 150), (150, 150, 150, 90), (150, 150, 150, 50)] {
                box.touch(0, x: Float(fromX), y: Float(fromY), at: 0)
                box.touch(2, x: Float(toX), y: Float(toY), at: 20)
                box.touch(1, x: Float(toX), y: Float(toY), at: 40)
            }
            host.runtime.pump.turn()

            XCTAssertEqual(heard.values, [2, 4])
        }
    }

    /// Two fingers spreading from 600 to 900 pixels apart in steps of 75: the pinch begins once Android tells
    /// it apart - at the first step, 675 - changes from there to 900 and ends, centered where the fingers are.
    func testAPinchSaysItsScaleAndWhereItIsCentered() throws {
        try onMainActor {
            let phases = Received<String>()
            let scales = Received<Double>()
            let (host, box) = try Self.box {
                $0.onPinchUpdated { pinch in
                    phases.values.append("\(pinch.phase) \(pinch.pivot.x) \(pinch.pivot.y)")
                    if pinch.phase == .changed { scales.values.append(pinch.scale) }
                }
            }

            TestTouches.pinch(box, x: 100, y: 100, from: 600, to: 900)
            host.runtime.pump.turn()

            XCTAssertEqual(phases.values.first, "began 0.5 0.5")
            XCTAssertEqual(phases.values.last, "ended 0.5 0.5")
            XCTAssertEqual(scales.values.last ?? 0, 900.0 / 675.0, accuracy: 0.01, "the spread since the pinch began")
        }
    }

    /// A pinch on a view that answers a tap is no tap, however still the finger it ends with; a pinch the touch's
    /// cancellation ends - a parent taking the touch - is cancelled, not ended.
    func testAPinchIsNoTapAndACancelledOneIsCancelled() throws {
        try onMainActor {
            let heard = Received<String>()
            let (host, box) = try Self.box {
                $0.onTapped { heard.values.append("tapped") }
                    .onPinchUpdated { if $0.phase != .changed { heard.values.append("\($0.phase)") } }
            }

            // A view's own click comes in a message of the UI thread's own, posted to a view in a window.
            Java.call(TestContext.window.reference, AndroidDriver.setContentView, .object(host.root.reference))
            @MainActor func settled() {
                TestWindow.run(for: 50)
                host.runtime.pump.turn()
            }
            box.touch(0, x: 10, y: 10, at: 0)
            box.touch(1, x: 10, y: 10, at: 50)
            settled()
            TestTouches.pinchHolding(box, x: 20, y: 100, from: 600, to: 900)
            settled()
            TestTouches.pinchCancelled(box, x: 100, y: 100, from: 600, to: 900)
            settled()

            XCTAssertEqual(heard.values, ["tapped", "began", "ended", "began", "cancelled"])
        }
    }

    /// A PEN PRESSED TO THE SCREEN SAYS WHERE IT IS AS IT MOVES, until it lets go, in points; a finger hovers over nothing,
    /// so it presses and lets go alone; and a mouse enters, moves and leaves.
    func testThePointerPressesMovesReleasesAndHovers() throws {
        try onMainActor {
            let heard = Received<String>()
            let (host, box) = try Self.box {
                $0.onPointerPressed { heard.values.append("pressed \(Int($0.x)) \(Int($0.y))") }
                    .onPointerMoved { heard.values.append("moved \(Int($0.x)) \(Int($0.y))") }
                    .onPointerReleased { heard.values.append("released \(Int($0.x)) \(Int($0.y))") }
                    .onPointerEntered { heard.values.append("entered") }
                    .onPointerExited { heard.values.append("exited") }
            }
            @MainActor func stroke(by tool: TestTouches.Tool) -> [String] {
                heard.values = []
                for (action, x) in [(Int32(0), Float(20)), (2, 30), (1, 30)] {
                    TestTouches.touch(box, action, x: x, y: 40, by: tool)
                }
                host.runtime.pump.turn()
                return heard.values
            }

            XCTAssertEqual(stroke(by: .pen), ["pressed 10 20", "moved 15 20", "released 15 20"], "a pen")
            XCTAssertEqual(stroke(by: .finger), ["pressed 10 20", "released 15 20"], "a finger")

            heard.values = []
            TestTouches.hover(box, x: 20, y: 40)
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["entered", "moved 15 20", "exited"], "a mouse")
        }
    }

    /// A press on a view in front is that view's, whether or not it answers: a view behind it hears no tap - a touch
    /// handed down the window from its root, as Android hands a user's.
    func testAPressOnAViewInFrontIsNotHeardBehindIt() {
        onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                ZStack {
                    Rectangle()
                        .fill(.red)
                        .onTapped { heard.values.append("behind") }
                    Rectangle()
                        .fill(.blue)
                }
                .width(100).height(100).alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()

            for (action, time) in [(Int32(0), Int64(0)), (1, 50)] {
                let event = Java.callStaticObject(
                    TestJava.motionEvent, TestJava.obtain, .long(0), .long(time), .int(action), .float(100), .float(100),
                    .int(0))
                _ = Java.callBool(host.root.reference, TestJava.dispatchTouchEvent, .object(event))
                Java.call(event!, TestJava.recycle)
                Java.release(local: event)
            }
            host.settle { !heard.values.isEmpty }

            XCTAssertEqual(heard.values, [], "the box in front took the press")
        }
    }

    /// A SECOND FINGER IS THE VIEW'S IT LANDS ON, as Android hands a user's touches down a window: a finger dragging
    /// one view while a second presses the view beside it - the second is tapped, and the first pans with its one
    /// finger, pinched by none; the touch cancelled with both down cancels the pan and taps nothing.
    func testASecondFingerIsTheViewsItLandsOn() {
        onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .onPanUpdated { if $0.phase != .changed { heard.values.append("pan \($0.phase)") } }
                        .onPinchUpdated { heard.values.append("pinch \($0.phase)") }
                        .height(100)
                    Rectangle()
                        .fill(.blue)
                        .onTapped { heard.values.append("tapped") }
                        .height(100)
                }
                .spacing(0).width(200).alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            // A view's own click comes in a message of the UI thread's own, posted to a view in a window.
            Java.call(TestContext.window.reference, AndroidDriver.setContentView, .object(host.root.reference))
            @MainActor func settled() {
                TestWindow.run(for: 50)
                host.runtime.pump.turn()
            }

            TestTouches.held(host.root, at: (100, 100), pressing: (100, 300), moved: 120)
            settled()
            XCTAssertEqual(heard.values, ["pan began", "tapped", "pan ended"])

            heard.values = []
            TestTouches.held(host.root, at: (100, 100), pressing: (100, 300), moved: 120, cancelled: true)
            settled()
            XCTAssertEqual(heard.values, ["pan began", "pan cancelled"])
        }
    }

    /// A FINGER HELD STANDS WHERE IT IS on the screen while a second presses the view beside it, in a layout lower
    /// on the screen than the window's top: the pan goes only across, as the held finger does.
    func testAFingerHeldStandsWhereItIsWhileASecondPresses() {
        onMainActor {
            let down = Received<Int>(), tapped = Received<String>()
            let host = AndroidRuntime.running {
                VStack {
                    Rectangle().fill(.green).height(20)
                    VStack {
                        Rectangle()
                            .fill(.red)
                            .onPanUpdated { down.values.append(Int($0.total.y.rounded())) }
                            .height(100)
                        Rectangle()
                            .fill(.blue)
                            .onTapped { tapped.values.append("tapped") }
                            .height(100)
                    }
                    .spacing(0)
                }
                .spacing(0).width(200).alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            Java.call(TestContext.window.reference, AndroidDriver.setContentView, .object(host.root.reference))

            TestTouches.held(host.root, at: (100, 200), pressing: (100, 430), moved: 120)
            TestWindow.run(for: 50)
            host.runtime.pump.turn()
            XCTAssertEqual(tapped.values, ["tapped"])
            XCTAssertFalse(down.values.isEmpty)
            XCTAssertEqual(Set(down.values), [0], "the pan went down by \(down.values)")
        }
    }

    /// TWO FINGERS ON ONE VIEW ARE ONE PINCH through the layouts above it - the second landing on the view, or past
    /// it where no view of the layout stands, as Android gives a finger no view takes to the view the touch has.
    func testTwoFingersThroughALayoutAreOnePinchOfTheViewTheyBeganOn() {
        onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .onPinchUpdated { if $0.phase != .changed { heard.values.append("\($0.phase)") } }
                        .width(400).height(200)
                        .alignment(horizontal: .start)
                }
                .width(540).alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()

            // Both on the view, 800 pixels wide; then the second past its edge, on the layout alone.
            TestTouches.pinch(host.root, x: 400, y: 200, from: 600, to: 760)
            TestTouches.pinch(host.root, x: 500, y: 200, from: 600, to: 700)
            host.runtime.pump.turn()

            XCTAssertEqual(heard.values, ["began", "ended", "began", "ended"])
        }
    }

    /// A HAND ON A CARD THAT ANSWERS A TAP MOVES THE RUN: the layout sees the finger before the card does, so a
    /// finger put down on the card and dragged along the run is the layout's - and no tap of the card.
    func testAHandOnACardThatAnswersATapMovesTheRun() throws {
        try onMainActor {
            let turn = State(wrappedValue: 0.0)
            let tapped = Received<Int>()
            let host = AndroidRuntime.running {
                Layout([0, 1, 2, 3], parameters: turn.projectedValue) { card in
                    Rectangle()
                        .fill(.red)
                        .onTapped { tapped.values.append(card) }
                } placements: { _, phase in
                    (0..<4).map { Placement(Rect(x: (Double($0) - phase) * 100, y: 0, width: 100, height: 100)) }
                }
                .interaction(
                    .value(turn.projectedValue, gesture: .translation(.horizontal, unit: .points(100))).reversed(true).range(0...3).snaps(.every(1))
                        .release(.projected(.eased(.milliseconds(400)))))
                .height(100)
                .motionLaw(.none, for: turn.projectedValue)
            }
            host.layOut()
            let layout = try XCTUnwrap(host.views(AndroidZStackView.self).first)

            // 150 points to the left, on the first card, in six steps of 50 pixels.
            layout.touch(0, x: 100, y: 100, at: 0)
            for step in 1...6 { layout.touch(2, x: 100 - Float(step) * 50, y: 100, at: Int64(step) * 20) }
            // The hand's moves reach the run at the next display frame, as one.
            host.frame()
            host.settle { turn.wrappedValue >= 1 }

            XCTAssertGreaterThanOrEqual(turn.wrappedValue, 1, "the run moved with the finger")
            layout.touch(1, x: -200, y: 100, at: 140)
            host.runtime.pump.turn()
            XCTAssertEqual(tapped.values, [], "a hand is no tap")
        }
    }

    /// A VIEW THROWN AWAY GOES AT THE FINGER'S SPEED: the view follows the finger, so its own points move with it,
    /// and a speed read there says the finger stood or went back - the throw is read where the finger stands on the
    /// screen, and a short fast one carries the view past its threshold.
    func testAViewThrownShortAndFastIsDismissed() throws {
        try onMainActor {
            let dismissed = Received<Int>()
            let host = AndroidRuntime.running {
                ZStack {
                    Rectangle()
                        .fill(.red)
                        .width(100)
                        .height(100)
                        .interaction(.drag(.vertical).dismissal(directions: .up, threshold: 120))
                        .onDismissed { _ in dismissed.values.append(1) }
                }
                .height(600)
            }
            host.layOut()
            let room = try XCTUnwrap(host.views(AndroidZStackView.self).first)
            let (x, y, point) = (Float(540), Float(300 * room.density), Float(room.density))

            // 90 points up in 60 milliseconds, the view drawn after the finger at each step.
            room.touch(0, x: x, y: y, at: 0)
            for step in 1...6 {
                room.touch(2, x: x, y: y - Float(step) * 15 * point, at: Int64(step) * 10)
                host.frame()
            }
            room.touch(1, x: x, y: y - 90 * point, at: 70)
            host.settle {
                host.frame()
                return !dismissed.values.isEmpty
            }

            XCTAssertEqual(dismissed.values, [1], "thrown at 1500 points a second, the view is carried past 120")
        }
    }

    /// A HAND ON A SCROLLER STAYS TAKEN AS IT MOVES: the scroller's own views carry its listener too, for the
    /// finger's hold, and a touch the gestures saw before them is not shown the gestures again - the touch
    /// called off in the scroller's parts as the hand takes it is no end of the hand.
    func testAHandOnAScrollerStaysTakenAsItMoves() throws {
        try onMainActor {
            let offset = State(wrappedValue: 0.0)
            let host = AndroidRuntime.running {
                ScrollView {
                    Rectangle()
                        .fill(.red)
                        .height(400)
                }
                .interaction(.value(offset.projectedValue, gesture: .translation(.horizontal)).range(0...200).release(.stay))
                .width(100)
                .height(100)
                .alignment(horizontal: .start, vertical: .top)
                .motionLaw(.none, for: offset.projectedValue)
            }
            host.layOut()
            let scroller = try XCTUnwrap(host.views(AndroidScrollView.self).first)

            // 80 points to the right, in four steps of 40 pixels.
            scroller.touch(0, x: 20, y: 100, at: 0)
            for step in 1...4 { scroller.touch(2, x: 20 + Float(step) * 40, y: 100, at: Int64(step) * 20) }
            host.frame()
            host.settle { offset.wrappedValue >= 60 }

            XCTAssertGreaterThanOrEqual(offset.wrappedValue, 60, "the state went with the finger past its first step")
            scroller.touch(1, x: 180, y: 100, at: 100)
            host.runtime.pump.turn()
        }
    }

    /// A box of 100 points - 200 pixels - at the top left, listening as `listens` has it.
    @MainActor
    private static func box(_ listens: @escaping @MainActor (Rectangle) -> any View) throws -> (AndroidRuntime, AndroidView) {
        let host = AndroidRuntime.running {
            listens(
                Rectangle()
                    .fill(.red)
                    .width(100)
                    .height(100)
                    .alignment(horizontal: .start, vertical: .top))
        }
        host.layOut()
        return (host, try XCTUnwrap(host.views(AndroidShapeView.self).first))
    }

    /// A finger on `view`, step after step, the runtime going on between: what holds after each is waited for.
    @MainActor
    private struct Finger {
        let host: AndroidRuntime
        let view: AndroidView
        private let runner = Java.findClass("stateui/android/test/StateUITestRunner")

        /// Where on the view the finger comes down, shares of its width and height.
        private let place: (across: Float, down: Float)

        init(_ host: AndroidRuntime, on id: String, at place: (across: Float, down: Float) = (0.5, 0.5)) throws {
            self.place = place
            Java.call(TestContext.window.reference, AndroidDriver.setContentView, .object(host.root.reference))
            host.layOut()
            TestWindow.run(for: 100)
            self.host = host
            view = try XCTUnwrap(host.view(id: .named(id)))
        }

        func down(until holds: () -> Bool) { touch(0, until: holds) }
        func moves(until holds: () -> Bool) { touch(2, until: holds) }
        func up(until holds: () -> Bool) { touch(1, until: holds) }

        /// A long press drags what another application would.
        func liftsFromOutside(document: Bool) {
            Java.callStatic(runner, Java.staticMethod(runner, "liftsFromOutside", "(Landroid/view/View;Z)V"),
                            .object(view.reference), .bool(document))
        }

        var liftedFromOutside: Bool { Java.callStaticBool(runner, Java.staticMethod(runner, "liftedFromOutside", "()Z")) }

        private func touch(_ action: Int32, until holds: () -> Bool) {
            Java.callStatic(runner, Java.staticMethod(runner, "touch", "(Landroid/view/View;IFF)V"),
                            .object(view.reference), .int(action), .float(place.across), .float(place.down))
            for _ in 0..<150 {
                TestWindow.run(for: 20)
                host.runtime.pump.turn()
                if holds() { break }
            }
        }
    }

    /// A CARD PUT BACK WHERE IT STOOD DROPS NO TEXT ON ITSELF: what it carries is the application's own value.
    func testPuttingAPrivateCardBackDropsNoText() throws {
        try onMainActor {
            let area = LocalDrag<Int>()
            var (received, phases): ([String], [GesturePhase]) = ([], [])
            let host = AndroidRuntime.running(reducesMotion: true) {
                ZStack {
                    Rectangle().fill(.red).width(160).height(100)
                        .dragValue(7, in: area).onDropped { received.append($0) }.id("card")
                }
                .onLocalDropUpdated(in: area) { phases.append($0.phase) }
            }
            defer { host.finish() }
            let finger = try Finger(host, on: "card")
            finger.down { phases.contains(.began) }
            XCTAssertTrue(phases.contains(.began), "the native drag never began")
            finger.moves { phases.contains(.changed) }
            finger.up { phases.contains(.ended) || phases.contains(.cancelled) }
            XCTAssertEqual(phases.last, .ended)
            XCTAssertEqual(received, [], "the card imported its private drag")
        }
    }

    /// A RELEASE DOES WHAT WAS PREVIEWED LAST or nothing: a destination that changed since is refused.
    func testAReleaseCannotReplaceTheLastPreview() throws {
        try onMainActor {
            for changes in [false, true] {
                let area = LocalDrag<Int>()
                let (destination, preview) = (State(wrappedValue: 2), State<Int?>(wrappedValue: nil))
                var performed: [Int] = []
                var proposed: [Point] = []
                let host = AndroidRuntime.running(reducesMotion: true) {
                    ZStack { Rectangle().fill(.red).width(160).height(100).dragValue(1, in: area).id("card") }
                        .onLocalDrop(in: area, proposing: { update in
                            proposed.append(update.at)
                            return destination.wrappedValue
                        }, preview: preview.projectedValue) {
                            performed.append($0)
                        }
                }
                defer { host.finish() }
                let finger = try Finger(host, on: "card")
                finger.down { !proposed.isEmpty }
                // A move of its own is proposed, a finger's step off where it began.
                let moved = { zip(proposed.prefix(1), proposed.suffix(1)).contains { $1.x > $0.x + 2 } }
                finger.moves(until: moved)
                XCTAssertTrue(moved(), "the native drag never moved")
                XCTAssertEqual(preview.wrappedValue, 2, "the native drag never previewed")
                if changes { destination.wrappedValue = 3 }
                finger.up { preview.wrappedValue == nil }
                XCTAssertNil(preview.wrappedValue)
                XCTAssertEqual(performed, changes ? [] : [2], "the destination changed: \(changes)")
            }
        }
    }

    /// A CARD IS LIFTED WHERE THE FINGER PRESSED IT.
    func testAPrivateCardIsLiftedWhereTheFingerPressed() throws {
        try onMainActor {
            let area = LocalDrag<Int>()
            var heard: [(phase: GesturePhase, at: Point)] = []
            let host = AndroidRuntime.running(reducesMotion: true) {
                ZStack { Rectangle().fill(.red).width(160).height(100).dragValue(7, in: area).id("card") }
                    .width(160).height(100).layoutDirection(.leftToRight)
                    .onLocalDropUpdated(in: area) { heard.append(($0.phase, $0.at)) }
            }
            defer { host.finish() }
            let finger = try Finger(host, on: "card", at: (0.25, 0.8))
            finger.down { !heard.isEmpty }
            finger.moves { heard.contains { $0.phase == .changed } }
            finger.up { heard.last?.phase == .ended || heard.last?.phase == .cancelled }
            let first = try XCTUnwrap(heard.first)
            XCTAssertEqual(first.at.x, 40, accuracy: 1, "the card was lifted by its middle")
            XCTAssertEqual(first.at.y, 80, accuracy: 1)
            XCTAssertEqual(heard.last?.phase, .ended)
        }
    }

    /// A DRAG ENDS THOUGH ITS PAGE WAS COVERED MEANWHILE, and the view offers what is said of it since.
    func testADragEndsThoughItsPageWasCovered() throws {
        try onMainActor {
            let path = State<[Int]>(wrappedValue: [])
            let (words, draggable) = (State(wrappedValue: "Before"), State(wrappedValue: true))
            var said: [String] = []
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(path.projectedValue) {
                    VStack {
                        Rectangle().fill(.red).width(160).height(100)
                            .dragText(words.wrappedValue).isDraggable(draggable.wrappedValue)
                            .onDragStarting { said.append("start") }
                            .onDragEnded { said.append("end") }
                            .id("card")
                    }
                } destination: { _ in
                    Text("Folder")
                }
            }
            defer { host.finish() }
            let finger = try Finger(host, on: "card")
            finger.down { said == ["start"] }
            path.wrappedValue = [1]
            var steps = 0
            finger.moves { steps += 1; return steps == 10 }
            finger.up { said.count == 2 }
            XCTAssertEqual(said, ["start", "end"], "Android told the covered view no end")

            words.wrappedValue = "After"
            path.wrappedValue = []
            host.runtime.pump.turn()
            XCTAssertEqual(finger.view.offered.words, "After", "it drags the words of a drag long over")
            draggable.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertNil(finger.view.offered.words, "turned off, it is dragged still")
        }
    }

    func testOnlyAnUnclaimedHoldCanLiftItsCurrentRow() throws {
        try onMainActor {
            let area = LocalDrag<Int>()
            let enabled = State(wrappedValue: false)
            let host = AndroidRuntime.running(reducesMotion: true) {
                ZStack {
                    let row = HStack {
                        Button("Edit") {}.id("edit")
                        Button("Actions") {}.contextMenu { Button("Keep") {} }.id("options")
                    }.id("row")
                    if enabled.wrappedValue {
                        row.dragValue(1, in: area)
                    } else {
                        row
                    }
                }
                .onLocalDropUpdated(in: area) { _ in }
            }
            defer { host.finish() }
            for active in [false, true, false] {
                enabled.wrappedValue = active
                host.runtime.pump.turn()
                host.layOut()
                let button = try XCTUnwrap(host.view(id: .named("edit")) as? AndroidButtonView)
                XCTAssertEqual(button.takesLongPress, active)
                if active {
                    let row = try XCTUnwrap(host.view(id: .named("row")))
                    XCTAssertTrue(button.enclosingDrag() === row)
                    let options = try XCTUnwrap(host.view(id: .named("options")) as? AndroidButtonView)
                    XCTAssertFalse(options.longClicked(), "the context menu owns this hold")
                }
            }
        }
    }

    func testHoldingAnOrdinaryButtonLiftsTheRowThatCarriesIt() throws {
        try onMainActor {
            let area = LocalDrag<Int>()
            var phases: [GesturePhase] = []
            var taps = 0
            let host = AndroidRuntime.running(reducesMotion: true) {
                ZStack {
                    ZStack {
                        Button("Edit") { taps += 1 }.width(140).height(60).id("edit")
                    }
                    .width(260).height(80).dragValue(7, in: area).id("row")
                }
                .onLocalDropUpdated(in: area) { drop in
                    XCTAssertEqual(drop.value, 7)
                    phases.append(drop.phase)
                }
            }
            defer { host.finish() }
            let finger = try Finger(host, on: "edit")
            finger.down { phases.contains(.began) }
            finger.moves { phases.contains(.changed) }
            finger.up { phases.contains(.ended) || taps > 0 }
            XCTAssertEqual(phases.first, .began)
            XCTAssertTrue(phases.contains(.changed))
            XCTAssertEqual(phases.last, .ended)
            XCTAssertEqual(taps, 0)
        }
    }

    /// A CARD GIVEN TO ANOTHER COLUMN OF ITS SURFACE AS IT IS DRAGGED IS LET GO THERE, once.
    func testACardMovedInItsSurfaceIsDraggedToItsEnd() throws {
        try onMainActor {
            let area = LocalDrag<Int>()
            let moved = State(wrappedValue: false)
            var (phases, ends): ([GesturePhase], Int) = ([], 0)
            @MainActor func card() -> some View {
                VStack {
                    Rectangle().fill(.red).width(160).height(100).dragValue(7, in: area).onDragEnded { ends += 1 }.id("face")
                }
                .id("card")
            }
            let host = AndroidRuntime.running(reducesMotion: true) {
                ZStack {
                    HStack {
                        VStack { if !moved.wrappedValue { card() } }
                        VStack { if moved.wrappedValue { card() } }
                    }
                }
                .onLocalDropUpdated(in: area) {
                    phases.append($0.phase)
                    if $0.phase == .changed { moved.wrappedValue = true }
                }
                .identityScope(keeping: ["card"])
            }
            defer { host.finish() }
            let finger = try Finger(host, on: "face")
            finger.down { phases == [.began] }
            finger.moves { phases.contains(.changed) }
            XCTAssertTrue(moved.wrappedValue, "the native drag never moved")
            host.runtime.pump.turn()
            finger.up { ends > 0 }
            XCTAssertEqual(phases.last, .ended, "the lift told nothing")
            XCTAssertEqual(ends, 1)
        }
    }

    /// A DRAG REFUSED WHILE ANOTHER IS UNDER WAY leaves that one its way and its end.
    func testARefusedDragLeavesTheOneUnderWayItsEnd() throws {
        try onMainActor {
            for carriesValue in [false, true] {
                let area = LocalDrag<Int>()
                var (said, phases): ([String], [GesturePhase]) = ([], [])
                let host = AndroidRuntime.running(reducesMotion: true) {
                    ZStack {
                        VStack {
                            if carriesValue {
                                Rectangle().fill(.red).width(160).height(100).dragValue(1, in: area)
                                    .onDragStarting { said.append("start") }.onDragEnded { said.append("end") }.id("one")
                                Rectangle().fill(.blue).width(160).height(100).dragValue(2, in: area).id("two")
                            } else {
                                Rectangle().fill(.red).width(160).height(100).dragText("One")
                                    .onDragStarting { said.append("start") }.onDragEnded { said.append("end") }.id("one")
                                Rectangle().fill(.blue).width(160).height(100).dragText("Two").id("two")
                            }
                        }
                    }
                    .onLocalDropUpdated(in: area) { phases.append($0.phase) }
                }
                defer { host.finish() }
                let finger = try Finger(host, on: "one")
                finger.down { said == ["start"] }
                let second = try XCTUnwrap(host.view(id: .named("two")))
                XCTAssertFalse(second.startDrag(), "Android carries one drag at a time")
                if carriesValue { finger.moves { phases.contains(.changed) } }
                finger.up { said.count == 2 }
                XCTAssertEqual(said, ["start", "end"], "a value: \(carriesValue)")
                if carriesValue { XCTAssertEqual(phases.last, .ended, "the refused one took its way") }
            }
        }
    }

    /// A CARD THAT GIVES UNDER THE FINGER IS LIFTED UNDER IT, however far it gave.
    func testACardThatGivesIsDroppedUnderTheFinger() throws {
        try onMainActor {
            let area = LocalDrag<Int>()
            var heard: [(phase: GesturePhase, at: Point)] = []
            let host = AndroidRuntime.running(reducesMotion: true) {
                ZStack {
                    Rectangle().fill(.red)
                        .interaction(.press(values: .translation) { _ in PresentationOffset(translation: Point(x: 30, y: 0)) })
                        .area(.absolute(Rect(x: 0, y: 0, width: 160, height: 100)))
                        .dragValue(7, in: area).id("card")
                }
                .width(220).height(100).layoutDirection(.leftToRight)
                .onLocalDropUpdated(in: area) { heard.append(($0.phase, $0.at)) }
            }
            defer { host.finish() }
            let finger = try Finger(host, on: "card", at: (0.5, 0.5))
            finger.down { !heard.isEmpty }
            let first = try XCTUnwrap(heard.first)
            XCTAssertEqual(first.at.x, 80, accuracy: 1, "what the press moved was counted")
            XCTAssertEqual(first.at.y, 50, accuracy: 1)
            finger.moves { heard.contains { $0.phase == .changed } }
            finger.up { heard.last?.phase == .ended || heard.last?.phase == .cancelled }
            XCTAssertEqual(heard.last?.phase, .ended)
        }
    }

    /// A TEXT FILE DROPPED IS A FILE, though its kind is plain text; words dropped empty are words still.
    func testAPlainTextDocumentIsNoEmptyText() throws {
        try onMainActor {
            for document in [true, false] {
                var (words, files): ([String], [String]) = ([], [])
                let host = AndroidRuntime.running(reducesMotion: true) {
                    Rectangle().fill(.red).width(160).height(100)
                        .onDropped { words.append($0) }
                        .onDropped(files: []) { files += $0.map(\.name) }
                        .id("well")
                }
                defer { host.finish() }
                let finger = try Finger(host, on: "well")
                finger.liftsFromOutside(document: document)
                finger.down { finger.liftedFromOutside }
                XCTAssertTrue(finger.liftedFromOutside, "the native drag never began")
                finger.moves { false }
                finger.up { !words.isEmpty || !files.isEmpty }
                XCTAssertEqual(files, document ? ["draft.txt"] : [])
                XCTAssertEqual(words, document ? [] : [""], "a document was imported as empty text")
            }
        }
    }
}

/// Touches a user gives a view: `TestTouches.java`.
@MainActor
enum TestTouches {
    private static let owner = Java.findClass("stateui/android/test/TestTouches")
    private static let pinching = Java.staticMethod(owner, "pinch", "(Landroid/view/View;FFFF)V")
    private static let hovering = Java.staticMethod(owner, "hover", "(Landroid/view/View;FF)V")
    private static let hoveringOnce = Java.staticMethod(owner, "hover", "(Landroid/view/View;IFF)V")
    private static let pinchingBy = Java.staticMethod(owner, "pinchBy", "(Landroid/view/View;FFF)V")
    private static let rotating = Java.staticMethod(owner, "rotate", "(Landroid/view/View;FFF)V")
    private static let pinchingHolding = Java.staticMethod(owner, "pinchHolding", "(Landroid/view/View;FFFF)V")
    private static let pinchingCancelled = Java.staticMethod(owner, "pinchCancelled", "(Landroid/view/View;FFFF)V")

    /// What touches: Android's TOOL_TYPE_FINGER and TOOL_TYPE_STYLUS.
    enum Tool: Int32 { case finger = 1, pen = 2 }
    private static let touching = Java.staticMethod(owner, "touch", "(Landroid/view/View;IFFI)V")

    /// One step of a touch by `tool` at (`x`, `y`) pixels of the view.
    static func touch(_ view: AndroidView, _ action: Int32, x: Float, y: Float, by tool: Tool) {
        Java.callStatic(owner, touching, .object(view.reference), .int(action), .float(x), .float(y), .int(tool.rawValue))
    }

    /// A pinch whose first finger stands still at (`x`, `y`) pixels and lifts last, the second moving away.
    static func pinchHolding(_ view: AndroidView, x: Float, y: Float, from: Float, to: Float) {
        Java.callStatic(owner, pinchingHolding, .object(view.reference), .float(x), .float(y), .float(from), .float(to))
    }

    /// Two fingers either side of (`x`, `y`) pixels, `from` apart moving to `to`, and the touch cancelled.
    static func pinchCancelled(_ view: AndroidView, x: Float, y: Float, from: Float, to: Float) {
        Java.callStatic(owner, pinchingCancelled, .object(view.reference), .float(x), .float(y), .float(from), .float(to))
    }

    /// Two fingers either side of (`x`, `y`) pixels, `from` pixels apart moving to `to`, then lifted.
    static func pinch(_ view: AndroidView, x: Float, y: Float, from: Float, to: Float) {
        Java.callStatic(owner, pinching, .object(view.reference), .float(x), .float(y), .float(from), .float(to))
    }

    /// Two fingers about (`x`, `y`) pixels, one step of the pinch scaled by `scale`, then lifted.
    static func pinch(_ view: AndroidView, x: Float, y: Float, by scale: Float) {
        Java.callStatic(owner, pinchingBy, .object(view.reference), .float(x), .float(y), .float(scale))
    }

    /// Two fingers about (`x`, `y`) pixels, 600 apart, turned clockwise by `degrees`, then lifted.
    static func rotate(_ view: AndroidView, x: Float, y: Float, by degrees: Float) {
        Java.callStatic(owner, rotating, .object(view.reference), .float(x), .float(y), .float(degrees))
    }

    /// A mouse doing `action` - entering, moving or leaving - at (`x`, `y`) pixels.
    static func hover(_ view: AndroidView, action: Int32, x: Float, y: Float) {
        Java.callStatic(owner, hoveringOnce, .object(view.reference), .int(action), .float(x), .float(y))
    }

    /// A mouse entering at (`x`, `y`) pixels, moving 10 pixels right, and leaving.
    static func hover(_ view: AndroidView, x: Float, y: Float) {
        Java.callStatic(owner, hovering, .object(view.reference), .float(x), .float(y))
    }

    private static let holdingAndPressing = Java.staticMethod(owner, "heldAndPressed", "(Landroid/view/View;FFFFFZ)V")

    /// A finger at `held` pixels dragged `moved` right while a second goes down at `pressed` and lifts there - or,
    /// `cancelled`, the touch is cancelled with both down.
    static func held(
        _ view: JavaObject, at held: (x: Float, y: Float), pressing pressed: (x: Float, y: Float), moved: Float,
        cancelled: Bool = false
    ) {
        Java.callStatic(
            owner, holdingAndPressing, .object(view.reference), .float(held.x), .float(held.y), .float(pressed.x),
            .float(pressed.y), .float(moved), .bool(cancelled))
    }

    /// Two fingers either side of (`x`, `y`) pixels of a window's root, `from` pixels apart moving to `to`, lifted.
    static func pinch(_ root: JavaObject, x: Float, y: Float, from: Float, to: Float) {
        Java.callStatic(owner, pinching, .object(root.reference), .float(x), .float(y), .float(from), .float(to))
    }
}
