// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

/// A row that counts its taps - `count` of them in a quick run make one - beside a stack that answers nothing.
private struct TapsPage: View {
    let count: Int
    @State private var taps = 0
    @State private var shown = true

    var body: some View {
        VStack {
            Text("taps \(taps)")
            if shown {
                HStack { Text("row") }
                    .width(200)
                    .height(40)
                    .onTapped(count: count) { taps += 1 }
            }
            HStack { Text("plain") }
                .width(200)
                .height(40)
            Button("Hide") { shown = false }
        }
        .alignment(horizontal: .start, vertical: .top)
    }
}

/// A row long-pressed - waiting a minute - or tapped, and what it heard; a row long-pressed after a moment.
private struct LongPressPage: View {
    @State private var said = ""

    var body: some View {
        VStack {
            Text("said \(said)")
            HStack { Text("long") }
                .width(200)
                .height(40)
                .onTapped { said += "tapped; " }
                .onLongPressed(minimum: .seconds(60)) { said += "longPressed; " }
            HStack { Text("short") }
                .width(200)
                .height(40)
                .onLongPressed(minimum: .milliseconds(1)) {}
        }
        .alignment(horizontal: .start, vertical: .top)
    }
}

/// A box a press drags across, its pan moving a state from where it took it, a swipe told apart, and what the pan,
/// the pinch and the pointer said, in order.
private struct DragPage: View {
    @State private var x = 10.0
    @State private var taken = 10.0
    @State private var said = ""

    var body: some View {
        VStack {
            Text("x \(Int(x)) \(said)")
            Rectangle()
                .fill(.steelBlue)
                .width(100)
                .height(100)
                .onPanUpdated { pan in
                    said += "pan \(pan.phase.rawValue) \(Int(pan.total.x)); "
                    if pan.phase == .began { taken = x } else { x = taken + pan.total.x }
                }
                .onSwiped(directions: [.left, .right]) { direction in said += "swiped \(direction.rawValue); " }
                .onPinchUpdated { pinch in said += "pinch \(pinch.scale) at \(pinch.pivot.x); " }
                .onPointerMoved { point in said += "moved \(Int(point.x)),\(Int(point.y)); " }
                .onPointerPressed { point in said += "pressed \(Int(point.x)); " }
                .onPointerReleased { point in said += "released \(Int(point.x)); " }
        }
        .alignment(horizontal: .start, vertical: .top)
    }
}

@MainActor
final class GTKGesturesTests: XCTestCase {
    /// A CONTROLLER TAKEN OFF STAYS UNTIL GTK HAS ENDED ITS EVENT: a view that stops hearing a kind - its element
    /// dropped by the pan's own release - leaves its controllers on the widget while GTK may be dispatching the
    /// event; taken off then, a dispatch nested in it frees them under the one that runs them. By the next idle they
    /// are gone.
    func testAControllerTakenOffStaysUntilGTKHasEndedItsEvent() throws {
        try onUIThread {
            _ = GTKRuntime.running { TapsPage(count: 1) }
            let widget = try XCTUnwrap(gtk_box_new(GTK_ORIENTATION_VERTICAL, 0))
            g_object_ref_sink(UnsafeMutableRawPointer(widget))
            defer { g_object_unref(UnsafeMutableRawPointer(widget)) }
            let listening = GTKListening(widget: widget, number: -1)
            let none = Self.controllers(on: widget)
            listening.listen(for: [.drags])
            let heard = Self.controllers(on: widget)
            XCTAssertGreaterThan(heard, none)

            listening.listen(for: [])
            XCTAssertEqual(Self.controllers(on: widget), heard, "still on the widget while GTK's event may be under way")
            GTKTestHost.pump(0.05)
            XCTAssertEqual(Self.controllers(on: widget), none, "taken off by the next idle")
        }
    }

    /// How many event controllers `widget` holds.
    private static func controllers(on widget: GTKWidget) -> UInt32 {
        let list = gtk_widget_observe_controllers(widget)
        defer { g_object_unref(UnsafeMutableRawPointer(list)) }
        return g_list_model_get_n_items(list)
    }

