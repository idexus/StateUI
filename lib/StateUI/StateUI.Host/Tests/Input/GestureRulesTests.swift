// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What a view listens for of the user's input, and a pinch's steps, the same on every host.
@MainActor
final class GestureRulesTests: XCTestCase {
    /// A view listens for what its handlers and channels ask: taps for a tap handler, a press dragged for a pan's
    /// channel - one pointer's alone - the pointer, a pinch and a long press for theirs, nothing for none; a long press waits
    /// the time it says, or the platform's own.
    func testAViewListensForWhatItsHandlersAsk() throws {
        let runtime = HostRuntime.still()
        func view(_ id: String, _ properties: [PropertyKey: MemberValue], _ events: [EventKey: Int32]) -> HostPatch {
            var view = HostPatch(id: .named(id), type: .stack)
            view.properties = properties
            view.events = .replace(events)
            return view
        }
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([
            view("tapped", [:], [.tapped: 1, .pinchUpdated: 2]),
            view("panned", [:], [.panUpdated: 6, .pointerMoved: 3]),
            view("twoFingers", [.panTouchCount: .number(2)], [.panUpdated: 7]),
            view("deaf", [:], [:]),
            view("held", [.longPressDuration: .number(800)], [.longPressed: 4]),
            view("heldUnsaid", [:], [.longPressed: 5]),
        ])
        runtime.tree.apply(root, complete: true)
        func hearing(_ id: String) throws -> Hearing { try XCTUnwrap(runtime.tree.root?.first(id: .named(id))).hearing }

        XCTAssertEqual(try hearing("tapped"), [.taps, .pinches])
        XCTAssertEqual(try hearing("panned"), [.drags, .pointer])
        XCTAssertEqual(try hearing("twoFingers"), [], "a pan of more than one pointer is not recognized")
        XCTAssertEqual(try hearing("deaf"), [])
        XCTAssertEqual(try hearing("held"), [.longPresses])
        XCTAssertEqual(try XCTUnwrap(runtime.tree.root?.first(id: .named("held"))).longPressDuration, 800)
        XCTAssertNil(try XCTUnwrap(runtime.tree.root?.first(id: .named("heldUnsaid"))).longPressDuration,
                     "the platform's own time")
    }

    /// Each step of a pinch is its scale since the last, 1 as it begins and ends; where it stands is a share of the
    /// view, its middle where the toolkit says no point.
    func testAPinchSaysEachStepsScaleSinceTheLast() {
        var pinch = PinchSteps()
        XCTAssertEqual(pinch.step(.began, scale: 1), 1)
        XCTAssertEqual(pinch.step(.changed, scale: 2), 2)
        XCTAssertEqual(pinch.step(.changed, scale: 3), 1.5)
        XCTAssertEqual(pinch.step(.ended, scale: 3), 1)
        XCTAssertEqual(PinchSteps.share(of: Point(x: 50, y: 10), width: 100, height: 40), Point(x: 0.5, y: 0.25))
        XCTAssertEqual(PinchSteps.share(of: nil, width: 100, height: 40), Point(x: 0.5, y: 0.5))
    }

    /// A LONG PRESS WAITING AS ITS VIEW GOES OUT OF SIGHT IS NONE, whatever its toolkit tells; one in sight again is heard.
    func testALongPressOfAViewOutOfSightIsNone() throws {
        let visible = State(wrappedValue: true)
        var heard = 0
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Text("Draft").isVisible(visible.wrappedValue).onLongPressed { heard += 1 }.id("draft")
            }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let draft = try XCTUnwrap(runtime.tree.root?.first(id: .named("draft")))
        func hold() {
            draft.hear(.longPress, in: runtime)
            for _ in 0..<3 { runtime.pump.turn() }
        }
        visible.wrappedValue = false
        for _ in 0..<5 { runtime.pump.turn() }
        XCTAssertFalse(draft.standsInSight)
        hold()
        XCTAssertEqual(heard, 0, "a hidden view heard a long press")
        visible.wrappedValue = true
        for _ in 0..<5 { runtime.pump.turn() }
        hold()
        XCTAssertEqual(heard, 1)
    }

    /// A LAYER OF ITS OWN HEARS ITS LONG PRESSES, whatever the view that declared it is: a sheet over a view ignoring input, an
    /// overlay of a hidden one.
    func testASeparateLayerHearsItsOwnLongPress() throws {
        for sheet in [true, false] {
            let presented = State(wrappedValue: true)
            var heard = 0
            Renderer.shared.setApplication(OneWindowApplication {
                if sheet {
                    Text("Behind").ignoresInput(true)
                        .sheet(isPresented: presented.projectedValue) {
                            Text("Open").onLongPressed { heard += 1 }.id("open")
                        }
                } else {
                    VStack {
                        Text("Declarer").isVisible(false)
                            .overlays {
                                Text("Open").onLongPressed { heard += 1 }.id("open")
                            }
                        Text("Page")
                    }
                }
            })
            let runtime = HostRuntime.still()
            runtime.connectWindow()
            runtime.pump.turn()
            let window = try XCTUnwrap(runtime.tree.root?.first(type: .window))
            let shown = ShownWindow()
            _ = shown.show(window, in: runtime.sessionPhases)
            let layer = try XCTUnwrap(
                sheet ? shown.sheets.last : shown.overlays.last)
            let open = try XCTUnwrap(layer.first(id: .named("open")))

            open.hear(.longPress, in: runtime)
            for _ in 0..<3 { runtime.pump.turn() }
            XCTAssertEqual(heard, 1,
                           "a separate layer lost its long press, sheet \(sheet)")
        }
    }

    /// A popover of a view ignoring input hears its long presses too, and none once the view is taken out of sight with it.
    func testAPopoverHearsItsOwnLongPress() throws {
        let shown = State(wrappedValue: true)
        var heard = 0
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Text("Behind").ignoresInput(true).popover(isPresented: State(wrappedValue: true).projectedValue) {
                    Text("Open").onLongPressed { heard += 1 }.id("open")
                }
            }.isVisible(shown.wrappedValue)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        for _ in 0..<5 { runtime.pump.turn() }
        let open = try XCTUnwrap(runtime.tree.root?.first(id: .named("open")))
        open.hear(.longPress, in: runtime)
        for _ in 0..<3 { runtime.pump.turn() }
        XCTAssertEqual(heard, 1)
        shown.wrappedValue = false
        for _ in 0..<5 { runtime.pump.turn() }
        open.hear(.longPress, in: runtime)
        for _ in 0..<3 { runtime.pump.turn() }
        XCTAssertEqual(heard, 1, "its presenter is out of sight")
    }
}
