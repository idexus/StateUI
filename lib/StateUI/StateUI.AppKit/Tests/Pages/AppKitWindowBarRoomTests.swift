// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) import StateUI
@testable import StateUIAppKit
import XCTest

/// Room on a window's toolbar: AppKit's own flexible and fixed space, with no space of a group's beside it.
@MainActor
final class AppKitWindowBarRoomTests: XCTestCase {
    /// ROOM IS THE TOOLBAR'S OWN SPACE: flexible room `.flexibleSpace`, fixed room `.space`, neither beside a group's
    /// space - the bar reads A, room, B, fixed room, C.
    func testRoomIsTheToolbarsOwnSpace() throws {
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").toolbar {
                    Button("A") {}
                    Spacer()
                    Button("B") {}
                    Spacer().width(12)
                    Button("C") {}
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let toolbar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
        let said = toolbar.identifiersForTesting.map { id -> String in
            if id == .flexibleSpace { return "~" }
            if id == .space { return "_" }
            return toolbar.itemForTesting(id)?.label ?? ""
        }.joined(separator: " ")

        XCTAssertTrue(said.contains("A ~ B _ C"), said)
    }
}
