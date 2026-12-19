// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUILocalDropOwnerTests: XCTestCase {
    func testOnlyTheNearestTargetOffersMove() throws {
        try onUIThread {
            let outer = LocalDrag<Int>(), inner = LocalDrag<Int>()
            let host = WinUIRuntime.running(reducesMotion: true) {
                ZStack {
                    ZStack {
                        Button("Move") {}.dragValue(1, in: inner).id("source")
                    }
                    .width(100).height(80).onLocalDropUpdated(in: inner) { _ in }.id("inner")
                }
                .width(240).height(160).onLocalDropUpdated(in: outer) { _ in }.id("outer")
            }
            defer { host.finish() }
            host.layOut()
            let source = try XCTUnwrap(host.view(id: .named("source")))
            let own = try XCTUnwrap(host.view(id: .named("inner")))
            let other = try XCTUnwrap(host.view(id: .named("outer")))
            XCTAssertTrue(stateui_winui_offers_part_move(source.handle, own.handle))
            XCTAssertFalse(stateui_winui_offers_part_move(source.handle, other.handle))
        }
    }
}
