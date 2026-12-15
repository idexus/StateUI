// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import StateUIConformance
import XCTest

@MainActor
final class AppKitGestureTests: XCTestCase {
    func testPointerTrackingAreaOwnerHandlesTheAppKitTrackingSelectors() {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 40, height: 20))
        let pointer = AppKitPointerRecognizer(onHeard: { _ in })
        pointer.install(on: view)
        defer { pointer.detach() }
        XCTAssertTrue(view.trackingAreas.contains { $0.owner === pointer })
        for selector in [#selector(NSResponder.mouseEntered(with:)), #selector(NSResponder.mouseExited(with:)),
                         #selector(NSResponder.mouseMoved(with:))] {
            XCTAssertTrue(pointer.responds(to: selector), NSStringFromSelector(selector))
        }
    }

    @MainActor
    func testRemovingPointerEventsDetachesTheNativeRecognizer() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var box = HostPatch(id: .named("box"), type: .rectangle)
        box.events = .replace([.pointerEntered: 20])
        host.applyForTesting(tree(box))
        let native = try XCTUnwrap(host.viewForTesting(id: .named("box")))
        XCTAssertEqual(
            native.gestureRecognizers.compactMap { $0 as? AppKitPointerRecognizer }.count,
            1)

        var changed = HostPatch(id: .named("box"), type: .rectangle)
        changed.events = .replace([:])
        host.applyForTesting(changedTree(changed))

        XCTAssertTrue(
            native.gestureRecognizers.compactMap { $0 as? AppKitPointerRecognizer }.isEmpty)
    }

    /// A press on a row's words is the row's: a text's field only shows, and leaves the press to the view
    /// around it; a press on a button inside the row is the button's.
    @MainActor
    func testAPressOnARowsWordsIsTheRows() throws {
        let taps = Received<String>()
        let host = AppKitRuntime.running {
            VStack {
                ZStack {
                    HStack {
                        Text("Title")
                        Button("Inner")
                    }
                }
                .width(240)
                .height(44)
                .onTapped { taps.values.append("row") }
            }
        }
        defer { host.finish() }
        for controller in host.windowsForTesting { controller.window?.layoutIfNeeded() }
        let row = try XCTUnwrap(host.nativeViews(NSView.self).first { view in
            view.gestureRecognizers.contains { $0 is AppKitPressRecognizer }
        })
        let press = try XCTUnwrap(row.gestureRecognizers.compactMap { $0 as? AppKitPressRecognizer }.first)

        func click(_ view: NSView) throws {
            let point = view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try XCTUnwrap(NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [], timestamp: 0,
                    windowNumber: row.window?.windowNumber ?? 0, context: nil, eventNumber: 0, clickCount: 1,
                    pressure: 1))
                type == .leftMouseDown ? press.mouseDown(with: event) : press.mouseUp(with: event)
            }
        }
        try click(try XCTUnwrap(host.nativeViews(AppKitTextView.self).first))
        try click(try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first))
        for _ in 0..<5 { host.runtime.pump.turn() }

        XCTAssertEqual(taps.values, ["row"], "the words' press is the row's; the button's is the button's")
    }

    /// A VIEW'S OWN PRESS IS HEARD WITH NO TAP: a view saying a press and hearing no tap carries the press's
    /// recognizer and no tap's, and is drawn as its effect says while the mouse is down on it.
    @MainActor
    func testAViewsOwnPressIsHeardWithNoTap() throws {
        let host = AppKitRuntime.running {
            VStack {
                Rectangle()
                    .fill(.red)
                    .width(100)
                    .height(40)
                    .interaction(.press(values: .translation) { _ in PresentationOffset(translation: Point(x: 12, y: 0)) })
            }
        }
        defer { host.finish() }
        for controller in host.windowsForTesting { controller.window?.layoutIfNeeded() }
        let view = try XCTUnwrap(host.nativeViews(NSView.self).first { view in
            view.gestureRecognizers.contains { $0 is AppKitPressRecognizer }
        })
        XCTAssertFalse(view.gestureRecognizers.contains { $0 is AppKitTapRecognizer }, "no tap comes of it")
        let press = try XCTUnwrap(view.gestureRecognizers.compactMap { $0 as? AppKitPressRecognizer }.first)
        let element = try XCTUnwrap(host.runtime.tree.root?.first(type: .rectangle))

        func mouse(_ type: NSEvent.EventType) throws {
            let point = view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
            let event = try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: 0,
                windowNumber: view.window?.windowNumber ?? 0, context: nil, eventNumber: 0, clickCount: 1,
                pressure: 1))
            type == .leftMouseDown ? press.mouseDown(with: event) : press.mouseUp(with: event)
            host.runtime.displayCycle.frame(now: host.runtime.clock.now())
        }

        try mouse(.leftMouseDown)
        XCTAssertEqual(element.drawingTransform.translationX, 12, "drawn as its effect says")

        try mouse(.leftMouseUp)
        XCTAssertEqual(element.drawingTransform.translationX, 0, "and as its layout has it once the press lifts")
    }

    /// A pan asked of one pointer is recognized and reaches its handler. A
    /// pan asked of two leaves the view no pan recognizer: AppKit recognizes a
    /// one-pointer drag only, so it cannot honor that count.
    @MainActor
    func testOnlyAOnePointerPanIsRecognized() throws {
        let totals = Received<Double>()
        let host = AppKitRuntime.running {
            VStack {
                Rectangle()
                    .fill(.red)
                    .onPanUpdated(touchCount: 1) { totals.values.append($0.total.x) }
                Rectangle()
                    .fill(.blue)
                    .onPanUpdated(touchCount: 2) { totals.values.append($0.total.x) }
            }
        }
        defer { host.finish() }
        let boxes = host.nativeViews(AppKitShapeView.self)
        XCTAssertEqual(boxes.count, 2)
        guard boxes.count == 2 else { return }
        let onePointer = boxes[0].gestureRecognizers.compactMap { $0 as? AppKitPanRecognizer }
        let twoPointers = boxes[1].gestureRecognizers.compactMap { $0 as? AppKitPanRecognizer }

        XCTAssertEqual(onePointer.count, 1)
        XCTAssertTrue(twoPointers.isEmpty)

        // A pan is told from its beginning, as AppKit's recognizer tells it: a step of none says nothing.
        onePointer.first?.dragged(.began, x: 0, y: 0, from: Point(x: 10, y: 10))
        onePointer.first?.dragged(.changed, x: 8, y: 5, from: Point(x: 10, y: 10))

        XCTAssertEqual(totals.values, [0, 8])
    }

    /// ⌥ AND A DRAG ARE TWO FINGERS: a layout two fingers move wears a recognizer of a press with ⌥ - and a press
    /// without it, it leaves - whose press and its mirror about the middle spread the magnification as the press goes
    /// twice as far from it.
    @MainActor
    func testAnOptionDragIsTwoFingers() throws {
        let zoom = State(wrappedValue: 1.0)
        let host = AppKitRuntime.running {
            PlacementLayout([0, 1], parameters: zoom.projectedValue) { Text("\($0)") } placements: { _, at in
                [Placement(Rect(x: 0, y: 0, width: 10 * at, height: 10)), Placement(Rect(x: 20, y: 0, width: 10, height: 10))]
            }
            .interaction(
                .value(zoom.projectedValue, gesture: .magnification).range(1...3).snaps([2])
                    .release(.projected(.eased(.milliseconds(400)))))
        }
        defer { host.finish() }
        let mirrored = try XCTUnwrap(
            host.nativeViews(AppKitZStackView.self).lazy
                .compactMap { $0.gestureRecognizers.compactMap { $0 as? AppKitMirroredRecognizer }.first }.first)

        XCTAssertTrue(AppKitMirroredRecognizer.takes([.option]))
        XCTAssertFalse(AppKitMirroredRecognizer.takes([]), "a press without ⌥ is the hand's")

        let middle = Point(x: 150, y: 100)
        mirrored.mirrored(.began, at: Point(x: 200, y: 100), middle: middle)
        mirrored.mirrored(.changed, at: Point(x: 250, y: 100), middle: middle)
        for _ in 0..<150 {
            guard zoom.wrappedValue != 2 else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.displayCycle.frame(now: host.runtime.clock.now())
            host.runtime.pump.turn()
        }

        XCTAssertEqual(zoom.wrappedValue, 2, "twice as far from the middle: twice as large")
    }

    /// A view that answers a tap takes the first click into an inactive window,
    /// as a native control does - so a row opens wherever it is clicked, not only
    /// on its text. A view that answers nothing leaves that click to activate
    /// the window.
    @MainActor
    func testAViewThatAnswersATapTakesTheFirstClick() throws {
        let host = AppKitRuntime.running {
            VStack {
                HStack { Text("Fundamentals") }.onTapped {}
                HStack { Text("Plain") }
            }
        }
        defer { host.finish() }
        let stacks = host.nativeViews(AppKitStackView.self)
        XCTAssertEqual(stacks.count, 3)

        XCTAssertTrue(stacks[1].acceptsFirstMouse(for: nil), "the row that answers a tap")
        XCTAssertFalse(stacks[2].acceptsFirstMouse(for: nil), "the row that answers nothing")
        XCTAssertFalse(stacks[0].acceptsFirstMouse(for: nil), "the stack around them")
    }

    /// THE POINTER'S DRAG BEGINS WHERE THE VIEW'S HAND TAKES ITS FIRST MOVE, THE INNERMOST FIRST: a card taken up
    /// and down leaves a move across to the layout it stands in, whose own drag waits for the card's to fail -
    /// AppKit begins no second drag beside one it began.
    @MainActor
    func testAHandsDragBeginsByItsFirstMoveTheInnermostFirst() throws {
        let turn = State(wrappedValue: 0.0)
        let host = AppKitRuntime.running {
            VStack {
                PlacementLayout([0, 1], parameters: turn.projectedValue) { _ in
                    Rectangle()
                        .fill(.red)
                        .interaction(.drag(.vertical, begins: .directional))
                } placements: { _, at in
                    (0..<2).map { Placement(Rect(x: (Double($0) - at) * 120, y: 0, width: 100, height: 40)) }
                }
                .interaction(.value(turn.projectedValue, gesture: .translation(.horizontal, unit: .points(120))).range(0...1))
                .height(60)
            }
        }
        defer { host.finish() }
        let root = try XCTUnwrap(host.runtime.tree.root)
        let layout = try XCTUnwrap((root.first(type: .placementLayout)?.native as? AppKitElement)?.handReader)
        let card = try XCTUnwrap((root.first(type: .rectangle)?.native as? AppKitElement)?.handReader)
        for reader in [card, layout] { reader.dragging.pressed(at: Point(x: 10, y: 10)) }

        XCTAssertFalse(card.begins(first: Point(x: 30, y: 2)), "across: not the card's")
        XCTAssertTrue(layout.begins(first: Point(x: 30, y: 2)), "the way the layout's value goes")
        XCTAssertTrue(card.begins(first: Point(x: 2, y: 30)), "up and down: the card's own drag")
        XCTAssertFalse(layout.begins(first: Point(x: 2, y: 30)), "which the layout leaves")

        XCTAssertTrue(layout.dragging.shouldRequireFailure(of: card.dragging), "the layout waits for its view")
        XCTAssertFalse(card.dragging.shouldRequireFailure(of: layout.dragging))
        XCTAssertTrue(layout.dragging.delegate === layout.dragging, "asked by AppKit before it begins")
    }
}

#endif
