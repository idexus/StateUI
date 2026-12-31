// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// A running ring whose holder hides it paints nothing, whatever its own rule shows.
@MainActor
final class WebHiddenRingTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
    }

    func testMeasureOnlyHidesTheRunningRing() throws {
        let chosen = State(wrappedValue: 0)
        let host = WebRuntime.running {
            let index = chosen.wrappedValue
            return Layout([0, 1]) { item in
                if item == 0 { Spinner(true) } else { Text("Ready") }
            } placements: { context in
                context.subviews.indices.map { $0 == index ? Placement(context.bounds) : .measureOnly }
            }
            .width(120).height(50)
        }
        defer { host.finish() }
        let ring = "document.querySelector('.stateui-activity[data-running]')"
        for index in [0, 1, 0] {
            chosen.wrappedValue = index
            for _ in 0..<4 { host.step() }
            XCTAssertEqual(try WebBrowser.truth("\(ring).checkVisibility({ visibilityProperty: true })", on: 0),
                           index == 0, "Only the chosen variant may paint the ring")
        }
    }

    func testACoveredTabHidesItsRunningRing() throws {
        let host = WebRuntime.running {
            TabView([0, 1]) { tab in VStack { Spinner(true) }.pageTitle("Tab \(tab)") }
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }
        let rings = "[...document.querySelectorAll('.stateui-activity[data-running]')]"
        XCTAssertEqual(try WebBrowser.number("\(rings).length", on: 0), 2)
        XCTAssertEqual(try WebBrowser.number(
            "\(rings).filter(ring => ring.checkVisibility({ visibilityProperty: true })).length", on: 0), 1,
            "Only the shown tab may paint its ring")
    }
}
