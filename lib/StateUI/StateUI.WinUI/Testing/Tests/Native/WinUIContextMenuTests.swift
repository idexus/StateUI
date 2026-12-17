// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

/// Two stacks offering a menu a button empties, the second hearing taps too.
private struct MenuStacksPage: View {
    @State private var entries = ["Open"]

    var body: some View {
        let entries = $entries
        return VStack {
            HStack { Text("menu") }
                .width(200)
                .height(40)
                .contextMenu { entries.wrappedValue.map { Button($0).id($0) } }
            HStack { Text("tapped") }
                .width(200)
                .height(40)
                .onTapped {}
                .contextMenu { entries.wrappedValue.map { Button($0).id($0) } }
            Button("Empty") { entries.wrappedValue = [] }
        }
        .alignment(horizontal: .start, vertical: .top)
    }
}

final class WinUIContextMenuTests: XCTestCase {
    /// A stack offering a menu is hit where it draws nothing, so a right click past its words opens the menu; once the
    /// menu goes it is hit there still, as every layout is that lets no input through.
    func testAStackOfferingAMenuIsHitWhereItDrawsNothing() throws {
        try onUIThread {
            let host = WinUIRuntime.running { MenuStacksPage() }
            let stacks = host.views(WinUIStackView.self).filter { $0.menus == "Open" }
            XCTAssertEqual(stacks.count, 2)
            XCTAssertTrue(stacks[0].hits(190, 20))
            XCTAssertTrue(stacks[1].hits(190, 20))

            try XCTUnwrap(host.views(WinUIButtonView.self).first).invoke()
            host.settle { stacks[0].menus == "" }
            XCTAssertTrue(stacks[0].hits(190, 20), "no menu, nothing heard: a layout's empty space all the same")
            XCTAssertTrue(stacks[1].hits(190, 20), "still hearing taps")
        }
    }

    /// A menu's heading stands on Windows as the line parting its section - WinUI's menus head none - its words left
    /// out.
    func testAHeadingStandsAsTheLinePartingItsSection() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    Text("Row").contextMenu {
                        Button("Copy") {}
                        Text("Size")
                        Button("Fit") {}
                    }
                }
            }
            let offering = try XCTUnwrap(host.views(WinUIView.self).first { !$0.menus.isEmpty })
            XCTAssertEqual(offering.menus, "Copy;-;Fit")
        }
    }
}
