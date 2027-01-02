// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The pointer as the browser gives it: a mouse comes over a view and leaves it; a finger's touch, which the browser
/// tells as a pointer coming over the view, hovers over nothing; a press is a tap only while it stays within its reach.
@MainActor
final class WebPointerTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testAFingerHoversOverNothing() throws {
        WebRuntime.shared?.finish()
        var heard: [String] = []
        let host = WebRuntime.running {
            Text("Over")
                .onPointerEntered { heard.append("entered") }
                .onPointerExited { heard.append("exited") }
                .onPointerPressed { _ in heard.append("pressed") }
        }
        host.step()
        let view = try XCTUnwrap(host.views(WebTextView.self).first)

        for (type, pointer) in [("pointerenter", "touch"), ("pointerdown", "touch"), ("pointerleave", "touch"),
                                ("pointerenter", "mouse"), ("pointerleave", "mouse")] {
            try WebBrowser.run("e.dispatchEvent(new PointerEvent('\(type)', { pointerId: 3, pointerType: '\(pointer)', "
                + "isPrimary: true }))", on: view.node)
        }
        for _ in 0..<3 { host.step() }

        XCTAssertEqual(heard, ["pressed", "entered", "exited"], "the finger's press alone, then the mouse coming and going")
    }

    /// A press taps as a button does: let go over the view it taps, let go away it taps nothing, and one that comes
    /// back over the view before it lets go taps; the view is pressed while the press stands over it. The page's
    /// click of a press is no second tap; a click no pointer made - the keyboard's, a screen reader's - taps.
    func testAPressTapsAsAButtonDoes() throws {
        WebRuntime.shared?.finish()
        var taps = 0
        let host = WebRuntime.running {
            VStack {
                ZStack { Text("Row") }
                    .width(200).height(40)
                    .onTapped { taps += 1 }
                    .controlState(.pressed) { $0.background(.green) }
                    .id("row")
            }
            .alignment(horizontal: .start)
        }
        host.step()
        let row = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("row"))?.native as? WebElement)?.view)

        func press(_ path: [Double], _ pointer: String, click: Bool = true) throws {
            let moves = path.dropFirst().dropLast().map { "e.dispatchEvent(new PointerEvent('pointermove', at(\($0))));" }
            try WebBrowser.run("""
                const box = e.getBoundingClientRect();
                const at = (y) => ({ pointerId: 4, pointerType: '\(pointer)', isPrimary: true, button: 0,
                  clientX: box.left + 100, clientY: box.top + 20 + y, bubbles: true });
                e.dispatchEvent(new PointerEvent('pointerdown', at(\(path[0]))));
                \(moves.joined(separator: "\n"))
                e.dispatchEvent(new PointerEvent('pointerup', at(\(path[path.count - 1]))));
                \(click ? "e.dispatchEvent(new MouseEvent('click', { detail: 1, bubbles: true }))" : "")
                """, on: row.node)
            for _ in 0..<3 { host.step() }
        }
        let background = { try WebBrowser.evaluate("getComputedStyle(e).backgroundColor", on: row.node) }

        try press([0, 0], "touch")
        XCTAssertEqual(taps, 1, "let go over the view: one tap, the page's click no second")
        try press([0, 60, 60], "touch", click: false)
        XCTAssertEqual(taps, 1, "slid off the view and let go away: nothing")
        try press([0, 60, 5, 5], "touch")
        XCTAssertEqual(taps, 2, "back over the view before it lets go: a tap")
        try press([0, 25, 25], "mouse")
        XCTAssertEqual(taps, 2, "a mouse let go just past the edge: nothing")

        try WebBrowser.run("""
            const box = e.getBoundingClientRect();
            e.dispatchEvent(new PointerEvent('pointerdown', { pointerId: 6, pointerType: 'touch', isPrimary: true,
              clientX: box.left + 100, clientY: box.top + 20, bubbles: true }))
            """, on: row.node)
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(try background(), "rgb(0, 128, 0)", "pressed while the press stands over it")
        try WebBrowser.run("""
            const box = e.getBoundingClientRect();
            e.dispatchEvent(new PointerEvent('pointermove', { pointerId: 6, pointerType: 'touch', isPrimary: true,
              clientX: box.left + 100, clientY: box.top + 90, bubbles: true }))
            """, on: row.node)
        for _ in 0..<5 { host.step() }
        XCTAssertNotEqual(try background(), "rgb(0, 128, 0)", "out as it leaves")
        try WebBrowser.run("e.dispatchEvent(new PointerEvent('pointercancel', { pointerId: 6, pointerType: 'touch', bubbles: true }))", on: row.node)
        for _ in 0..<3 { host.step() }

        try WebBrowser.run("e.dispatchEvent(new MouseEvent('click', { detail: 0, bubbles: true }))", on: row.node)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(taps, 3, "a click no pointer made taps")
    }

    /// A SCROLL UNDER A PRESS TAKES IT: a row the finger pressed and the list scrolled under it taps nothing as the
    /// finger lets go over it, as iOS's WebKit tells the page no cancel of the press.
    func testAScrollUnderAPressTakesIt() throws {
        WebRuntime.shared?.finish()
        var taps = 0
        let host = WebRuntime.running {
            ScrollView {
                VStack {
                    ZStack { Text("Row") }
                        .width(200).height(40)
                        .onTapped { taps += 1 }
                        .id("row")
                    Spacer().height(2000)
                }
            }
        }
        host.step()
        let row = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("row"))?.native as? WebElement)?.view)

        try WebBrowser.run("""
            const box = e.getBoundingClientRect();
            const at = { pointerId: 8, pointerType: 'touch', isPrimary: true, button: 0,
              clientX: box.left + 100, clientY: box.top + 20, bubbles: true };
            e.dispatchEvent(new PointerEvent('pointerdown', at));
            // The finger goes up 50 points and the list with it: the row stays under the finger.
            const moved = { ...at, clientY: at.clientY - 50 };
            e.dispatchEvent(new PointerEvent('pointermove', moved));
            let scroller = e.parentElement;
            while (scroller && !(scroller.scrollHeight > scroller.clientHeight)) scroller = scroller.parentElement;
            scroller.scrollTop = 50;
            scroller.dispatchEvent(new Event('scroll'));
            e.dispatchEvent(new PointerEvent('pointerup', moved));
            """, on: row.node)
        for _ in 0..<3 { host.step() }

        XCTAssertEqual(taps, 0, "the list scrolled under the press: no tap")
        host.finish()
    }

    /// A list's item is tapped by the same press: let go away from it, nothing opens.
    func testAnItemIsTappedByThePress() throws {
        WebRuntime.shared?.finish()
        var opened: [String] = []
        let host = WebRuntime.running {
            ItemsView(["one", "two"]) { Text($0) }.onItemActivated { opened.append($0) }.height(200)
        }
        defer { host.finish() }
        let item = "document.querySelector('[role=listitem]')"
        host.settle { (try? WebBrowser.truth("!!\(item)", on: 0)) == true }

        func press(to down: Double, pointer: String = "touch", end: String = "pointerup") throws {
            try WebBrowser.run("""
                const cell = \(item), box = cell.getBoundingClientRect();
                const at = (y) => ({ pointerId: 5, pointerType: '\(pointer)', isPrimary: true,
                  clientX: box.left + 10, clientY: box.top + 5 + y, bubbles: true });
                cell.dispatchEvent(new PointerEvent('pointerdown', at(0)));
                cell.dispatchEvent(new PointerEvent('pointermove', at(\(down))));
                cell.dispatchEvent(new PointerEvent('\(end)', at(\(down))));
                cell.dispatchEvent(new MouseEvent('click', { detail: 1, bubbles: true }))
                """)
            for _ in 0..<3 { host.step() }
        }

        for pointer in ["touch", "mouse"] {
            opened = []
            try press(to: 300, pointer: pointer)
            XCTAssertEqual(opened, [], "let go away from the item: nothing opens")
            try press(to: 2, pointer: pointer, end: "pointercancel")
            XCTAssertEqual(opened, [], "a cancelled press cannot open the item")
            opened = []
            try press(to: 2, pointer: pointer)
            XCTAssertEqual(opened, ["one"], "let go over it: it opens, once")
        }
        try WebBrowser.run("\(item).click()", on: 0)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(opened, ["one", "one"], "a click without a pointer still opens the item")
    }

    /// A layout's view opens its item by the click its own press made: let go away from it or cancelled, the click
    /// the page counts after it opens nothing; let go over it, it opens - and the second click of a double-click no
    /// more.
    func testALayoutsViewOpensByTheClickItsPressMade() throws {
        WebRuntime.shared?.finish()
        var opened: [Int] = []
        let host = WebRuntime.running {
            Layout([0, 1]) { _ in Rectangle().fill(.red) } placements: { _ in
                (0..<2).map { Placement(Rect(x: Double($0) * 60, y: 0, width: 40, height: 40)) }
            }
            .onItemActivated { opened.append($0) }
            .width(120).height(40)
        }
        defer { host.finish() }
        let view = "document.querySelector('[data-taps]')"
        host.settle { (try? WebBrowser.truth("!!\(view)", on: 0)) == true }

        func press(to down: Double, pointer: String, end: String = "pointerup", clicks: Int = 1) throws {
            try WebBrowser.run("""
                const view = \(view), box = view.getBoundingClientRect();
                const at = (y) => ({ pointerId: 5, pointerType: '\(pointer)', isPrimary: true,
                  clientX: box.left + 10, clientY: box.top + 5 + y, bubbles: true });
                view.dispatchEvent(new PointerEvent('pointerdown', at(0)));
                view.dispatchEvent(new PointerEvent('pointermove', at(\(down))));
                view.dispatchEvent(new PointerEvent('\(end)', at(\(down))));
                view.dispatchEvent(new MouseEvent('click', { detail: \(clicks), bubbles: true }))
                """)
            for _ in 0..<3 { host.step() }
        }

        for pointer in ["touch", "mouse"] {
            opened = []
            try press(to: 300, pointer: pointer)
            XCTAssertEqual(opened, [], "let go away from the view: nothing opens")
            try press(to: 2, pointer: pointer, end: "pointercancel")
            XCTAssertEqual(opened, [], "a cancelled press opens nothing")
            try press(to: 2, pointer: pointer)
            XCTAssertEqual(opened, [0], "let go over it: it opens")
        }
        try press(to: 2, pointer: "mouse", clicks: 2)
        XCTAssertEqual(opened, [0], "the second click of a double-click opens it no more")
    }

    /// A view that stops hearing a press dragged gives the page its touch and its selection back: a pan of two
    /// fingers leaves one finger's to the page, which scrolls under it, and its words stand as a label's - which
    /// selects nothing where it does not say so.
    func testAViewThatStopsHearingADragGivesThePageItsTouchBack() throws {
        WebRuntime.shared?.finish()
        let fingers = State(wrappedValue: 1)
        let host = WebRuntime.running {
            VStack {
                Text("Row").width(200).height(40).onPanUpdated(touchCount: fingers.wrappedValue) { _ in }.id("row")
                Text("Plain").id("plain")
            }
        }
        host.step()
        func node(_ id: String) throws -> Int32 {
            try XCTUnwrap((host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view).node
        }
        func styled(_ id: String) throws -> String {
            try WebBrowser.evaluate("((s) => s.touchAction + '|' + s.userSelect)(getComputedStyle(e))", on: node(id)) ?? ""
        }
        XCTAssertEqual(try styled("plain"), "auto|none", "a label selects nothing it does not say")
        XCTAssertEqual(try styled("row"), "none|none", "a press dragged is the view's")

        fingers.wrappedValue = 2
        for _ in 0..<3 { host.step() }

        XCTAssertEqual(try styled("row"), "auto|none", "the touch the page's again, the words a label's")
        host.finish()
    }

    /// A CANVAS LEAVES A FINGER TO THE PAGE AS EVERY VIEW DOES: one that hears nothing, and one in a tile the hand
    /// moves across, keep no pan from the page's scroller; one hearing a press dragged takes it.
    func testACanvasLeavesTheFingerToThePage() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            VStack {
                Canvas { Draw.fillRectangle(x: 0, y: 0, width: 10, height: 10) }.width(80).height(40).id("drawing")
                Canvas { Draw.fillRectangle(x: 0, y: 0, width: 10, height: 10) }
                    .width(80).height(40).onPanUpdated { _ in }.id("sketch")
            }
        }
        host.step()
        func touch(_ id: String) throws -> String {
            let view = try XCTUnwrap((host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view)
            return try WebBrowser.evaluate("getComputedStyle(e).touchAction", on: view.node) ?? ""
        }
        XCTAssertEqual(try touch("drawing"), "auto", "a drawing kept the finger that would scroll the page")
        XCTAssertEqual(try touch("sketch"), "none", "a press dragged is the canvas's")
        host.finish()
    }

    /// A view let go of while it is pressed takes off what its press hung on the page: the scroll it waits on to be
    /// taken by one.
    func testAViewLetGoOfWhilePressedLeavesNothingOnThePage() throws {
        WebRuntime.shared?.finish()
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running {
            VStack {
                if shown.wrappedValue { ZStack { Text("Row") }.width(200).height(40).onTapped {}.id("row") }
            }
        }
        host.step()
        let row = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("row"))?.native as? WebElement)?.view)
        // The page's scroll listeners, counted as they are hung and taken off.
        try WebBrowser.run("""
            const [add, remove] = [document.addEventListener, document.removeEventListener];
            window.stateuiCounted = { add, remove, scrolls: 0 };
            document.addEventListener = function (type, ...rest) {
              if (type === 'scroll') stateuiCounted.scrolls += 1;
              return add.call(this, type, ...rest);
            };
            document.removeEventListener = function (type, ...rest) {
              if (type === 'scroll') stateuiCounted.scrolls -= 1;
              return remove.call(this, type, ...rest);
            };
            """)
        defer {
            try? WebBrowser.run("""
                document.addEventListener = stateuiCounted.add;
                document.removeEventListener = stateuiCounted.remove;
                """)
        }
        try WebBrowser.run("""
            const box = e.getBoundingClientRect();
            e.dispatchEvent(new PointerEvent('pointerdown', { pointerId: 6, pointerType: 'mouse', isPrimary: true,
              button: 0, clientX: box.left + 10, clientY: box.top + 10, bubbles: true }));
            """, on: row.node)
        XCTAssertEqual(try WebBrowser.number("stateuiCounted.scrolls", on: 0), 1, "the press waits on the page's scroll")

        shown.wrappedValue = false
        for _ in 0..<3 { host.step() }

        XCTAssertNil(host.runtime.tree.root?.first(id: .named("row")), "the view went")
        XCTAssertEqual(try WebBrowser.number("stateuiCounted.scrolls", on: 0), 0, "nothing waits on the page")
        host.finish()
    }
}