    /// A press on a row that answers a tap taps as a button does, past its words where it draws nothing: let go over
    /// the row it taps, let go away it taps nothing, and back over the row before it lets go it taps.
    func testAPressTapsAsAButtonDoes() throws {
        try onUIThread {
            let host = GTKRuntime.running { TapsPage(count: 1) }
            let row = try XCTUnwrap(host.views(GTKStackView.self).dropFirst().first)
            let press = try XCTUnwrap(row.listening?.controllers[.taps]?.last)

            GTKTestHost.emit(press, "drag-begin", [190, 20])
            GTKTestHost.emit(press, "drag-end", [0, 0])
            host.settle { host.texts.first == "taps 1" }
            XCTAssertEqual(host.texts.first, "taps 1")

            GTKTestHost.emit(press, "drag-begin", [20, 20])
            GTKTestHost.emit(press, "drag-update", [0, 80])
            GTKTestHost.emit(press, "drag-end", [0, 80])
            GTKTestHost.emit(press, "drag-begin", [20, 20])
            GTKTestHost.emit(press, "drag-update", [0, 80])
            GTKTestHost.emit(press, "drag-update", [5, 2])
            GTKTestHost.emit(press, "drag-end", [5, 2])
            host.settle { host.texts.first == "taps 2" }

            XCTAssertEqual(host.texts.first, "taps 2", "the press let go away was none; the one back over the row was")
        }
    }

    /// A press stands over a view across the widget's whole box - its CSS padding and border included - not its
    /// content alone: a gesture's points are measured from the content's corner, and a slider's content is far
    /// smaller than its box.
    func testAPressStandsOverTheWidgetsWholeBox() throws {
        try onUIThread {
            var taps = 0
            let host = GTKRuntime.running {
                VStack { Slider(0.5).onTapped { taps += 1 }.width(80).height(40) }.alignment(horizontal: .start)
            }
            let slider = try XCTUnwrap(host.views(GTKSliderView.self).first)
            XCTAssertLessThan(gtk_widget_get_height(slider.widget), 30, "the slider's content is shorter than its box")
            let press = try XCTUnwrap(slider.listening?.controllers[.taps]?.last)

            for y in [8.0, 22.0, 30.0] {
                GTKTestHost.emit(press, "drag-begin", [28, y])
                GTKTestHost.emit(press, "drag-end", [0, 0])
            }
            host.settle { taps == 2 }
            XCTAssertEqual(taps, 2, "over the content and over the padding below it; none past the box")
        }
    }

    /// A double click whose second click lands on another of a layout's items - the first having moved it there -
    /// opens nothing more: the run is the window's, whichever view the pointer lets go on, where GTK counts each
    /// widget's presses apart.
    func testARunOfClicksIsTheWindowsWhicheverViewItLandsOn() throws {
        onUIThread {
            @MainActor final class Opened { var items: [Int] = [] }
            let opened = Opened()
            let host = GTKRuntime.running {
                Layout([0, 1]) { _ in Rectangle().fill(.red) } placements: { _ in
                    (0..<2).map { Placement(Rect(x: Double($0) * 30, y: 10, width: 20, height: 20)) }
                }
                .onItemActivated { opened.items.append($0) }
                .width(100).height(40)
            }
            defer { host.finish() }
            let cells = host.views(GTKView.self).compactMap(\.listening).filter { $0.tapRun != nil }
            XCTAssertEqual(cells.count, 2, "each item's view counts its runs")
            let (inCell, onWindow) = (Point(x: 10, y: 10), Point(x: 15, y: 20))

            cells[0].tapReleased(nil, run: 1, at: inCell, pointer: (onWindow, .milliseconds(1_000)))
            cells[1].tapReleased(nil, run: 1, at: inCell, pointer: (onWindow, .milliseconds(1_200)))
            _ = GTKTestHost.pump(until: { !opened.items.isEmpty }, within: 1)
            GTKTestHost.pump(0.2)
            XCTAssertEqual(opened.items, [0], "the double click's second click opens nothing")

            cells[1].tapReleased(nil, run: 1, at: inCell, pointer: (onWindow, .milliseconds(5_000)))
            _ = GTKTestHost.pump(until: { opened.items.count == 2 }, within: 1)
            XCTAssertEqual(opened.items, [0, 1], "a click of its own opens the item under it")

            // A finger tells no pointer on the window: its tap is its view's own, GTK's count of the widget.
            cells[0].tapReleased(nil, run: 1, at: inCell, pointer: nil)
            cells[1].tapReleased(nil, run: 1, at: inCell, pointer: nil)
            _ = GTKTestHost.pump(until: { opened.items.count == 4 }, within: 1)
            XCTAssertEqual(opened.items, [0, 1, 0, 1], "each finger's tap opens the item under it")
        }
    }

