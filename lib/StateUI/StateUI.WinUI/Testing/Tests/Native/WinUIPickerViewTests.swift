// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUIPickerViewTests: XCTestCase {
    /// A segment row that left the tree is nobody's to select in: assistive technology still holding one of its
    /// segments selects through it, the selection reaches no state, and the window goes on.
    func testASegmentHeldAfterItsRowLeftSelectsNothing() throws {
        try onUIThread {
            let shown = State(wrappedValue: true)
            let mode = State(wrappedValue: "Stays")
            let host = WinUIRuntime.running {
                VStack {
                    if shown.wrappedValue {
                        Picker(["Stays", "Follows"], selection: mode.projectedValue).kind(.segmented)
                    }
                    Button("Hide") { shown.wrappedValue = false }
                }
            }
            let picker = try XCTUnwrap(host.views(WinUIPickerView.self).first)
            let peer = try XCTUnwrap(stateui_winui_segment_peer(picker.handle, 1))
            defer { stateui_winui_release(peer) }

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            _ = host.runtime.core.runJobs()
            host.settle { host.views(WinUIPickerView.self).isEmpty }
            XCTAssertTrue(host.views(WinUIPickerView.self).isEmpty, "the row left")

            _ = stateui_winui_peer_select(peer)
            WinUITestHost.pump(0.5)

            XCTAssertEqual(mode.wrappedValue, "Stays")
        }
    }

    /// The field's picture and words stand together at its start, where WinUI's own words do, on whichever side of them the
    /// picture is.
    func testAFieldsPictureAndWordsStandAtItsStart() throws {
        try onUIThread {
            let side = State(wrappedValue: IconSide.automatic)
            let host = WinUIRuntime.running {
                VStack {
                    Picker(["Home", "Search"], selection: State(wrappedValue: "Home").projectedValue) {
                        Label($0, icon: .home).iconSide(side.projectedValue)
                    }
                    .width(400)
                }
            }
            let picker = try XCTUnwrap(host.views(WinUIPickerView.self).first)
            for next in IconSide.allCases {
                side.wrappedValue = next
                _ = host.runtime.core.runJobs()
                let edge = { Double(picker.eachOption("edge")[0]) }
                host.settle { edge() != nil && picker.eachOption("side")[0] == "\(IconSide.standing(next).rawValue)" }
                WinUITestHost.pump(0.1)
                XCTAssertLessThan(try XCTUnwrap(edge(), "\(next)"), 120, "\(next)")
            }
        }
    }

    /// The options read back as the picker holds them, each whole: an empty caption first, and one with a line feed
    /// in it, in every kind.
    func testThePickersOptionsReadBackWhole() throws {
        try onUIThread {
            let options = ["", "a\nb", "c"]
            for kind in PickerKind.allCases {
                let selected = State(wrappedValue: "c")
                let host = WinUIRuntime.running { Picker(options, selection: selected.projectedValue).kind(kind) }
                let picker = try XCTUnwrap(host.views(WinUIPickerView.self).first)
                host.settle { picker.options.count == options.count }
                XCTAssertEqual(picker.options, options, "\(kind)")
            }
        }
    }
}
