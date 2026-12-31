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
        patch.properties = [ToggleContract.kind.token: ToggleKind.button.memberValue]
        XCTAssertEqual(ToggleForm(made: patch, platform: .switch), .button, "a button said, a button made")
    }

    /// A switch and a box never have a button's box - its outline, shape and room - or the place of its picture, each
    /// said once for each of the two forms; the button's form is judged as its records say elsewhere.
    func testASwitchAndABoxNeverHaveTheButtonsOwn() {
        let records = HostRecord.toggleButtonsOwn(notPlanned: "words")
        let names = (BorderElementContract.members + IconPlacementElementContract.members + PaddingElementContract.members)
            .map(\.name)
        XCTAssertEqual(records.count, names.count * 2)
        for form in ["switch", "checkbox"] {
            let made = records.filter { $0.form == form }
            XCTAssertEqual(made.map(\.member).sorted(), names.sorted(), form)
            XCTAssertTrue(made.allSatisfy { $0.owner == ToggleContract.name && $0.judgment == .notPlanned(reason: "words") })
        }
        XCTAssertTrue(records.allSatisfy { $0.form != "button" }, "the button's form is none of them")
    }

    func testAFormIsReadAsTheKindItIs() {
        XCTAssertEqual(ToggleForm.allCases.map(\.kind), [.switch, .checkbox, .button])
        XCTAssertFalse(ToggleForm.allCases.map(\.kind).contains(.automatic))
    }

    /// A toggle's tint travels frame by frame in either form: a host asks by its node type alone, and a switch that
    /// shows no tint of its own - AppKit's - is handed one it does not show.
    func testAToggleCarriesItsTintFrameByFrame() {
        XCTAssertTrue(TravelingProperties.presents(TintElementContract.tint.token, on: .toggle))
        XCTAssertTrue(TravelingProperties.presents(.opacity, on: .toggle))
    }
}
