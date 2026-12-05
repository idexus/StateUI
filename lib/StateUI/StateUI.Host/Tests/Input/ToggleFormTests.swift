// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A toggle is made as the form its kind says, and as the host's own where it says the automatic one or none; a
/// form is read back as the kind it is, never the automatic one.
@MainActor
final class ToggleFormTests: XCTestCase {
    func testAToggleIsMadeAsItsKindOrTheHostsOwn() {
        var patch = HostPatch(id: .named("t"), type: .toggle)
        for platform in ToggleForm.allCases {
            XCTAssertEqual(ToggleForm(made: patch, platform: platform), platform, "nothing said")
            XCTAssertEqual(ToggleForm(made: nil, platform: platform), platform, "no patch")
        }

        patch.properties = [ToggleContract.kind.token: ToggleKind.automatic.memberValue]
        XCTAssertEqual(ToggleForm(made: patch, platform: .checkbox), .checkbox, "the automatic form, the host's own")
        XCTAssertEqual(ToggleForm(made: patch, platform: .switch), .switch)

        patch.properties = [ToggleContract.kind.token: ToggleKind.switch.memberValue]
        XCTAssertEqual(ToggleForm(made: patch, platform: .checkbox), .switch)
        patch.properties = [ToggleContract.kind.token: ToggleKind.checkbox.memberValue]
        XCTAssertEqual(ToggleForm(made: patch, platform: .switch), .checkbox)
    }

    func testAFormIsReadAsTheKindItIs() {
        XCTAssertEqual(ToggleForm.allCases.map(\.kind), [.switch, .checkbox])
        XCTAssertFalse(ToggleForm.allCases.map(\.kind).contains(.automatic))
    }

    /// A toggle's tint travels frame by frame in either form, as a check box's did: a host asks by its node type
    /// alone, and a switch that shows no tint of its own - AppKit's - is handed one it does not show.
    func testAToggleCarriesItsTintFrameByFrame() {
        XCTAssertTrue(TravelingProperties.presents(TintElementContract.tint.token, on: .toggle))
        XCTAssertTrue(TravelingProperties.presents(.opacity, on: .toggle))
        XCTAssertEqual(
            TravelingProperties.presents(TintElementContract.tint.token, on: .toggle),
            TravelingProperties.presents(TintElementContract.tint.token, on: .checkBox))
    }
}
