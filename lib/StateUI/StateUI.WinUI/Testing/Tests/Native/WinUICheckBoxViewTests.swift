// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUICheckBoxViewTests: XCTestCase {
    /// A check box is the box and nothing else: it takes no caption's room.
    func testACheckBoxTakesItsBoxsRoomAlone() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack { Toggle(State(wrappedValue: true).projectedValue).kind(.checkbox) }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
            }
            let box = try XCTUnwrap(host.views(WinUICheckBoxView.self).first)

            XCTAssertLessThanOrEqual(box.frame.width, 32, "no wider than its box")
            XCTAssertGreaterThan(box.frame.width, 0)
        }
    }

    /// A toggle's button is named by its words as its picture comes and goes beside them: no text block the picture
    /// stood beside, gone, still names it.
    func testAToggleButtonIsNamedByItsWordsAsItsPictureComesAndGoes() throws {
        try onUIThread {
            let shows = State(wrappedValue: TextAndIconShown.automatic)
            let host = WinUIRuntime.running {
                VStack { Toggle("Lock", isOn: false).kind(.button).icon(.platform(.lock)).shows(shows.wrappedValue) }
            }
            let button = try XCTUnwrap(host.views(WinUIToggleButtonView.self).first)
            host.settle { button.automationWords.name == "Lock" }
            XCTAssertEqual(button.automationWords.name, "Lock", "beside its picture")
            for shown in [TextAndIconShown.textOnly, .iconOnly, .textAndIcon, .textOnly] {
                shows.wrappedValue = shown
                host.settle { button.automationWords.name == "Lock" }
                XCTAssertEqual(button.automationWords.name, "Lock", "\(shown)")
            }
        }
    }
}
