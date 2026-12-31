// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitSheetMenuShortcutTests: XCTestCase {
    func testClosedButtonMenuTakesItsShortcutInASheet() throws {
        var chosen = 0
        let show = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            Text("Under").sheet(isPresented: show.projectedValue) {
                Menu("Actions") {
                    Button("Choose") { chosen += 1 }.keyboardShortcut("j")
                }
            }
        }
        defer { host.finish() }
        let sheet = try XCTUnwrap(host.windowsForTesting.first?.modalsForTesting.first?.window)
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
            windowNumber: sheet.windowNumber, context: nil, characters: "j",
            charactersIgnoringModifiers: "j", isARepeat: false, keyCode: 38))
        if let offered = AppKitWindow.offered(event) { _ = sheet.performKeyEquivalent(with: offered) }
        host.runtime.pump.turn()
        XCTAssertEqual(chosen, 1, "The front sheet's closed menu must receive its shortcut once")
    }

    /// Columns in a sheet with no stack show no top bar, so an action there takes no shortcut; a stack brings it both.
    func testColumnsInASheetWithNoStackOfferNoShortcut() throws {
        let bare = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            Text("Under").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                SidebarView {
                    Text("Folders")
                } detail: {
                    if bare.wrappedValue {
                        Text("Draft").toolbar { Button("Save") {}.keyboardShortcut("s") }
                    } else {
                        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                            Text("Draft").toolbar { Button("Save") {}.keyboardShortcut("s") }
                        } destination: { _ in
                            Text("Next")
                        }
                    }
                }
            }
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.runtime.tree.root?.first(type: .window))
        XCTAssertEqual(host.runtime.tree.presentedSheets(in: window).count, 1)
        XCTAssertNil(KeyboardShortcuts.target(of: KeyboardShortcut("s"), under: window), "no bar shows it")

        bare.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertNotNil(KeyboardShortcuts.target(of: KeyboardShortcut("s"), under: window), "a stack brings the bar it stands on")
    }
}
