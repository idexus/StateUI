// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

final class WinUISwitchViewTests: XCTestCase {
    /// A switch with no words is its track and nothing else: it shows no words of WinUI's own beside it - on or off
    /// - and takes no room for them.
    func testASwitchShowsNoWordsOfItsOwn() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack { Toggle(State(wrappedValue: true).projectedValue).kind(.switch) }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
            }
            let toggle = try XCTUnwrap(host.views(WinUISwitchView.self).first)
            host.settle { toggle.frame.width > 0 }

            XCTAssertLessThanOrEqual(toggle.frame.width, 64, "no wider than its track")
            XCTAssertGreaterThan(toggle.frame.width, 0)
        }
    }

    /// A toggle says its words as WinUI's own control does - a switch's header, a check box's words beside its box -
    /// in their case and color.
    func testATogglesWordsAreItsOwn() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Toggle("Wi-Fi", isOn: false).kind(.switch)
                    Toggle("agree", isOn: true).kind(.checkbox).textCase(.uppercase).textColor(Color(hex: 0xFF0000))
                }
            }
            XCTAssertEqual(try XCTUnwrap(host.views(WinUISwitchView.self).first).text, "Wi-Fi")
            let box = try XCTUnwrap(host.views(WinUICheckBoxView.self).first)
            XCTAssertEqual(box.text, "AGREE")
            XCTAssertEqual(WinUIStrings.read { stateui_winui_read(box.handle, "foreground", $0, $1) }, "#FFFF0000")
        }
    }

    /// A toggle is made as Windows' own for a setting - a switch - where it says no form; another form makes it anew
    /// on its state, its words kept, and the new control's flip lands once.
    func testAToggleIsASwitchWhereUnsaidAndAnotherFormIsMadeAnew() throws {
        try onUIThread {
            XCTAssertEqual(WinUIRealization.platformToggle, .switch)
            let on = State(wrappedValue: false)
            let form = State<ToggleKind?>(wrappedValue: nil)
            let heard = Received<Bool>()
            let host = WinUIRuntime.running {
                VStack {
                    if let kind = form.wrappedValue {
                        Toggle("Wi-Fi", isOn: on.projectedValue).kind(kind).onToggled { heard.values.append($0) }.id("t")
                    } else {
                        Toggle("Wi-Fi", isOn: on.projectedValue).onToggled { heard.values.append($0) }.id("t")
                    }
                }
            }
            XCTAssertNotNil(host.views(WinUISwitchView.self).first, "unsaid, the switch")

            form.wrappedValue = .checkbox
            host.settle { host.views(WinUISwitchView.self).isEmpty }
            let box = try XCTUnwrap(host.views(WinUICheckBoxView.self).first, "made anew as a check box")
            XCTAssertEqual(box.text, "Wi-Fi", "its words kept")

            box.toggle()
            host.settle { on.wrappedValue }
            XCTAssertTrue(on.wrappedValue)
            XCTAssertEqual(heard.values, [true], "the new control's flip, once")
        }
    }
}
