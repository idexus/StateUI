// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The hand over a layout as the browser gives it: whose a touch is, the layout's or the page's own pan.
@MainActor
final class WebHandTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A TOUCH THE LAYOUT TOOK IS KEPT FROM THE PAGE: its first move along the layout's axis makes it the layout's,
    /// and the browser's own pan never takes it after - a slant on the way included; a touch whose first move runs
    /// across stays the page's.
    func testATouchTheLayoutTookIsKeptFromThePage() throws {
        let turn = State(wrappedValue: 0.0)
        let host = WebRuntime.running {
            Layout([0, 1, 2], parameters: turn.projectedValue) { Text("\($0)") } placements: { context, phase in
                (0..<3).map { Placement(Rect(x: (Double($0) - phase) * 100, y: 0, width: 100, height: context.bounds.height)) }
            }
            .interaction(
                .value(turn.projectedValue, gesture: .translation(.horizontal, unit: .frontItem))
                    .reversed(true).range(0...2).snaps(.every(1)))
            .width(300)
            .height(200)
        }
        let layout = "[...document.querySelectorAll('*')].find(n => n.style.touchAction === 'pan-y')"
        host.settle { (try? WebBrowser.truth("!!\(layout)", on: 0)) == true }

        XCTAssertTrue(try kept(layout, firstMove: (-20, 6), then: (-30, 25)), "along, then slanting: the layout's")
        XCTAssertFalse(try kept(layout, firstMove: (4, 20), then: (6, 40)), "across: the page's")
    }

    /// A VIEW'S OWN DRAG KEEPS ITS WAY FROM THE PAGE, said before any move: a card dragged up and down in a run turned
    /// across leaves the page its pan across, the run its pan up and down, and a view dragged every way leaves none -
    /// Safari pans a touch the page may pan before the view's hand takes it.
    func testAViewsOwnDragKeepsItsWayFromThePage() throws {
        let turn = State(wrappedValue: 0.0)
        let host = WebRuntime.running {
            VStack {
                Layout([0, 1, 2], parameters: turn.projectedValue) {
                    Text("\($0)").interaction(.drag(.vertical, begins: .directional))
                } placements: { context, phase in
                    (0..<3).map {
                        Placement(Rect(x: (Double($0) - phase) * 100, y: 0, width: 100, height: context.bounds.height))
                    }
                }
                .interaction(.value(turn.projectedValue, gesture: .translation(.horizontal, unit: .frontItem)).range(0...2))
                .width(300)
                .height(200)

                Text("Free").interaction(.drag(.all))
            }
        }
        let touches = """
            [...document.querySelectorAll('*')].filter(n => n.style.touchAction)
              .map(n => n.textContent.trim() + ' ' + n.style.touchAction).join(', ')
            """
        host.settle { (try? WebBrowser.evaluate(touches, on: 0))?.contains("Free") == true }

        XCTAssertEqual(try WebBrowser.evaluate(touches, on: 0), "012 pan-y, 0 pan-x, 1 pan-x, 2 pan-x, Free none")
    }

    /// A CARD WHOSE TOUCH THE RUN TOOK IS TAKEN AGAIN BY THE NEXT ONE: a finger pressed on a card and moved across
    /// turns the run, which takes the pointer from the card - the card hears its lift no more, as the browser hands it
    /// to the run; the card's hand ends as the pointer goes, so a later finger pushing it up takes it.
    func testACardWhoseTouchTheRunTookIsTakenAgainByTheNextOne() throws {
        let turn = State(wrappedValue: 0.0)
        let host = WebRuntime.running {
            Layout([0, 1, 2], parameters: turn.projectedValue) { number in
                Rectangle().fill(.red).interaction(.drag(.vertical, begins: .directional))
                    .accessibilityIdentifier("card\(number)")
            } placements: { context, phase in
                (0..<3).map {
                    Placement(Rect(x: (Double($0) - phase) * 100, y: 0, width: 100, height: context.bounds.height))
                }
            }
            .interaction(.value(turn.projectedValue, gesture: .translation(.horizontal, unit: .frontItem)).range(0...2))
            .width(300)
            .height(200)
        }
        defer { host.finish() }
        let card = "document.querySelector('[data-identifier=card0]')"
        host.settle { (try? WebBrowser.truth("!!\(card) && \(card).getBoundingClientRect().width > 0", on: 0)) == true }
        func touch(_ id: Int, by moves: [(Double, Double)], liftOn lifted: String) throws {
            try WebBrowser.run("""
                const card = \(card), box = card.getBoundingClientRect();
                const at = (x, y) => ({ pointerId: \(id), pointerType: 'touch', isPrimary: true, button: 0,
                  clientX: box.left + 50 + x, clientY: box.top + 100 + y, bubbles: true, cancelable: true });
                card.dispatchEvent(new PointerEvent('pointerdown', at(0, 0)));
                \(moves.map { "card.dispatchEvent(new PointerEvent('pointermove', at(\($0.0), \($0.1))));" }.joined())
                \(lifted)
                """)
            for _ in 0..<3 { host.step() }
        }
        func rectangle(in element: MountedElement?) -> MountedElement? {
            guard let element else { return nil }
            return element.type == .rectangle ? element : element.children.lazy.compactMap { rectangle(in: $0) }.first
        }
        let first = try XCTUnwrap(rectangle(in: host.runtime.tree.root))

        // Across: the run's - the browser hands the pointer to it, and the card hears it go, not lift.
        try touch(5, by: [(-12, 1), (-30, 2)], liftOn: """
            card.dispatchEvent(new PointerEvent('lostpointercapture', at(-30, 2)));
            card.parentElement.dispatchEvent(new PointerEvent('pointerup', at(-30, 2)));
            """)
        XCTAssertFalse(first.holdsView, "the run's, not the card's")

        // Up, a finger of its own: the card's.
        try touch(6, by: [(1, -12), (2, -40)], liftOn: "")
        XCTAssertTrue(first.holdsView, "the card taken again by a later finger")
    }

    /// A TRACKPAD OVER A CARD CARRIES IT AS FINGERS DO: the browser tells two fingers as a wheel, and a card whose own
    /// drag goes up and down follows its steps up from where the pointer stands, the page scrolling nothing.
    func testATrackpadsWheelOverACardCarriesIt() throws {
        let host = WebRuntime.running {
            VStack {
                Rectangle().fill(.red).width(120).height(80).interaction(.drag(.vertical, begins: .directional))
                    .accessibilityIdentifier("card")
            }
        }
        defer { host.finish() }
        let card = "document.querySelector('[data-identifier=card]')"
        host.settle { (try? WebBrowser.truth("!!\(card) && \(card).getBoundingClientRect().height > 0", on: 0)) == true }
        func rectangle(in element: MountedElement?) -> MountedElement? {
            guard let element else { return nil }
            return element.type == .rectangle ? element : element.children.lazy.compactMap { rectangle(in: $0) }.first
        }
        let view = try XCTUnwrap(rectangle(in: host.runtime.tree.root))

        let kept = try WebBrowser.evaluate("""
            (() => {
              const node = \(card), box = node.getBoundingClientRect();
              return [0, 1, 2, 3].map(() => {
                const step = new WheelEvent('wheel', { deltaY: 12, deltaMode: 0, clientX: box.left + 60,
                  clientY: box.top + 40, bubbles: true, cancelable: true });
                node.dispatchEvent(step);
                return step.defaultPrevented;
              }).join(' ');
            })()
            """, on: 0)
        host.step()

        XCTAssertEqual(kept, "true true true true", "kept from the page's scroll")
        XCTAssertEqual(view.drawingTransform.translationY, -48, accuracy: 0.5, "up with the fingers")
    }

    /// A HAND THE LAYOUT TOOK, OR MAY STILL TAKE, STARTS NO DRAG OF THE BROWSER'S OWN: a picture under it would be
    /// dragged away by the browser past a few points - Chrome's own threshold, under the hand's drag distance - the
    /// pointer taken away from the layout, its lift never told; a hand the layout let go by leaves the browser's drag
    /// be.
    func testAHandTheLayoutTookStartsNoDragOfTheBrowsersOwn() throws {
        let turn = State(wrappedValue: 0.0)
        let host = WebRuntime.running {
            Layout([0, 1, 2], parameters: turn.projectedValue) {
                Text("\($0)").interaction(.drag(.all, begins: .longPress))
            } placements: { context, phase in
                (0..<3).map { Placement(Rect(x: (Double($0) - phase) * 100, y: 0, width: 100, height: context.bounds.height)) }
            }
            .interaction(
                .value(turn.projectedValue, gesture: .translation(.horizontal, unit: .frontItem))
                    .reversed(true).range(0...2).snaps(.every(1)))
            .width(300)
            .height(200)
        }
        let layout = "[...document.querySelectorAll('*')].find(n => n.style.touchAction === 'pan-y')"
        host.settle { (try? WebBrowser.truth("!!\(layout)", on: 0)) == true }

        func dragStarted(after moves: [(Double, Double)]) throws -> Bool {
            try WebBrowser.truth("""
                (() => {
                  const node = \(layout), box = node.getBoundingClientRect();
                  const at = (x, y) => ({ pointerId: 7, pointerType: 'mouse', button: 0, isPrimary: true,
                    clientX: box.left + 150 + x, clientY: box.top + 100 + y, bubbles: true, cancelable: true });
                  node.dispatchEvent(new PointerEvent('pointerdown', at(0, 0)));
                  \(moves.map { "node.dispatchEvent(new PointerEvent('pointermove', at(\($0.0), \($0.1))));" }.joined())
                  const drag = new Event('dragstart', { bubbles: true, cancelable: true });
                  node.firstElementChild.dispatchEvent(drag);
                  node.dispatchEvent(new PointerEvent('pointerup', at(0, 0)));
                  return !drag.defaultPrevented;
                })()
                """, on: 0)
        }

        XCTAssertFalse(try dragStarted(after: [(-20, 2)]), "the run's hand")
        XCTAssertFalse(try dragStarted(after: [(-3, 0)]), "a hand the layout may still take")
        XCTAssertTrue(try dragStarted(after: [(2, 20)]), "a hand across the layout, left to the page")
    }

    /// A VIEW THE HAND TAKES IS FOLLOWED WHEREVER THE POINTER GOES: a mouse pressed on a view saying its own drag and
    /// moved off it in one step - further than the view is wide, before it can follow - is the view's all the same;
    /// the page hands a mouse's moves to what stands under it, and the view is under it no more.
    func testAViewsOwnDragFollowsAMouseThatLeavesItInOneStep() throws {
        let host = WebRuntime.running {
            Rectangle()
                .fill(.blue)
                .width(20)
                .height(20)
                .interaction(.drag(.all))
                .id("chip")
                .alignment(horizontal: .start, vertical: .top)
        }
        let chip = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("chip")))
        let view = try XCTUnwrap((chip.native as? WebElement)?.view)
        host.settle { (try? WebBrowser.number("e.getBoundingClientRect().width", on: view.node)) == 20 }
        let (driver, box) = (WebDriver(), try WebDriver().box(of: view.node))

        driver.mouse("mousePressed", at: Point(x: 10, y: 10), in: box)
        driver.mouse("mouseMoved", at: Point(x: 70, y: 10), in: box, held: true)
        host.settle { chip.holdsView }

        XCTAssertTrue(chip.holdsView, "the view is the hand's, sixty points from where it stood")
        driver.mouse("mouseReleased", at: Point(x: 70, y: 10), in: box)
        host.settle { !chip.holdsView }
        driver.park()
    }

    /// A LAYOUT'S ITEM THE HAND HOLDS STANDS STILL IN THE PAGE AS THE ITEMS REORDER: moved to the front of its layout
    /// while held - a home screen's icon moved back over the ones before it - it keeps its place in the document and
    /// the others go around it; a browser lets the pointer go from an element the page moves, and the icon would stop
    /// following the hand.
    func testALayoutsItemTheHandHoldsStaysInThePageAsTheItemsReorder() throws {
        let order = State(wrappedValue: ["a", "b", "c"])
        let host = WebRuntime.running {
            Layout(order.wrappedValue, id: \.self) { name in
                Rectangle().fill(.blue).width(20).height(20).interaction(.drag(.all)).id(name)
            } placements: { _ in
                (0..<3).map { Placement(Rect(x: Double($0) * 40, y: 0, width: 20, height: 20)) }
            }
            .width(140).height(40)
            .alignment(horizontal: .start, vertical: .top)
        }
        let held = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("c")))
        let view = try XCTUnwrap((held.native as? WebElement)?.view)
        host.settle { (try? WebBrowser.number("e.getBoundingClientRect().width", on: view.node)) == 20 }
        let (driver, box) = (WebDriver(), try WebDriver().box(of: view.node))
        driver.mouse("mousePressed", at: Point(x: 10, y: 10), in: box)
        driver.mouse("mouseMoved", at: Point(x: 30, y: 10), in: box, held: true)
        host.settle { held.holdsView }

        try WebBrowser.run("""
            (() => { window.heldMoved = false; const held = e;
              window.watching = new MutationObserver((records) => { for (const r of records)
                for (const n of r.removedNodes) if (n === held || n.contains?.(held)) window.heldMoved = true; });
              window.watching.observe(document.body, { childList: true, subtree: true }); })()
            """, on: view.node)
        order.wrappedValue = ["c", "a", "b"]
        // First in the layout's children: the held view, or the holder standing for it there.
        let first = "(() => { let at = e; while (at.parentElement && at.parentElement.children.length < 3) "
            + "at = at.parentElement; return [...at.parentElement.children].indexOf(at) === 0; })()"
        host.settle { (try? WebBrowser.truth(first, on: view.node)) == true }

        XCTAssertTrue(try WebBrowser.truth(first, on: view.node), "the held view stands first")
        XCTAssertFalse(try WebBrowser.truth("window.heldMoved", on: view.node), "the held view left the page as it moved")
        XCTAssertTrue(held.holdsView, "the hand still holds the view")
        try WebBrowser.run("window.watching.disconnect()", on: view.node)
        driver.mouse("mouseReleased", at: Point(x: 30, y: 10), in: box)
        host.settle { !held.holdsView }
        driver.park()
    }

    /// A LAYOUT'S VIEW THE HAND SWEPT OPENS NOTHING: a mouse double-clicking a view opens its item once; pressed on it,
    /// dragged across so the view goes along under it and let go over it, the press is the hand's, and the click the
    /// browser makes after it opens nothing.
    func testALayoutsViewTheHandSweptOpensNothing() throws {
        var opened: [Int] = []
        let phase = State(wrappedValue: 0.0)
        let host = WebRuntime.running {
            Layout([0, 1, 2], parameters: phase.projectedValue) { _ in Rectangle().fill(.red) } placements: { _, at in
                (0..<3).map { Placement(Rect(x: (Double($0) - at) * 100 + 40, y: 0, width: 60, height: 40)) }
            }
            .interaction(
                .value(phase.projectedValue, gesture: .translation(.horizontal, unit: .points(100))).reversed(true)
                    .range(0...2).snaps(.every(1)))
            .onItemActivated { opened.append($0) }
            .width(300).height(40)
            .id("layout")
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        let layout = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("layout")))
        let view = try XCTUnwrap((layout.native as? WebElement)?.view)
        let first = "document.querySelector('[data-taps]').getBoundingClientRect().x"
        host.settle { (try? WebBrowser.number("e.getBoundingClientRect().width", on: view.node)) == 300 }
        let (driver, box) = (WebDriver(), try WebDriver().box(of: view.node))
        let stood = try XCTUnwrap(WebBrowser.number(first, on: 0))

        driver.mouse("mousePressed", at: Point(x: 70, y: 20), in: box)
        driver.mouse("mouseReleased", at: Point(x: 70, y: 20), in: box)
        driver.mouse("mousePressed", at: Point(x: 70, y: 20), in: box, count: 2)
        driver.mouse("mouseReleased", at: Point(x: 70, y: 20), in: box, count: 2)
        host.settle { !opened.isEmpty }
        XCTAssertEqual(opened, [0], "a double-click opens the item once")

        driver.park()
        driver.mouse("mousePressed", at: Point(x: 70, y: 20), in: box)
        for step in 1...5 {
            driver.mouse("mouseMoved", at: Point(x: 70 - Double(step) * 10, y: 20), in: box, held: true)
        }
        host.settle { (try? WebBrowser.number(first, on: 0)).map { $0 < stood - 30 } == true }
        XCTAssertLessThan(try XCTUnwrap(WebBrowser.number(first, on: 0)), stood - 30, "the view went along under the hand")
        driver.mouse("mouseReleased", at: Point(x: 20, y: 20), in: box)
        for _ in 0..<10 { host.step() }
        XCTAssertEqual(opened, [0], "let go over the view the hand swept: nothing more opens")
        driver.park()
    }

    /// ⌥/ALT AND A DRAG ARE TWO FINGERS: a mouse pressed with Alt and dragged twice as far from the layout's middle
    /// spreads its magnification twice as large - the press and its mirror about the middle.
    func testAnAltDragIsTwoFingers() throws {
        let zoom = State(wrappedValue: 1.0)
        let host = WebRuntime.running {
            Layout([0, 1, 2], parameters: zoom.projectedValue) { Text("\($0)") } placements: { context, at in
                (0..<3).map { Placement(Rect(x: Double($0) * 100, y: 0, width: 100 * at, height: context.bounds.height)) }
            }
            .interaction(
                .value(zoom.projectedValue, gesture: .magnification).range(1...3).snaps([2])
                    .release(.projected(.eased(.milliseconds(400)))))
            .width(300)
            .height(200)
        }
        let layout = "[...document.querySelectorAll('*')].find(n => n.style.touchAction === 'none')"
        host.settle { (try? WebBrowser.truth("!!\(layout)", on: 0)) == true }

        _ = try WebBrowser.truth("""
            (() => {
              const node = \(layout), box = node.getBoundingClientRect();
              const at = (x) => ({ pointerId: 9, pointerType: 'mouse', button: 0, isPrimary: true, altKey: true,
                clientX: box.left + 150 + x, clientY: box.top + 100, bubbles: true, cancelable: true });
              node.dispatchEvent(new PointerEvent('pointerdown', at(50)));
              node.dispatchEvent(new PointerEvent('pointermove', at(100)));
              return true;
            })()
            """, on: 0)
        host.settle { zoom.wrappedValue == 2 }

        XCTAssertEqual(zoom.wrappedValue, 2, "twice as far from the middle: twice as large")
    }

    /// A FINGER HELD STILL ASKS FOR A VIEW'S MENU, ONE DRAGGED SLOWLY ASKS FOR NONE: how far it went is measured from
    /// where it pressed, so steps each too short to count add up to a drag - on a view that takes the touch from the
    /// page, which pans it, and calls the press off, no more.
    func testAFingerDraggedSlowlyAsksForNoMenu() throws {
        let host = WebRuntime.running {
            Rectangle()
                .fill(.blue)
                .width(200)
                .height(200)
                .onPanUpdated { _ in }
                .contextMenu { Button("Copy") }
                .id("shape")
        }
        let shape = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("shape"))?.native as? WebElement)?.view)
        host.settle { (try? WebBrowser.number("e.getBoundingClientRect().width", on: shape.node)) == 200 }
        let open = "[...document.querySelectorAll('.stateui-menu')].some((m) => m.matches(':popover-open'))"
        let rang = "window.heldAsLong === true"

        // The press and the finger's moves are one task of the page's, which no timer rings inside - however slow the
        // machine. Read once a timer as long as the long press, set by the same press after the page's own, has rung: the
        // hold has rung by then, or the drag called it off - however late the page's timers run.
        func asksForTheMenu(steps: Int, of step: Double) throws -> Bool {
            try WebBrowser.run("""
                window.heldAsLong = false;
                e.addEventListener("pointerdown", () => setTimeout(() => { window.heldAsLong = true; }, \(HandReading.longPress)),
                  { once: true });
                const box = e.getBoundingClientRect();
                const finger = (type, x) => e.dispatchEvent(new PointerEvent(type, { pointerId: 7, pointerType: "touch",
                  isPrimary: true, clientX: box.left + 40 + x, clientY: box.top + 100, bubbles: true, cancelable: true }));
                finger("pointerdown", 0);
                for (let each = 1; each <= \(steps); each++) finger("pointermove", \(step) * each);
                """, on: shape.node)
            host.settle { (try? WebBrowser.truth(rang, on: 0)) == true }
            XCTAssertTrue(try WebBrowser.truth(rang, on: 0), "the press reached the shape")
            let asked = try WebBrowser.truth(open, on: 0)
            try WebBrowser.run("""
                e.dispatchEvent(new PointerEvent("pointerup", { pointerId: 7, pointerType: "touch", isPrimary: true,
                  bubbles: true }));
                document.querySelectorAll('.stateui-menu').forEach((m) => m.hidePopover?.());
                """, on: shape.node)
            return asked
        }

        XCTAssertTrue(try asksForTheMenu(steps: 0, of: 0), "a finger held still")
        XCTAssertFalse(try asksForTheMenu(steps: 10, of: 3), "a finger dragged 30 points, 3 a step")
        host.finish()
    }

    /// Whether the page's pan was kept from a touch pressed on `layout`, moved by `firstMove` and then `then`: the
    /// touch's moves after its first, as the browser would pan them.
    private func kept(_ layout: String, firstMove: (Double, Double), then: (Double, Double)) throws -> Bool {
        func pointer(_ type: String, _ x: Double, _ y: Double) -> String {
            "node.dispatchEvent(new PointerEvent('\(type)', { pointerId: 7, pointerType: 'touch', isPrimary: true, "
                + "clientX: box.left + 150 + \(x), clientY: box.top + 100 + \(y), bubbles: true, cancelable: true }))"
        }
        let touchMove = "(() => { const touch = new Event('touchmove', { bubbles: true, cancelable: true }); "
            + "node.dispatchEvent(touch); return touch.defaultPrevented; })()"
        return try WebBrowser.truth("""
            (() => {
              const node = \(layout), box = node.getBoundingClientRect();
              \(pointer("pointerdown", 0, 0));
              \(pointer("pointermove", firstMove.0, firstMove.1));
              const first = \(touchMove);
              \(pointer("pointermove", then.0, then.1));
              const second = \(touchMove);
              \(pointer("pointerup", then.0, then.1));
              return first && second;
            })()
            """, on: 0)
    }
}
