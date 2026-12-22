// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A sheet closing in a window that draws its own sheets: kept, the application's no more, until the window says it went.

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Whether the sheet is presented, and what its button was told, fresh each test.
@MainActor
private enum Closing {
    static var shown = State(wrappedValue: true)
    static var taps = 0
}

private struct ClosingPage: View {
    var body: some View {
        Text("Beneath").sheet(isPresented: Closing.shown.projectedValue) {
            Button("Inside") { Closing.taps += 1 }.id("inside")
        }
    }
}

private struct ClosingApplication: Application {
    var body: some Scene { WindowGroup { ClosingPage() } }
}

@MainActor
final class ClosingSheetTests: XCTestCase {
    override func setUp() async throws {
        Closing.shown = State(wrappedValue: true)
        Closing.taps = 0
        ClosingApplication.register()
    }

    /// A running window, drawing its own sheets where `keeps` says so, and its sheet's page.
    private func running(keeps: Bool = true, reducesMotion: Bool = false) throws -> (HostRuntime, MountedElement) {
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { reducesMotion }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let window = try XCTUnwrap(runtime.tree.root?.first(type: .window))
        (window.native as? NoView)?.keepsClosingSheets = keeps
        XCTAssertEqual(runtime.tree.presentedSheets(in: window).count, 1)
        return (runtime, window)
    }

    /// A SHEET CLOSING IS KEPT FOR ITS WINDOW TO MOVE OUT: it is no presented sheet any more - no title, no way back,
    /// no shortcut of its own - and the application's no more, but its page stands for the window until the window
    /// says it went, and is released then.
    func testASheetClosingIsKeptUntilItsWindowSaysItWent() throws {
        let (runtime, window) = try running()
        let inside = try XCTUnwrap(runtime.tree.root?.first(id: .named("inside")))

        Closing.shown.wrappedValue = false
        runtime.pump.turn()
        XCTAssertEqual(runtime.tree.presentedSheets(in: window).count, 0, "presented no more")
        let closing = runtime.tree.closingSheets(in: window)
        XCTAssertEqual(closing.count, 1, "kept, closing")
        XCTAssertEqual(inside.lifecycle, .exiting, "the application's no more")

        try XCTUnwrap(closing.first).sheetWent()
        XCTAssertEqual(runtime.tree.closingSheets(in: window).count, 0, "gone once the window says so")
        XCTAssertEqual(inside.lifecycle, .released)
    }

    /// A SHEET KEPT CLOSING IS RELEASED BY THE WINDOW'S BUDGET where its window never says it went.
    func testASheetKeptClosingIsReleasedByTheWindowsBudget() throws {
        let (runtime, window) = try running()

        Closing.shown.wrappedValue = false
        runtime.pump.turn()
        XCTAssertEqual(runtime.tree.closingSheets(in: window).count, 1)
        runtime.tree.exits.expire(now: RetainedExits.timeLimit + 1)
        XCTAssertEqual(runtime.tree.closingSheets(in: window).count, 0, "let go past its time")
    }

    /// A SHEET CLOSES AT ONCE where the window's toolkit closes it itself, and for a user who asked for less motion.
    func testASheetClosesAtOnceWhereNothingMovesItOut() throws {
        for (keeps, reduces) in [(false, false), (true, true)] {
            Closing.shown = State(wrappedValue: true)
            ClosingApplication.register()
            let (runtime, window) = try running(keeps: keeps, reducesMotion: reduces)
            Closing.shown.wrappedValue = false
            runtime.pump.turn()
            XCTAssertEqual(runtime.tree.closingSheets(in: window).count, 0, "keeps \(keeps), less motion \(reduces)")
        }
    }

    /// A window that never acknowledges a closing sheet still releases it at the budget's end.
    func testAClosingSheetAloneBooksItsRelease() throws {
        let (runtime, window) = try running()
        let page = try XCTUnwrap(runtime.tree.presentedSheets(in: window).first)

        Closing.shown.wrappedValue = false
        runtime.pump.turn()
        runtime.displayCycle.hold()
        XCTAssertEqual(page.lifecycle, .exiting)
        XCTAssertEqual(runtime.tree.exits.count, 1)
        XCTAssertEqual(runtime.displayCycle.wake.time, RetainedExits.timeLimit,
                       "nothing will ask for the frame that expires this sheet")

        runtime.displayCycle.wake.fire()
        runtime.displayCycle.frame(now: RetainedExits.timeLimit + 1)
        XCTAssertEqual(page.lifecycle, .released)
        XCTAssertEqual(runtime.tree.exits.count, 0)
    }
}