    /// GTK waits from half to twice its long-press time and refuses any other factor: a view's time beyond
    /// either stands at that end. A long press is no tap as it lets go; the next press taps again.
    func testALongPressWaitsWithinGTKsRangeAndIsNoTap() throws {
        try onUIThread {
            let host = GTKRuntime.running { LongPressPage() }
            let rows = Array(host.views(GTKStackView.self).dropFirst())
            let listening = try XCTUnwrap(rows.first?.listening)
            let time = try XCTUnwrap(listening.longPressTime)
            let gtks = time / 2
            XCTAssertGreaterThan(gtks, 0)
            XCTAssertEqual(rows.dropFirst().first?.listening?.longPressTime, gtks / 2, "half GTK's time, the least it waits")

            let press = try XCTUnwrap(listening.controllers[.taps]?.last)
            let longPress = try XCTUnwrap(listening.controllers[.longPresses]?.first)
            GTKTestHost.emit(press, "drag-begin", [20, 20])
            GTKTestHost.emit(longPress, "pressed", [20, 20])
            GTKTestHost.emit(press, "drag-end", [0, 0])
            host.settle { host.texts.first == "said longPressed; " }
            XCTAssertEqual(host.texts.first, "said longPressed; ", "long-pressed, and its release no tap")

            GTKTestHost.emit(press, "drag-begin", [20, 20])
            GTKTestHost.emit(press, "drag-end", [0, 0])
            host.settle { host.texts.first == "said longPressed; tapped; " }
            XCTAssertEqual(host.texts.first, "said longPressed; tapped; ")
        }
    }

    /// GTK hits a row across its bounds, past its words, where it draws nothing.
    func testARowIsHitWhereItDrawsNothing() throws {
        try onUIThread {
            let host = GTKRuntime.running { TapsPage(count: 1) }
            let row = try XCTUnwrap(host.views(GTKStackView.self).dropFirst().first)

            XCTAssertEqual(gtk_widget_pick(row.widget, 190, 20, GTK_PICK_DEFAULT), row.widget)
        }
    }

    /// A row that answers a tap is pressed by assistive technology as a tap; a stack that answers nothing is not.
    func testATappedRowIsPressedByAssistiveTechnology() throws {
        try onUIThread {
            let host = GTKRuntime.running { TapsPage(count: 2) }
            let rows = host.views(GTKStackView.self)
            let row = try XCTUnwrap(rows.dropFirst().first)
            let plain = try XCTUnwrap(rows.last)

            row.press()
            row.press()
            plain.press()
            host.settle { host.texts.first == "taps 2" }

            XCTAssertEqual(host.texts.first, "taps 2", "each press is one tap, whatever count the row asks for")
            XCTAssertEqual(plain.hearing, [])
        }
    }

    /// A quick run of taps answers each time it reaches the count asked for.
    func testARunOfTapsAnswersAtItsCount() throws {
        try onUIThread {
            let host = GTKRuntime.running { TapsPage(count: 2) }
            let row = try XCTUnwrap(host.views(GTKStackView.self).dropFirst().first)
            let taps = try XCTUnwrap(row.listening?.controllers[.taps]?.first)

            for run in 1...4 {
                GTKTestHost.emit(taps, "pressed", [Double(run), 20, 20])
                GTKTestHost.emit(taps, "released", [Double(run), 20, 20])
            }
            host.settle { host.texts.first == "taps 2" }

            XCTAssertEqual(host.texts.first, "taps 2")
        }
    }

    /// A press dragged moves the state it carries from where it stood, says its phases and totals - its end where it
    /// reached - and a swipe is told when it ends having gone far enough a way the view listens for; the pointer's
    /// press says where it went down and where it was let go.
    func testADragMovesItsStateAndEndsAsASwipe() throws {
        try onUIThread {
            let host = GTKRuntime.running { DragPage() }
            let box = try XCTUnwrap(host.views(GTKShapeView.self).first)
            let drag = try XCTUnwrap(box.listening?.controllers[.drags]?.first)
            let press = try XCTUnwrap(box.listening?.controllers[.pointer]?.last)

            GTKTestHost.emit(press, "drag-begin", [70, 50])
            GTKTestHost.emit(drag, "drag-begin", [70, 50])
            GTKTestHost.emit(drag, "drag-update", [-60, 5])
            GTKTestHost.emit(drag, "drag-end", [-60, 5])
            GTKTestHost.emit(press, "drag-end", [-60, 5])
            let expected = "x -50 pressed 70; pan 0 0; pan 1 -60; pan 2 -60; swiped 2; released 10; "
            host.settle { host.texts.first == expected }

            XCTAssertEqual(host.texts.first, expected)
        }
    }

