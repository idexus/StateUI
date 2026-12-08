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
        let said = Self.said(try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting)

        XCTAssertTrue(said.contains("A ~ B _ C"), said)
    }

    /// A sheet's bar is a window's toolbar too: its room the toolbar's own space, no group's space beside it.
    func testASheetsBarKeepsItsRoomAsTheWindowsDoes() throws {
        let host = AppKitRuntime.running {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Root").toolbar {
                        Button("A") {}
                        Spacer()
                        Button("B") {}
                    }
                } destination: { _ in Text("Pushed") }
            }
        }
        defer { host.finish() }
        let sheet = try XCTUnwrap(host.windowsForTesting.first?.modalsForTesting.first)
        let said = Self.said(sheet.toolbarForTesting)

        XCTAssertTrue(said.contains("A ~ B"), said)
    }

    /// The sidebar's part of the bar places room as the detail's does: the toolbar's own space between A and B.
    func testTheSidebarsPartKeepsItsRoomAsTheDetailsDoes() throws {
        let host = AppKitRuntime.running {
            SidebarView {
                Text("Side").toolbar {
                    Button("A") {}
                    Spacer()
                    Button("B") {}
                }
            } detail: {
                Text("Detail")
            }
        }
        defer { host.finish() }
        let said = Self.said(try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting)

        XCTAssertTrue(said.contains("A ~ B"), said)
    }

    /// The toolbar's items in order: `~` its flexible space, `_` its fixed space, else an item's label.
    private static func said(_ toolbar: AppKitWindowToolbar) -> String {
        toolbar.identifiersForTesting.map { id -> String in
            if id == .flexibleSpace { return "~" }
            if id == .space { return "_" }
            return toolbar.itemForTesting(id)?.label ?? ""
        }.joined(separator: " ")
    }
}
