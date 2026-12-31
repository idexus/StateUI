// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A view taking a tap a run - an item a layout opens - on a host counting a pointer's clicks in runs: its tap is the
/// first of the run, told at once, and a press that ended with no tap of its own takes it; on a host of touch every
/// press taps.
@MainActor
final class TakesOneTapPerRunTests: XCTestCase {
    private let size = Size(width: 100, height: 40)

    override func tearDown() async throws {
        HostBoundary.setRealization(HostRealization())
    }

    /// THE FIRST CLICK OF A RUN TAPS AT ONCE, nothing waiting for a second, and the second taps no more: the press's
    /// own tap is the run's.
    func testTheFirstClickOfARunTapsAtOnceAndTheSecondNoMore() throws {
        let (runtime, cell) = try running(countingClicks: true)
        XCTAssertTrue(cell.countsTapRuns)

        click(cell, run: 1, in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(taps, 1, "told with the click, in the same turn: nothing waits for a double-click")
        click(cell, run: 2, in: runtime)
        settle(runtime)
        XCTAssertEqual(taps, 1, "the second click of the run is no tap")
        click(cell, run: 1, in: runtime)
        settle(runtime)
        XCTAssertEqual(taps, 2, "a new run taps again")
    }

    /// A PRESS ENDING WITH NO TAP OF ITS OWN TAKES THE RUN'S: let go away from the view, or taken - by a hand, a
    /// scroll - the click its host tells after it taps nothing.
    func testAPressEndingWithNoTapOfItsOwnTakesTheRunsTap() throws {
        let (runtime, cell) = try running(countingClicks: true)

        cell.hear(.press(.began, at: Point(x: 50, y: 20), size: size, byFinger: false), in: runtime)
        cell.hear(.press(.ended, at: Point(x: 50, y: 300), size: size, byFinger: false), in: runtime)
        cell.hear(.tap(run: 1), in: runtime)
        settle(runtime)
        XCTAssertEqual(taps, 0, "let go away: no tap")

        cell.hear(.press(.began, at: Point(x: 50, y: 20), size: size, byFinger: false), in: runtime)
        cell.hear(.press(.cancelled, at: Point(x: 50, y: 20), size: size, byFinger: false), in: runtime)
        cell.hear(.tap(run: 1), in: runtime)
        settle(runtime)
        XCTAssertEqual(taps, 0, "taken: no tap")

        click(cell, run: 1, in: runtime)
        settle(runtime)
        XCTAssertEqual(taps, 1, "a press let go over it taps again")
    }

    /// A TAP NO POINTER MADE IS NEVER TAKEN: a press let go away from the view takes the click its host counts, not
    /// the keyboard's or a screen reader's tap after it.
    func testATapNoPointerMadeIsNeverTaken() throws {
        let (runtime, cell) = try running(countingClicks: true)

        cell.hear(.press(.began, at: Point(x: 50, y: 20), size: size, byFinger: false), in: runtime)
        cell.hear(.press(.ended, at: Point(x: 50, y: 300), size: size, byFinger: false), in: runtime)
        cell.hear(.tap(run: 0), in: runtime)
        settle(runtime)

        XCTAssertEqual(taps, 1, "the keyboard's tap")
    }

    /// A CLICK TOLD BEFORE ITS PRESS ENDS TAPS ONCE: a toolkit may tell the run first and the press's end after it.
    func testAClickToldBeforeItsPressEndsTapsOnce() throws {
        let (runtime, cell) = try running(countingClicks: true)

        cell.hear(.press(.began, at: Point(x: 50, y: 20), size: size, byFinger: false), in: runtime)
        cell.hear(.tap(run: 1), in: runtime)
        cell.hear(.press(.ended, at: Point(x: 50, y: 20), size: size, byFinger: false), in: runtime)
        settle(runtime)

        XCTAssertEqual(taps, 1)
    }

    /// ON A HOST OF TOUCH EVERY PRESS TAPS: a touch's tap starts its own run, and the host counts none.
    func testOnAHostOfTouchEveryPressTaps() throws {
        let (runtime, cell) = try running(countingClicks: false)
        XCTAssertFalse(cell.countsTapRuns)

        for _ in 0..<2 {
            cell.hear(.press(.began, at: Point(x: 50, y: 20), size: size, byFinger: true), in: runtime)
            cell.hear(.press(.ended, at: Point(x: 50, y: 20), size: size, byFinger: true), in: runtime)
        }
        settle(runtime)

        XCTAssertEqual(taps, 2)
    }

    /// A VIEW TAKING EVERY TAP KEEPS ITS PRESS'S: a press let go away takes nothing from the tap assistive technology
    /// makes after it.
    func testAViewTakingEveryTapKeepsItsPresss() throws {
        let (runtime, row) = try running(countingClicks: true, id: "row")
        XCTAssertFalse(row.countsTapRuns)

        row.hear(.press(.began, at: Point(x: 50, y: 20), size: size, byFinger: false), in: runtime)
        row.hear(.press(.ended, at: Point(x: 50, y: 300), size: size, byFinger: false), in: runtime)
        row.hear(.tap(run: 0), in: runtime)
        settle(runtime)

        XCTAssertEqual(taps, 1, "assistive technology's tap")
    }

    /// A click, the `run`th of its run: its press down and let go over the view, then the run its host counts.
    private func click(_ element: MountedElement, run: Int, in runtime: HostRuntime) {
        element.hear(.press(.began, at: Point(x: 50, y: 20), size: size, byFinger: false), in: runtime)
        element.hear(.press(.ended, at: Point(x: 50, y: 20), size: size, byFinger: false), in: runtime)
        element.hear(.tap(run: run), in: runtime)
    }

    private func settle(_ runtime: HostRuntime) {
        for _ in 0..<5 { runtime.pump.turn() }
    }

    private func running(countingClicks: Bool, id: String = "cell") throws -> (HostRuntime, MountedElement) {
        taps = 0
        // The cells stand in stacks: what the shared machinery realizes, it realizes on the elements registered.
        let registry = Registry<AnyObject>()
        registry.add(ZStackContract.self, madeByHost: NoView.self) { _ in }
        if countingClicks { registry.everyElementTakesOneTapPerRun() }
        HostBoundary.setRealization(registry.realization)
        Renderer.shared.setApplication(CellApplication())
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, try XCTUnwrap(runtime.tree.root?.first(id: .named(id))))
    }
}

private struct CellApplication: Application {
    var body: some Scene {
        WindowGroup {
            VStack {
                ZStack { Text("Cell") }.onTapped { @MainActor in taps += 1 }.takesOneTapPerRun().id("cell")
                ZStack { Text("Row") }.onTapped { @MainActor in taps += 1 }.id("row")
            }
        }
    }
}

@MainActor private var taps = 0
