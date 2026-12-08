// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Which of a bar's buttons stand on a capsule, and where on it.
@MainActor
final class CapsulePlaceTests: XCTestCase {
    /// Every button of a group its author declared stands on one capsule - its first at the start, its last at the
    /// end, any between in the middle, one alone on the whole of it.
    func testADeclaredGroupStandsOnOneCapsule() {
        XCTAssertEqual(CapsulePlace.places(count: 2, standsAlone: false, on: .top), [.start, .end])
        XCTAssertEqual(CapsulePlace.places(count: 3, standsAlone: false, on: .top), [.start, .middle, .end])
        XCTAssertEqual(CapsulePlace.places(count: 1, standsAlone: false, on: .top), [.whole])
    }

    /// A lone item's own group stands bare.
    func testALoneItemStandsBare() {
        XCTAssertEqual(CapsulePlace.places(count: 1, standsAlone: true, on: .top), [.none])
    }

    /// AT A PAGE'S FOOT EVERY BUTTON STANDS BARE: the thin bar there draws no group's ground - its groups told by
    /// nearness alone - whatever the group; the top bar's as ever.
    func testAtAPagesFootEveryButtonStandsBare() {
        XCTAssertEqual(CapsulePlace.places(count: 3, standsAlone: false, on: .bottom), [.none, .none, .none])
        XCTAssertEqual(CapsulePlace.places(count: 1, standsAlone: false, on: .bottom), [.none], "a group of one")
        XCTAssertEqual(CapsulePlace.places(count: 1, standsAlone: true, on: .bottom), [.none])
        XCTAssertEqual(CapsulePlace.places(count: 2, standsAlone: false, on: .top), [.start, .end], "the top's")
    }

    /// A page's toolbar: the group it declares, of one, stands on a capsule; the item standing alone beside it,
    /// in the group StateUI stands it in, stands bare.
    func testTheGroupsOfAPagesToolbarAreToldApart() throws {
        ToolbarApplication.register()
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let page = try XCTUnwrap(runtime.tree.root?.first(type: .page))
        let groups = BarPart.groups(of: page.chromeActions.end)

        XCTAssertEqual(groups.map { CapsulePlace.places(of: $0, on: .top) }, [[.whole], [.none]])
    }
}

private struct ToolbarApplication: Application {
    var body: some Scene {
        WindowGroup {
            Text("Notes").pageTitle("Notes").toolbar {
                ToolbarGroup { Button("Save") }
                Button("Sort")
            }
        }
    }
}
