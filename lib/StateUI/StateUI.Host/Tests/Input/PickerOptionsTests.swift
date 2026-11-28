// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A picker is made as a menu unless the patch it is made from says segments or radio buttons.
@MainActor
final class PickerOptionsTests: XCTestCase {
    func testAPickerIsAMenuUnlessItSaysOtherwise() {
        var patch = HostPatch(id: .named("p"), type: .picker)
        XCTAssertEqual(PickerOptions.kind(made: patch), .menu, "nothing said")
        XCTAssertEqual(PickerOptions.kind(made: nil), .menu, "no patch")

        patch.properties = [PickerContract.kind.token: PickerKind.segmented.memberValue]
        XCTAssertEqual(PickerOptions.kind(made: patch), .segmented)
        patch.properties = [PickerContract.kind.token: PickerKind.radio.memberValue]
        XCTAssertEqual(PickerOptions.kind(made: patch), .radio)
    }
}
