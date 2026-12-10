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

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: on.projectedValue).kind(kind).content {
                VStack {
                    Text("Notifications")
                    Text("Sound and badge")
                }
            }
        }
        .horizontalAlignment(.start)
        .verticalAlignment(.start)
    }
}

/// A toggle of `kind` read right to left, its content two words in a row.
private struct RightToLeftPage: View {
    let kind: ToggleKind

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: false).kind(kind).content {
                HStack {
                    Text("first")
                    Text("second")
                }
                .spacing(8)
            }
        }
        .horizontalAlignment(.start)
        .verticalAlignment(.start)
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
                XCTAssertTrue(on.wrappedValue, "\(kind): a click on its content turns it")
                XCTAssertTrue(toggle.isOn, "\(kind): once")
            }
        }
    }
}
