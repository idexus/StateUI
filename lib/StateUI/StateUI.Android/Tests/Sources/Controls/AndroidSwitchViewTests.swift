// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

final class AndroidSwitchViewTests: XCTestCase {
    static var allTests: [(String, (AndroidSwitchViewTests) -> () throws -> Void)] {
        [
            ("testASwitchShowsWhatTheTreeSays", testASwitchShowsWhatTheTreeSays),
            ("testAUsersTurnReachesTheStateAndTheHandlerOnce", testAUsersTurnReachesTheStateAndTheHandlerOnce),
            ("testATogglesWordsStandInIt", testATogglesWordsStandInIt),
            ("testAToggleIsASwitchWhereUnsaidAndAnotherFormIsMadeAnew", testAToggleIsASwitchWhereUnsaidAndAnotherFormIsMadeAnew),
        ]
    }

    /// A toggle is made as Android's own for a setting - a switch - where it says no form; another form makes it anew
    /// on its state, its words kept, and the new control's flip lands once.
    func testAToggleIsASwitchWhereUnsaidAndAnotherFormIsMadeAnew() throws {
        try onMainActor {
            XCTAssertEqual(AndroidRealization.platformToggle, .switch)
            let on = State(wrappedValue: false)
            let form = State<ToggleKind?>(wrappedValue: nil)
            let heard = Received<Bool>()
            let host = AndroidRuntime.running {
                VStack {
                    if let kind = form.wrappedValue {
                        Toggle("Wi-Fi", isOn: on.projectedValue).kind(kind).onToggled { heard.values.append($0) }.id("t")
                    } else {
                        Toggle("Wi-Fi", isOn: on.projectedValue).onToggled { heard.values.append($0) }.id("t")
                    }
                    Button("Box").onClicked { form.wrappedValue = .checkbox }
                }
            }
            XCTAssertNotNil(host.views(AndroidSwitchView.self).first, "unsaid, the switch")

            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()
            XCTAssertTrue(host.views(AndroidSwitchView.self).isEmpty, "the switch is gone")
            let box = try XCTUnwrap(host.views(AndroidCheckBoxView.self).first, "made anew as a check box")
            XCTAssertEqual(box.text, "Wi-Fi", "its words kept")

            box.click()
            XCTAssertTrue(on.wrappedValue)
            XCTAssertEqual(heard.values, [true], "the new control's flip, once")
        }
    }

    /// The tree turns the switch, and the program's turn is not heard as the user's.
    func testASwitchShowsWhatTheTreeSays() throws {
        try onMainActor {
            let on = State(wrappedValue: false)
            let heard = Received<Bool>()
            let host = AndroidRuntime.running {
                VStack {
                    Toggle(on.projectedValue).kind(.switch).onToggled { heard.values.append($0) }
                    Button("On").onClicked { on.wrappedValue = true }
                }
            }
            let toggle = try XCTUnwrap(host.views(AndroidSwitchView.self).first)
            XCTAssertFalse(toggle.isOn)

            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()

            XCTAssertTrue(toggle.isOn, "the state the button wrote reached the switch")
            XCTAssertEqual(heard.values, [], "and nobody heard it as the user's")
        }
    }

    func testAUsersTurnReachesTheStateAndTheHandlerOnce() throws {
        try onMainActor {
            let on = State(wrappedValue: false)
            let heard = Received<Bool>()
            let host = AndroidRuntime.running {
                VStack {
                    Text(on.wrappedValue ? "on" : "off")
                    Toggle(on.projectedValue).kind(.switch).onToggled { heard.values.append($0) }
                }
            }
            let toggle = try XCTUnwrap(host.views(AndroidSwitchView.self).first)

            toggle.click()

            XCTAssertTrue(on.wrappedValue)
            XCTAssertEqual(heard.values, [true])
            XCTAssertEqual(host.views(AndroidTextView.self).map(\.text), ["on"])
            XCTAssertTrue(toggle.isOn)
        }
    }

    /// A toggle's words are the compound button's own, in their case and color, so a tap on them turns it.
    func testATogglesWordsStandInIt() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Toggle("Wi-Fi", isOn: false).kind(.switch)
                    Toggle("agree", isOn: true).kind(.checkbox).textCase(.uppercase).textColor(Color(hex: 0xFF0000))
                }
            }
            XCTAssertEqual(try XCTUnwrap(host.views(AndroidSwitchView.self).first).text, "Wi-Fi")
            let box = try XCTUnwrap(host.views(AndroidCheckBoxView.self).first)
            XCTAssertEqual(box.text, "AGREE")
            XCTAssertEqual(box.writtenTextColor, Color(hex: 0xFF0000).memberValue)
        }
    }
}
