// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import WinSDK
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

/// Two rows counting their taps - the first by one, the second by ten - and a button taking the first away.
private struct TwoRowsPage: View {
    @State private var taps = 0
    @State private var first = true

    var body: some View {
        VStack {
            Text("taps \(taps)")
            if first { HStack { Text("first") }.width(200).height(40).onTapped { taps += 1 } }
            HStack { Text("second") }.width(200).height(40).onTapped { taps += 10 }
            Button("Hide") { first = false }
        }
        .alignment(horizontal: .start, vertical: .top)
    }
}

/// A box that says each step its pinch said.
private struct PinchPage: View {
    @State private var said = ""

    var body: some View {
        VStack {
            Text("said \(said)")
            Rectangle()
                .fill(.steelBlue)
                .width(100)
                .height(100)
                .onPinchUpdated { pinch in said += "pinch \(pinch.scale); " }
        }
        .alignment(horizontal: .start, vertical: .top)
    }
}

final class WinUIGesturesTests: XCTestCase {
    func testMouseHoldingClaimsThePressWithoutTappingOnRelease() throws {
        try onUIThread {
            let taps = State(wrappedValue: 0), holds = State(wrappedValue: 0)
            let host = WinUIRuntime.running {
                VStack {
                    ZStack { Text("Both") }
                        .onTapped { taps.wrappedValue += 1 }
                        .onLongPressed { holds.wrappedValue += 1 }
                        .id("both")
                    ZStack { Text("Hold") }.onLongPressed { holds.wrappedValue += 1 }.id("hold")
                    ZStack { Text("Tap") }.onTapped { taps.wrappedValue += 1 }.id("tap")
                }
            }
            let both = try XCTUnwrap(host.view(id: .named("both")))
            let hold = try XCTUnwrap(host.view(id: .named("hold")))
            let tap = try XCTUnwrap(host.view(id: .named("tap")))
            XCTAssertTrue(stateui_winui_hears_mouse_hold(both.number))
            XCTAssertTrue(stateui_winui_hears_mouse_hold(hold.number))
            XCTAssertFalse(stateui_winui_hears_mouse_hold(tap.number))
            let point = Point(x: 2, y: 2)
            both.heardButtonPress(.began, at: point, byFinger: false)
            both.heardLongPress()
            both.heardButtonPress(.ended, at: point, byFinger: false)
            host.settle { holds.wrappedValue == 1 }
            XCTAssertEqual(holds.wrappedValue, 1)
            XCTAssertEqual(taps.wrappedValue, 0)
            both.heardButtonPress(.began, at: point, byFinger: false)
            both.heardButtonPress(.ended, at: point, byFinger: false)
            host.settle { taps.wrappedValue == 1 }
            XCTAssertEqual(taps.wrappedValue, 1)
            XCTAssertEqual(holds.wrappedValue, 1)
        }
    }

    /// ALT AND A DRAG ARE TWO FINGERS: what the relay says of a press with Alt - the press and the view's middle - a
    /// view hearing a pinch hears as two fingers, the press and its mirror: twice as far from the middle, twice the
    /// spread.
    func testAnAltDragIsTwoFingers() throws {
        try onUIThread {
            let host = WinUIRuntime.running { PinchPage() }
            let box = try XCTUnwrap(host.views(WinUIView.self).first { $0.hearing.contains(.pinches) })

            box.heard(.mirrored(.began, at: Point(x: 75, y: 50), middle: Point(x: 50, y: 50)))
            box.heard(.mirrored(.changed, at: Point(x: 100, y: 50), middle: Point(x: 50, y: 50)))
            let expected = "said pinch 1.0; pinch 2.0; "
            host.settle { host.texts.first == expected }

            XCTAssertEqual(host.texts.first, expected)
        }
    }

    /// A row that answers a tap is pressed by assistive technology as a tap; a stack that answers nothing is not.
    func testATappedRowIsPressedByAssistiveTechnology() throws {
        try onUIThread {
            let host = WinUIRuntime.running { TapsPage(count: 1) }
            let rows = host.views(WinUIStackView.self)
            let row = try XCTUnwrap(rows.dropFirst().first)
            let plain = try XCTUnwrap(rows.last)

            XCTAssertTrue(row.press())
            XCTAssertTrue(row.press())
            XCTAssertFalse(plain.press(), "a stack answering nothing is no button")
            host.settle { host.texts.first == "taps 2" }

            XCTAssertEqual(host.texts.first, "taps 2")
        }
    }

