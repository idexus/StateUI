// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import WinSDK
import XCTest

/// A setting's row: its words and a detail where a toggle's words stand, its switch or its box beside them.
private struct SettingPage: View {
    let kind: ToggleKind
    let on: State<Bool>
    var enabled = true

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: on.projectedValue) {
                VStack {
                    Text("Notifications")
                    Text("Sound and badge")
                }
            }
            .kind(kind)
            .isEnabled(enabled)
        }
        .alignment(horizontal: .start, vertical: .top)
    }
}

/// A toggle of `kind` - or a link where `kind` is nil - whose words wear a look of their own, its content the words a
/// page shows beside it.
private struct ContentLookPage: View {
    let kind: ToggleKind?
    /// Whether the control's words are written red; a link's own color stands where they are not.
    var colored = true

    var body: some View {
        VStack {
            if let kind {
                Toggle("Notifications", isOn: false) { VStack { Text("Inside").alignment(horizontal: .start) } }.kind(kind)
                    .font(.size(22).weight(.bold)).textColor(.red)
            } else if colored {
                Link("Documentation", address: "https://example.com") { VStack { Text("Inside").alignment(horizontal: .start) } }
                    .textColor(.red)
            } else {
                Link("Documentation", address: "https://example.com") { VStack { Text("Inside").alignment(horizontal: .start) } }
            }
            Text("Outside").alignment(horizontal: .start)
        }
        .alignment(horizontal: .start)
    }
}

/// A toggle of `kind` read right to left, its content two words in a row.
private struct RightToLeftPage: View {
    let kind: ToggleKind

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: false) {
                HStack {
                    Text("first")
                    Text("second")
                }
                .spacing(8)
            }
            .kind(kind)
        }
        .alignment(horizontal: .start, vertical: .top)
        .layoutDirection(.rightToLeft)
    }
}

/// A toggle holding content stands it where WinUI's own control says its words - a switch's header over its track,
/// a box's and a button's content - and a real click on it does what a click on those words does.
/// Design: docs/design/host/layout.md#a-toggles-content
final class WinUIToggleContentTests: XCTestCase {
    /// A real click - the mouse down and up - at (`x`, `y`) of `view`, its window in front.
    @MainActor
    private static func click(_ view: WinUIView, _ x: Double, _ y: Double, in window: StateUIObjectRef) {
        XCTAssertTrue(stateui_winui_send_mouse(window, view.handle, x, y, true), "the mouse reaches it")
        WinUITestHost.pump(0.05)
        XCTAssertTrue(stateui_winui_send_mouse(window, view.handle, x, y, false))
        WinUITestHost.pump(0.4)
    }

    /// A SWITCH STANDS ITS CONTENT IN ITS HEADER, over its track, as WinUI says a switch's words - and a click on it
    /// turns it not, as a click on those words does not; a click on its track does, once.
    func testASwitchStandsItsContentInItsHeader() throws {
        try onUIThread {
            let on = State(wrappedValue: false)
            let host = WinUIRuntime.running { SettingPage(kind: .switch, on: on) }
            let window = try XCTUnwrap(host.window).handle
            let toggle = try XCTUnwrap(host.views(WinUISwitchView.self).first)
            let layout = try XCTUnwrap(toggle.contentLayout)
            host.settle { layout.frame.height > 0 && toggle.frame.height > layout.frame.height }
            guard stateui_winui_window_bring_forward(window) else {
                return XCTFail("not in front - in front stood \(WinUIDriver.NotInFront.named(GetForegroundWindow()))")
            }
            WinUITestHost.pump(0.3)

            Self.click(layout, layout.frame.width / 2, layout.frame.height / 2, in: window)
            XCTAssertFalse(on.wrappedValue, "a click on its header turns it not, as on its words")
            Self.click(toggle, 20, toggle.frame.height - 12, in: window)
            host.settle { on.wrappedValue }
            XCTAssertTrue(on.wrappedValue, "a click on its track turns it")
        }
    }

    /// READ RIGHT TO LEFT ITS CONTENT IS MIRRORED ONCE: the row's first words at the reading's start, the right - the
    /// host layer mirrors the content's places, and WinUI, handing the toggle's direction down, does not again.
    func testRightToLeftItsContentIsMirroredOnce() throws {
        try onUIThread {
            for kind in [ToggleKind.switch, .checkbox, .button] {
                let host = WinUIRuntime.running { RightToLeftPage(kind: kind) }
                let words = { (said: String) in host.views(WinUITextView.self).first { $0.text == said } }
                host.settle { (words("first")?.frame.width ?? 0) > 0 && (words("second")?.frame.width ?? 0) > 0 }
                let (first, second) = (try XCTUnwrap(words("first")), try XCTUnwrap(words("second")))
                XCTAssertGreaterThan(first.origin.x, second.origin.x, "\(kind): the first words at the right")
            }
        }
    }

