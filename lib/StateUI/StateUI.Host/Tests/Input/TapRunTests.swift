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

    /// A press that tapped nothing between two taps - let go off the view, or taken away - breaks their run.
    func testAPressThatTappedNothingBreaksTheRun() {
        var run = TapRun(interval: .milliseconds(300), slop: 20)
        XCTAssertEqual(run.tapped(at: Point(x: 10, y: 10), time: .milliseconds(0)), 1)
        run.tappedNothing()
        XCTAssertEqual(run.tapped(at: Point(x: 10, y: 10), time: .milliseconds(100)), 1, "after a press that tapped nothing")
        XCTAssertEqual(run.tapped(at: Point(x: 10, y: 10), time: .milliseconds(200)), 2)
    }

    /// A native clock that turned over between two taps - GTK's milliseconds wrap past 2^32, WinUI's relay's past
    /// 2^31 - starts a run, a whole second having passed: only time going forward carries a run on.
    func testAClockTurnedOverStartsARun() {
        let point = Point(x: 18, y: 27)
        for (before, after) in [(Int(Int32.max) - 500, Int(Int32.min) + 499), (Int(UInt32.max) - 500, 499)] {
            var run = TapRun(interval: .milliseconds(300), slop: 4)
            XCTAssertEqual(run.tapped(at: point, time: .milliseconds(before)), 1)
            XCTAssertEqual(run.tapped(at: point, time: .milliseconds(after)), 1, "a second passed as the clock turned")
            XCTAssertEqual(run.tapped(at: point, time: .milliseconds(after + 100)), 2)
        }
    }

    /// A window's run is measured as the platform measures its double click as each tap comes: a time or a distance
    /// the user changed while the window stood holds from the next tap.
    @MainActor func testAWindowsRunIsMeasuredAsEachTapComes() throws {
        let runtime = HostRuntime.still()
        runtime.tree.apply(HostPatch(id: .named("main"), type: .window), complete: true)
        let window = try XCTUnwrap(runtime.tree.root)
        let slow = TapRun(interval: .milliseconds(500), slop: 8)
        let fast = TapRun(interval: .milliseconds(150), slop: 2)
        func click(_ ms: Int, _ x: Double, _ measured: TapRun) -> Int {
            window.placeInRun(ofTapAt: Point(x: x, y: 1), time: .milliseconds(ms), measured: measured)
        }

        XCTAssertEqual(click(0, 0, slow), 1)
        XCTAssertEqual(click(400, 0, slow), 2)
        XCTAssertEqual(click(2000, 0, fast), 1)
        XCTAssertEqual(click(2300, 0, fast), 1, "the new time is 150 ms")
        XCTAssertEqual(click(4000, 0, fast), 1)
        XCTAssertEqual(click(4100, 5, fast), 1, "the new distance is two points")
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

        XCTAssertEqual(first.placeInRun(ofTapAt: at, time: .milliseconds(100), measured: measured), 1)
        XCTAssertEqual(
            first.placeInRun(ofTapAt: at, time: .milliseconds(300), measured: measured), 2,
            "the next tap there goes on with the run, the view under it another")
        XCTAssertEqual(
            second.placeInRun(ofTapAt: at, time: .milliseconds(350), measured: measured), 1,
            "another window's run its own")
    }
}