    /// Every layout is hit where it draws nothing, past its words - a row answering a tap and a stack answering
    /// nothing alike, as on every host - and one letting input through is hit only on its words.
    func testALayoutIsHitWhereItDrawsNothingUnlessItLetsInputThrough() {
        onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    HStack { Text("row") }.width(200).height(40).onTapped {}
                    HStack { Text("plain") }.width(200).height(40)
                    HStack { Text("through") }.width(200).height(40).letsInputThrough(true)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let rows = host.views(WinUIStackView.self)
            XCTAssertEqual(rows.count, 4)

            XCTAssertTrue(rows[1].hits(190, 20), "a row answering a tap")
            XCTAssertTrue(rows[2].hits(190, 20), "a stack answering nothing")
            XCTAssertFalse(rows[3].hits(190, 20), "a stack letting input through")
        }
    }

    /// The relay listens by the host layer's own bits, which a view hands it as they are - but for a press with no
    /// tap, which it hears as it hears a tap's press and has no bit for.
    func testTheRelayListensByTheHostLayersBits() {
        XCTAssertEqual(Hearing.taps.rawValue, UInt32(StateUIHearingTaps.rawValue))
        XCTAssertEqual(Hearing.pointer.rawValue, UInt32(StateUIHearingPointer.rawValue))
        XCTAssertEqual(Hearing.drags.rawValue, UInt32(StateUIHearingDrags.rawValue))
        XCTAssertEqual(Hearing.pinches.rawValue, UInt32(StateUIHearingPinches.rawValue))
        XCTAssertEqual(Hearing.hand.rawValue, UInt32(StateUIHearingHand.rawValue))
        XCTAssertEqual(Hearing.rotations.rawValue, UInt32(StateUIHearingRotations.rawValue))
        XCTAssertEqual(Hearing.longPresses.rawValue, UInt32(StateUIHearingLongPresses.rawValue))
        XCTAssertEqual(Hearing.kinds.filter { $0 != .presses }.count, 7, "every kind the relay listens for has its bit here")
        XCTAssertEqual(WinUIView.told([.presses, .hand]), [.taps, .hand], "a press with no tap is told as a tap's press")
    }

    /// A double click whose second click lands on another of a layout's items - the first having moved it there -
    /// opens nothing more: the run is the window's, as Windows counts a double click, whichever view a click lands on.
    func testARunOfClicksIsTheWindowsWhicheverViewItLandsOn() throws {
        onUIThread {
            final class Opened { var items: [Int] = [] }
            let opened = Opened()
            let host = WinUIRuntime.running {
                Layout([0, 1]) { _ in Rectangle().fill(.red) } placements: { _ in
                    (0..<2).map { Placement(Rect(x: Double($0) * 30, y: 10, width: 20, height: 20)) }
                }
                .onItemActivated { opened.items.append($0) }
                .width(100).height(40)
            }
            let cells = host.views(WinUIView.self).filter { $0.hearing.contains(.taps) }
            XCTAssertEqual(cells.count, 2, "each item's view hears its taps")
            let at = Point(x: 15, y: 20)

            cells[0].heardTap(at: at, time: .milliseconds(1_000), byFinger: false)
            cells[1].heardTap(at: at, time: .milliseconds(1_200), byFinger: false)
            host.settle { !opened.items.isEmpty }
            host.settle { false }
            XCTAssertEqual(opened.items, [0], "the double click's second click opens nothing")

            cells[1].heardTap(at: at, time: .milliseconds(5_000), byFinger: false)
            host.settle { opened.items.count == 2 }
            XCTAssertEqual(opened.items, [0, 1], "a click of its own opens the item under it")
        }
    }

    /// A finger's taps are each view's own, as a touch's are on every platform: a second tap soon after the first, on
    /// another item, opens that item.
    func testAFingersTapsAreEachViewsOwn() throws {
        onUIThread {
            final class Opened { var items: [Int] = [] }
            let opened = Opened()
            let host = WinUIRuntime.running {
                Layout([0, 1]) { _ in Rectangle().fill(.red) } placements: { _ in
                    (0..<2).map { Placement(Rect(x: Double($0) * 30, y: 10, width: 20, height: 20)) }
                }
                .onItemActivated { opened.items.append($0) }
                .width(100).height(40)
            }
            let cells = host.views(WinUIView.self).filter { $0.hearing.contains(.taps) }
            let at = Point(x: 15, y: 20)

            cells[0].heardTap(at: at, time: .milliseconds(1_000), byFinger: true)
            cells[1].heardTap(at: at, time: .milliseconds(1_200), byFinger: true)
            host.settle { opened.items.count == 2 }
            XCTAssertEqual(opened.items, [0, 1], "each finger's tap opens the item under it")
        }
    }

    /// The relay tells a real click's point in its window: a real click opens a layout's item, and a real double
    /// click on another opens it once - Windows' own mouse, through the relay's own taps.
    func testARealClickOpensAnItemAndARealDoubleClickOpensItOnce() throws {
        try onUIThread {
            @MainActor final class Opened { var items: [Int] = [] }
            let opened = Opened()
            let host = WinUIRuntime.running {
                Layout([0, 1]) { _ in Rectangle().fill(.red) } placements: { _ in
                    (0..<2).map { Placement(Rect(x: Double($0) * 30, y: 10, width: 20, height: 20)) }
                }
                .onItemActivated { opened.items.append($0) }
                .width(100).height(40)
            }
            let window = try XCTUnwrap(host.window).handle
            guard stateui_winui_window_bring_forward(window) else { return XCTFail(Self.notInFront) }
            WinUITestHost.pump(0.3)
            let cells = host.views(WinUIView.self).filter { $0.hearing.contains(.taps) }
            XCTAssertEqual(cells.count, 2)
            @MainActor func click(_ cell: WinUIView) {
                for down in [true, false] {
                    XCTAssertTrue(stateui_winui_send_mouse(window, cell.handle, 10, 10, down), "the mouse reaches the item")
                    WinUITestHost.pump(0.03)
                }
            }

            click(cells[0])
            host.settle { opened.items == [0] }
            XCTAssertEqual(opened.items, [0], "a real click opens the item")

            WinUITestHost.pump(1)
            click(cells[1])
            click(cells[1])
            WinUITestHost.pump(0.3)
            host.settle { opened.items.count > 1 }
            XCTAssertEqual(opened.items, [0, 1], "a real double click opens it once")
        }
    }

    /// A real click on a button inside a layout's card is the button's: the card opens nothing, and a click on the
    /// card's own part opens it.
    func testARealClickOnAButtonInACardIsTheButtons() throws {
        try onUIThread {
            @MainActor final class Heard { var opened: [Int] = []; var pressed = 0 }
            let heard = Heard()
            let host = WinUIRuntime.running {
                Layout([0]) { _ in
                    Button("Pin") { heard.pressed += 1 }.width(60).height(32)
                } placements: { _ in
                    [Placement(Rect(x: 0, y: 0, width: 140, height: 60))]
                }
                .onItemActivated { heard.opened.append($0) }
                .width(140).height(60)
            }
            let window = try XCTUnwrap(host.window).handle
            guard stateui_winui_window_bring_forward(window) else { return XCTFail(Self.notInFront) }
            WinUITestHost.pump(0.3)
            let pin = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            let card = try XCTUnwrap(host.views(WinUIView.self).first { $0.hearing.contains(.taps) && $0 !== pin })
            @MainActor func click(_ view: WinUIView, at point: Point) {
                for down in [true, false] {
                    XCTAssertTrue(stateui_winui_send_mouse(window, view.handle, point.x, point.y, down), "the mouse reaches it")
                    WinUITestHost.pump(0.03)
                }
            }

            click(pin, at: Point(x: 10, y: 10))
            host.settle { heard.pressed == 1 }
            WinUITestHost.pump(0.3)
            XCTAssertEqual(heard.pressed, 1, "the click pressed Pin")
            XCTAssertEqual(heard.opened, [], "Pin owns this click")

            WinUITestHost.pump(1)
            click(card, at: Point(x: 120, y: 50))
            host.settle { !heard.opened.isEmpty }
            XCTAssertEqual(heard.opened, [0], "the card's own part opens it")
        }
    }

    /// A view listens for what its handlers ask, and stops once it leaves the tree.
    func testAViewListensForWhatItsHandlersAskAndStopsAsItLeaves() throws {
        try onUIThread {
            let host = WinUIRuntime.running { TapsPage(count: 1) }
            let rows = host.views(WinUIStackView.self)
            let row = try XCTUnwrap(rows.dropFirst().first)
            XCTAssertEqual(row.hearing, .taps)
            XCTAssertEqual(try XCTUnwrap(rows.last).hearing, [])
            let listening = stateui_winui_listeners()

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            host.settle { stateui_winui_listeners() == listening - 1 }

            XCTAssertEqual(stateui_winui_listeners(), listening - 1)
            XCTAssertEqual(row.hearing, [])
        }
    }

    /// A press whose view leaves before it lets go is nobody's once it ends: the mouse's next press taps the view it
    /// goes down on - Windows names the mouse's pointer alike for every press.
    func testAPressWhoseViewLeftLeavesTheMouseFree() throws {
        try onUIThread {
            let host = WinUIRuntime.running { TwoRowsPage() }
            let window = try XCTUnwrap(host.window).handle
            let rows = host.views(WinUIStackView.self)
            let (first, second) = (rows[1], rows[2])
            @MainActor func mouse(_ row: WinUIView, down: Bool) {
                XCTAssertTrue(stateui_winui_send_mouse(window, row.handle, 100, 20, down), "the mouse reaches the row")
                WinUITestHost.pump(0.1)
            }
            // The mouse reaches the window in front.
            guard stateui_winui_window_bring_forward(window) else { return XCTFail(Self.notInFront) }
            WinUITestHost.pump(0.3)
            mouse(first, down: true)
            mouse(first, down: false)
            host.settle { host.texts.first == "taps 1" }
            XCTAssertEqual(host.texts.first, "taps 1", "a click taps the row")

            mouse(first, down: true)
            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            host.settle { host.views(WinUIStackView.self).count == 2 }
            mouse(second, down: false)
            mouse(second, down: true)
            mouse(second, down: false)
            host.settle { host.texts.first == "taps 11" }

            XCTAssertEqual(host.texts.first, "taps 11", "the second row tapped")
        }
    }

    /// The mouse is sent only where the window it is meant for stands: over another window covering the point, nothing
    /// is sent, and the row hears nothing.
    func testAClickOverAnotherWindowIsNotSent() throws {
        try onUIThread {
            let host = WinUIRuntime.running { TwoRowsPage() }
            let window = try XCTUnwrap(host.window).handle
            let row = host.views(WinUIStackView.self)[1]
            guard stateui_winui_window_bring_forward(window) else { return XCTFail(Self.notInFront) }
            WinUITestHost.pump(0.3)
            var frame = RECT()
            GetWindowRect(GetForegroundWindow(), &frame)
            let cover = Self.cover(frame)
            defer { DestroyWindow(cover) }
            XCTAssertNotNil(cover)
            WinUITestHost.pump(0.3)

            XCTAssertFalse(stateui_winui_send_mouse(window, row.handle, 100, 20, true), "a covered row is not pressed")
            XCTAssertFalse(stateui_winui_send_mouse(window, row.handle, 100, 20, false))
            WinUITestHost.pump(0.3)
            XCTAssertEqual(host.texts.first, "taps 0")
        }
    }

    /// A REFUSAL NAMES WHAT STOOD IN FRONT - nothing, or a window's class and its program - so a run whose keys were
    /// refused says why with no probe.
    func testARefusalNamesWhatStoodInFront() {
        onUIThread {
            XCTAssertEqual(WinUIDriver.NotInFront.named(nil), "nothing")

            let cover = Self.cover(RECT(left: 0, top: 0, right: 40, bottom: 40))
            defer { DestroyWindow(cover) }
            var path = [WCHAR](repeating: 0, count: 1024)
            let length = Int(GetModuleFileNameW(nil, &path, DWORD(path.count)))
            let program = String(decoding: path.prefix(length), as: UTF16.self).split(separator: "\\").last ?? ""
            XCTAssertEqual(WinUIDriver.NotInFront.named(cover), "a Static window of \(program)")
            XCTAssertTrue(WinUIDriver.NotInFront().description.hasSuffix(
                "in front stood \(WinUIDriver.NotInFront.named(GetForegroundWindow()))"))
        }
    }

    /// The window did not come in front, and what stood there.
    @MainActor
    private static var notInFront: String {
        "the window did not come in front of the others - in front stood "
            + WinUIDriver.NotInFront.named(GetForegroundWindow())
    }

    /// A static over `frame`, topmost, answering the pointer as another application's window does - one that does not
    /// is passed over.
    @MainActor
    private static func cover(_ frame: RECT) -> HWND? {
        "STATIC".withCString(encodedAs: UTF16.self) { kind in
            CreateWindowExW(DWORD(truncatingIfNeeded: WS_EX_TOPMOST | WS_EX_TOOLWINDOW), kind, nil,
                            DWORD(truncatingIfNeeded: WS_POPUP) | DWORD(truncatingIfNeeded: WS_VISIBLE)
                                | DWORD(truncatingIfNeeded: SS_NOTIFY),
                            frame.left, frame.top, frame.right - frame.left, frame.bottom - frame.top,
                            nil, nil, GetModuleHandleW(nil), nil)
        }
    }

    /// A view that stops listening keeps its handlers until the event running is over, and they come off once the
    /// thread's queue runs. WinUI raising a routed event reads the element's list of handlers after each one
    /// returns: a tap that closes what was tapped - the inspector's ✕ - took them off under it, and XAML read past
    /// the list's end and crashed the application.
    func testAViewThatStopsListeningLetsTheEventRunningEnd() throws {
        try onUIThread {
            let host = WinUIRuntime.running { TapsPage(count: 1) }
            let row = try XCTUnwrap(host.views(WinUIStackView.self).dropFirst().first)
            let hung = stateui_winui_hung_handlers()

            row.hear([]) { _ in false }

            XCTAssertEqual(stateui_winui_hung_handlers(), hung, "taken off inside the call that stopped the listening")
            host.settle { stateui_winui_hung_handlers() == hung - 1 }
            XCTAssertEqual(stateui_winui_hung_handlers(), hung - 1, "never taken off")
        }
    }
}

private extension WinUIRuntime {
    /// The words every label shows, in order.
    var texts: [String] {
        views(WinUITextView.self).map(\.text)
    }
}