    /// A press that has not gone past the drag threshold is no drag; one gone a way the view does not listen for
    /// is no swipe.
    func testADragThatWentNowhereItListensForIsNoSwipe() throws {
        try onUIThread {
            let host = GTKRuntime.running { DragPage() }
            let box = try XCTUnwrap(host.views(GTKShapeView.self).first)
            let drag = try XCTUnwrap(box.listening?.controllers[.drags]?.first)

            GTKTestHost.emit(drag, "drag-begin", [0, 0])
            GTKTestHost.emit(drag, "drag-update", [2, 1])
            GTKTestHost.emit(drag, "drag-end", [2, 1])
            GTKTestHost.emit(drag, "drag-begin", [0, 0])
            GTKTestHost.emit(drag, "drag-update", [0, -80])
            GTKTestHost.emit(drag, "drag-end", [0, -80])
            let expected = "x 10 pan 0 0; pan 1 0; pan 2 0; "
            host.settle { host.texts.first == expected }

            XCTAssertEqual(host.texts.first, expected)
        }
    }

    /// A VIEW THE HAND TAKES IS MEASURED WHERE THE HAND DOES NOT MOVE IT: GTK tells a drag's offset in the widget's
    /// own points, and the widget comes after the hand - a pointer standing still over a view it dragged thirty
    /// points is thirty points on, though the widget's own offset is nought again.
    func testAViewTheHandTakesStaysUnderAPointerStandingStill() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .width(100)
                        .height(40)
                        .interaction(.drag(.all))
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            let box = try XCTUnwrap(host.views(GTKShapeView.self).first)
            let drag = try XCTUnwrap(box.listening?.controllers[.hand]?.first)
            let element = try XCTUnwrap(host.runtime.tree.root?.first(type: .rectangle))

            GTKTestHost.emit(drag, "drag-begin", [10, 10])
            GTKTestHost.emit(drag, "drag-update", [30, 0])
            host.frame()
            XCTAssertEqual(element.drawingTransform.translationX, 30, "under the hand")

