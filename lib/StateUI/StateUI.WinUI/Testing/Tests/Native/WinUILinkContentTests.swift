// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import WinSDK
import XCTest

/// What the link's handlers heard, in order.
private final class Heard: @unchecked Sendable {
    var values: [String] = []
}

/// A link holding content: its words and its address.
private struct DocumentationPage: View {
    let heard: Heard
    var enabled = true

    var body: some View {
        VStack {
            Link("Documentation", address: "https://example.com/docs").onClicked { heard.values.append("opened") }
                .isEnabled(enabled).content {
                    VStack {
                        Text("Documentation")
                        Text("example.com")
                    }
                }
        }
        .horizontalAlignment(.start)
        .verticalAlignment(.start)
    }
}

/// A link holding content stands it as the `HyperlinkButton`'s own content, and a real click on it opens it once.
/// Design: docs/design/platforms/winui/controls.md#a-buttons-content
final class WinUILinkContentTests: XCTestCase {
    /// A LINK HELD DOWN BY THE POINTER AND LET GO TELLS ITS PRESS AND ITS RELEASE, as a button does.
    func testALinkHeldDownTellsItsPressAndItsRelease() throws {
        try onUIThread {
            let heard = Heard()
            let host = WinUIRuntime.running {
                VStack {
                    Link("Documentation", address: "https://example.com/docs")
                        .onPressed { heard.values.append("pressed") }
                        .onReleased { heard.values.append("released") }
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let window = try XCTUnwrap(host.window).handle
            // The address is held, never handed to Windows: no browser opens for a test.
            host.fileToolkit.holdsLaunchesForTesting = true
            let link = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            host.settle { link.frame.width > 0 }
            guard stateui_winui_window_bring_forward(window) else {
                return XCTFail("not in front - in front stood \(WinUIDriver.NotInFront.named(GetForegroundWindow()))")
            }
            WinUITestHost.pump(0.3)

            let (x, y) = (link.frame.width / 2, link.frame.height / 2)
            XCTAssertTrue(stateui_winui_send_mouse(window, link.handle, x, y, true), "the mouse reaches it")
            host.settle { !heard.values.isEmpty }
            XCTAssertEqual(heard.values, ["pressed"], "held down")
            XCTAssertTrue(stateui_winui_send_mouse(window, link.handle, x, y, false))
            host.settle { heard.values.count > 1 }
            XCTAssertEqual(heard.values, ["pressed", "released"], "and let go")
        }
    }

    /// A LINK STANDS ITS CONTENT AS ITS OWN, no words of its own, and a real click on it opens it once.
    func testALinkStandsItsContentAndTakesAClickOnIt() throws {
        try onUIThread {
            let heard = Heard()
            let host = WinUIRuntime.running { DocumentationPage(heard: heard) }
            let window = try XCTUnwrap(host.window).handle
            // The address is held, never handed to Windows: no browser opens for a test.
            host.fileToolkit.holdsLaunchesForTesting = true
            let link = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            let layout = try XCTUnwrap(link.contentLayout)
            host.settle { layout.frame.width > 0 }
            guard stateui_winui_window_bring_forward(window) else {
                return XCTFail("not in front - in front stood \(WinUIDriver.NotInFront.named(GetForegroundWindow()))")
            }
            WinUITestHost.pump(0.3)

            XCTAssertEqual(link.text, "", "no words of its own")
            let (x, y) = (layout.frame.width / 2, layout.frame.height / 2)
            XCTAssertTrue(stateui_winui_send_mouse(window, layout.handle, x, y, true), "the mouse reaches it")
            WinUITestHost.pump(0.05)
            XCTAssertTrue(stateui_winui_send_mouse(window, layout.handle, x, y, false))
            host.settle { !heard.values.isEmpty }
            WinUITestHost.pump(0.2)
            XCTAssertEqual(heard.values, ["opened"], "a click on its content opens it once")
            host.settle { !host.fileToolkit.launchedForTesting.isEmpty }
            XCTAssertEqual(host.fileToolkit.launchedForTesting, ["https://example.com/docs"], "its address, once")
        }
    }

    /// A REAL CLICK ON A DISABLED LINK'S CONTENT OPENS NOTHING: the content is the disabled link's own.
    func testAClickOnADisabledLinksContentOpensNothing() throws {
        try onUIThread {
            let heard = Heard()
            let host = WinUIRuntime.running { DocumentationPage(heard: heard, enabled: false) }
            let window = try XCTUnwrap(host.window).handle
            host.fileToolkit.holdsLaunchesForTesting = true
            let link = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            let layout = try XCTUnwrap(link.contentLayout)
            host.settle { layout.frame.width > 0 }
            guard stateui_winui_window_bring_forward(window) else {
                return XCTFail("not in front - in front stood \(WinUIDriver.NotInFront.named(GetForegroundWindow()))")
            }
            WinUITestHost.pump(0.3)

            let (x, y) = (layout.frame.width / 2, layout.frame.height / 2)
            XCTAssertTrue(stateui_winui_send_mouse(window, layout.handle, x, y, true), "the mouse reaches it")
            WinUITestHost.pump(0.05)
            XCTAssertTrue(stateui_winui_send_mouse(window, layout.handle, x, y, false))
            WinUITestHost.pump(0.4)
            XCTAssertEqual(heard.values, [], "a disabled link opens not")
            XCTAssertEqual(host.fileToolkit.launchedForTesting, [], "nothing launched")
        }
    }
}