    /// A TOGGLE'S OR A LINK'S CONTENT WEARS NONE OF ITS WORDS' LOOK: WinUI hands a control's font and color down to
    /// what stands in it - a switch's header and a box's, a button's and a link's content - and none reaches the
    /// content: its words measure as the page's own, and no red of the control's words reaches their pixels.
    func testTheContentWearsNoneOfItsWordsLook() throws {
        try onUIThread {
            let forms: [(kind: ToggleKind?, colored: Bool)] = [
                (.switch, true), (.checkbox, true), (.button, true), (nil, true), (nil, false),
            ]
            for (kind, colored) in forms {
                let host = WinUIRuntime.running { ContentLookPage(kind: kind, colored: colored) }
                host.settle { host.views(WinUITextView.self).allSatisfy { $0.frame.width > 0 } }
                let said = kind.map { "\($0)" } ?? (colored ? "link" : "a link in its own color")
                let words = { (text: String) in host.views(WinUITextView.self).first { $0.text == text } }
                let (inside, outside) = (try XCTUnwrap(words("Inside"), said), try XCTUnwrap(words("Outside"), said))
                XCTAssertEqual(inside.frame.height, outside.frame.height, accuracy: 1, "\(said): as tall as the page's own")
                let reddish = inside.pixels(at: (1..<max(2, Int(inside.frame.height))).flatMap { down in
                    (1..<max(2, Int(inside.frame.width))).map { (Double($0), Double(down)) }
                }).filter { pixel in
                    let (alpha, red, green, blue) = (pixel >> 24, (pixel >> 16) & 0xFF, (pixel >> 8) & 0xFF, pixel & 0xFF)
                    return alpha > 0x40 && red > 2 * green + 0x30 && red > 2 * blue + 0x30
                }.count
                XCTAssertEqual(reddish, 0, "\(said): none of its words' red on the content")
                // Nor the control's own color where the tree writes none - a link's accent among them.
                let color = { (text: WinUITextView) in WinUIStrings.read { stateui_winui_read(text.handle, "foreground", $0, $1) } }
                // The control's template reads its theme again a pass after it is made.
                host.settle { color(inside) == color(outside) }
                XCTAssertFalse(color(outside).isEmpty, "\(said): the page's color read")
                XCTAssertEqual(color(inside), color(outside), "\(said): in the page's own color")
            }
        }
    }

    /// A BOX AND A TOGGLE'S BUTTON STAND THEIR CONTENT AS THEIR OWN, and a real click on it turns them once.
    func testABoxAndAButtonTakeAClickOnTheirContent() throws {
        try onUIThread {
            for kind in [ToggleKind.checkbox, .button] {
                let on = State(wrappedValue: false)
                let host = WinUIRuntime.running { SettingPage(kind: kind, on: on) }
                let window = try XCTUnwrap(host.window).handle
                let toggle: WinUIToggleView = try kind == .checkbox
                    ? XCTUnwrap(host.views(WinUICheckBoxView.self).first) : XCTUnwrap(host.views(WinUIToggleButtonView.self).first)
                let layout = try XCTUnwrap(toggle.contentLayout, "\(kind)")
                host.settle { layout.frame.width > 0 }
                guard stateui_winui_window_bring_forward(window) else {
                    return XCTFail("not in front - in front stood \(WinUIDriver.NotInFront.named(GetForegroundWindow()))")
                }
                WinUITestHost.pump(0.3)

                XCTAssertEqual(toggle.text, "", "\(kind): no words of its own")
                Self.click(layout, layout.frame.width / 2, layout.frame.height / 2, in: window)
                host.settle { on.wrappedValue }
                WinUITestHost.pump(0.1)
                XCTAssertTrue(on.wrappedValue, "\(kind): a click on its content turns it")
                XCTAssertTrue(toggle.isOn, "\(kind): once")
            }
        }
    }

    /// A real click on the content of a disabled `kind`, in its own window: it turns not.
    @MainActor
    private static func clickDisabledContent(_ kind: ToggleKind) throws {
        let on = State(wrappedValue: false)
        let host = WinUIRuntime.running { SettingPage(kind: kind, on: on, enabled: false) }
        let window = try XCTUnwrap(host.window).handle
        let toggle: WinUIToggleView = try kind == .checkbox
            ? XCTUnwrap(host.views(WinUICheckBoxView.self).first) : XCTUnwrap(host.views(WinUIToggleButtonView.self).first)
        let layout = try XCTUnwrap(toggle.contentLayout, "\(kind)")
        host.settle { layout.frame.width > 0 }
        guard stateui_winui_window_bring_forward(window) else {
            return XCTFail("not in front - in front stood \(WinUIDriver.NotInFront.named(GetForegroundWindow()))")
        }
        WinUITestHost.pump(0.3)
        click(layout, layout.frame.width / 2, layout.frame.height / 2, in: window)
        XCTAssertFalse(on.wrappedValue, "\(kind): a disabled toggle turns not")
        XCTAssertFalse(toggle.isOn, "\(kind)")
    }

    /// A REAL CLICK ON A DISABLED BOX'S CONTENT TURNS NOTHING: the content is the disabled box's own.
    func testAClickOnADisabledBoxsContentTurnsNothing() throws {
        try onUIThread { try Self.clickDisabledContent(.checkbox) }
    }

    /// A REAL CLICK ON A DISABLED TOGGLE BUTTON'S CONTENT TURNS NOTHING: the content is the disabled button's own.
    func testAClickOnADisabledButtonsContentTurnsNothing() throws {
        try onUIThread { try Self.clickDisabledContent(.button) }
    }
}