            // The widget stands thirty points on: the pointer, where it was, is at the press's own point of it.
            GTKTestHost.emit(drag, "drag-update", [0, 0])
            host.frame()
            XCTAssertEqual(element.drawingTransform.translationX, 30, "and stays, the pointer standing still")
            GTKTestHost.emit(drag, "drag-end", [0, 0])
        }
    }

    /// A HAND GTK TAKES AWAY ENDS ONCE, AS CANCELLED: its gesture's `cancel` puts the view back where its layout
    /// has it, and the drag's end GTK tells after a cancel says nothing more.
    func testAHandGTKTakesAwayEndsOnceAsCancelled() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .width(100)
                        .height(40)
                        .interaction(.drag(.all))
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            let box = try XCTUnwrap(host.views(GTKShapeView.self).first)
            let drag = try XCTUnwrap(box.listening?.controllers[.hand]?.first)
            let element = try XCTUnwrap(host.runtime.tree.root?.first(type: .rectangle))

            GTKTestHost.emit(drag, "drag-begin", [10, 10])
            GTKTestHost.emit(drag, "drag-update", [30, 0])
            host.frame()
            XCTAssertEqual(element.drawingTransform.translationX, 30, "under the hand")

            GTKTestHost.emit(drag, "cancel")
            host.frame()
            XCTAssertFalse(element.holdsView, "taken away: the hand holds it no more")
            XCTAssertEqual(element.drawingTransform.translationX, 0, "and it stands where its layout has it")

            GTKTestHost.emit(drag, "drag-end", [30, 0])
            host.frame()
            XCTAssertEqual(element.drawingTransform.translationX, 0, "the end told after says nothing more")
        }
    }

    /// A TOUCHPAD'S FINGERS BEGIN WHERE THE POINTER STANDS: a point of the window, as its surface tells it, stands in
    /// the view's own points - the window's own edge and the view's place in it counted out - so a view's own drag
    /// takes the fingers there as it takes a press.
    func testAPointOfTheWindowStandsInTheViewsOwnPoints() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Rectangle().width(120).height(80).interaction(.drag(.vertical, begins: .directional))
                }
                .padding(30)
            }
            let card = try XCTUnwrap(host.views(GTKShapeView.self).first)
            let listening = try XCTUnwrap(card.listening)
            host.settle { gtk_widget_get_width(card.widget) > 0 }
            let native = try XCTUnwrap(gtk_widget_get_native(card.widget))
            var (left, top) = (0.0, 0.0)
            gtk_native_get_surface_transform(native, &left, &top)
            var corner = graphene_point_t(x: 0, y: 0)
            var there = graphene_point_t()
            XCTAssertNotEqual(gtk_widget_compute_point(card.widget, GTKWidget(native), &corner, &there), 0)
            let origin = Point(x: Double(there.x) + left, y: Double(there.y) + top)
            XCTAssertGreaterThan(origin.y, 0, "the card stands away from the window's corner")

            let at = try XCTUnwrap(listening.inWidget(fromWindow: Point(x: origin.x + 10, y: origin.y + 5)))
            XCTAssertEqual(at.x, 10, accuracy: 0.01)
            XCTAssertEqual(at.y, 5, accuracy: 0.01)
            XCTAssertNil(listening.inWidget(fromWindow: nil), "no event, no point")
        }
    }

    /// A pinch says its scale since it began and where it is - begun first where GTK told no beginning; the pointer
    /// says where it moved.
    func testAPinchAndThePointerSayWhereTheyAre() throws {
        try onUIThread {
            let host = GTKRuntime.running { DragPage() }
            let box = try XCTUnwrap(host.views(GTKShapeView.self).first)
            let zoom = try XCTUnwrap(box.listening?.controllers[.pinches]?.first)
            let motion = try XCTUnwrap(box.listening?.controllers[.pointer]?.first)

            GTKTestHost.emit(zoom, "scale-changed", [1.5])
            GTKTestHost.emit(zoom, "scale-changed", [3])
            GTKTestHost.emit(motion, "motion", [12, 7])
            let expected = "x 10 pinch 1.0 at 0.5; pinch 1.5 at 0.5; pinch 3.0 at 0.5; moved 12,7; "
            host.settle { host.texts.first == expected }

            XCTAssertEqual(host.texts.first, expected)
        }
    }

    /// ALT AND A DRAG ARE TWO FINGERS: a view that hears a pinch hears a press with Alt - and one without it, it
    /// leaves - as the press and its mirror about its middle: twice as far from the middle, twice the spread.
    func testAnAltDragIsTwoFingers() throws {
        try onUIThread {
            let host = GTKRuntime.running { DragPage() }
            let box = try XCTUnwrap(host.views(GTKShapeView.self).first)
            let listening = try XCTUnwrap(box.listening)
            XCTAssertNotNil(listening.mirroredDrag, "a drag of its own for the press with Alt")
            XCTAssertTrue(GTKListening.takesMirrored(GDK_ALT_MASK))
            XCTAssertFalse(GTKListening.takesMirrored(GdkModifierType(0)), "a press without Alt is the view's own")

            listening.mirrored(.began, at: Point(x: 75, y: 50), middle: Point(x: 50, y: 50))
            listening.mirrored(.changed, at: Point(x: 100, y: 50), middle: Point(x: 50, y: 50))
            let expected = "x 10 pinch 1.0 at 0.5; pinch 2.0 at 0.5; "
            host.settle { host.texts.first == expected }

            XCTAssertEqual(host.texts.first, expected)
        }
    }

    /// A view listens for what its handlers ask, and its controllers come off once it leaves the tree.
    func testAViewListensForWhatItsHandlersAskAndStopsAsItLeaves() throws {
        try onUIThread {
            let host = GTKRuntime.running { TapsPage(count: 1) }
            let rows = host.views(GTKStackView.self)
            let row = try XCTUnwrap(rows.dropFirst().first)
            let before = row.controllerCount
            let tapping = try XCTUnwrap(row.listening?.controllers[.taps]).count
            XCTAssertEqual(row.hearing, .taps)
            XCTAssertEqual(try XCTUnwrap(rows.last).hearing, [])

            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            host.settle { row.hearing.isEmpty }

            XCTAssertEqual(row.hearing, [])
            XCTAssertEqual(row.controllerCount, before - tapping)
        }
    }
}

private extension GTKRuntime {
    /// The words every label shows, in order.
    var texts: [String] {
        views(GTKTextView.self).map(\.text)
    }
}

private extension GTKView {
    /// Presses the view as assistive technology does, through its panel's action.
    func press() {
        gtk_widget_activate_action_variant(widget, GTKPanel.pressAction, nil)
    }

    /// How many controllers the widget holds.
    var controllerCount: Int {
        let controllers = gtk_widget_observe_controllers(widget)
        defer { g_object_unref(UnsafeMutableRawPointer(controllers)) }
        return Int(g_list_model_get_n_items(controllers))
    }
}
