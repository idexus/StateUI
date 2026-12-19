// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A run of taps as the platform measures its double tap, where its toolkit counts none.
final class TapRunTests: XCTestCase {
    /// A tap soon after the last and near it carries the run on; one too late or too far starts one.
    func testATapSoonAndNearCarriesTheRunOn() {
        var run = TapRun(interval: .milliseconds(300), slop: 20)
        XCTAssertEqual(run.tapped(at: Point(x: 100, y: 100), time: .milliseconds(-5000)), 1, "from any start")
        XCTAssertEqual(run.tapped(at: Point(x: 110, y: 105), time: .milliseconds(-4800)), 2)
        XCTAssertEqual(run.tapped(at: Point(x: 112, y: 100), time: .milliseconds(-4550)), 3)
        XCTAssertEqual(run.tapped(at: Point(x: 112, y: 100), time: .milliseconds(-4100)), 1, "too late")
        XCTAssertEqual(run.tapped(at: Point(x: 200, y: 100), time: .milliseconds(-4000)), 1, "too far")
    }

    /// A run is the window's: a second tap at the same place in the window carries it on whichever view it lands
    /// on, and a tap in another window starts that window's own.
    @MainActor func testARunIsTheWindowsWhicheverViewATapLandsOn() throws {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([HostPatch(id: .named("first"), type: .window), HostPatch(id: .named("second"), type: .window)])
        runtime.tree.apply(root, complete: true)
        let tree = try XCTUnwrap(runtime.tree.root)
        let (first, second) = (try XCTUnwrap(tree.first(id: .named("first"))), try XCTUnwrap(tree.first(id: .named("second"))))
        let measured = TapRun(interval: .milliseconds(500), slop: 4)
        let at = Point(x: 40, y: 30)

        XCTAssertEqual(runtime.tapRuns.tapped(in: first, at: at, time: .milliseconds(100), measured: measured), 1)
        XCTAssertEqual(
            runtime.tapRuns.tapped(in: first, at: at, time: .milliseconds(300), measured: measured), 2,
            "the next tap there goes on with the run, the view under it another")
        XCTAssertEqual(
            runtime.tapRuns.tapped(in: second, at: at, time: .milliseconds(350), measured: measured), 1,
            "another window's run its own")
    }
}
