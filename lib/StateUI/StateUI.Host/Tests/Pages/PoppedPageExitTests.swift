// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A page popped from a stack whose view draws its own pages: kept as it leaves by the move that view gives it.

@_spi(Host) import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The stack's path, fresh each test.
@MainActor
private enum Popped {
    static var path = State<[Int]>(wrappedValue: [1, 2])
}

private struct PoppedPage: View {
    var body: some View {
        NavigationStack(Popped.path.projectedValue) {
            Text("Root")
        } destination: { number in
            Text("Page \(number)")
        }
    }
}

private struct PoppedApplication: Application {
    var body: some Scene { WindowGroup { PoppedPage() } }
}

/// The same stack declaring an action around its pages, which stays as they change.
private struct DeclaringPoppedPage: View {
    var body: some View {
        NavigationStack(Popped.path.projectedValue) {
            Text("Root")
        } destination: { number in
            Text("Page \(number)")
        }
        .toolbar { Button("Add") {} }
    }
}

private struct DeclaringPoppedApplication: Application {
    var body: some Scene { WindowGroup { DeclaringPoppedPage() } }
}

@MainActor
final class PoppedPageExitTests: XCTestCase {
    override func setUp() async throws {
        Popped.path = State(wrappedValue: [1, 2])
        PoppedApplication.register()
    }

    /// The stack of a running window whose view draws its own pages, fading one popped out over 160 milliseconds,
    /// on a clock the test winds.
    private func running(reducesMotion: Bool = false) throws -> (HostRuntime, WoundClock, MountedElement) {
        let clock = WoundClock()
        let runtime = HostRuntime(clock: clock, reducesMotion: { reducesMotion }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let stack = try XCTUnwrap(runtime.tree.root?.first(type: .navigationStack))
        let view = try XCTUnwrap(stack.native as? NoView)
        view.keepsExits = true
        var fade = HostTransitionEffect()
        fade.opacity = 0
        view.poppedPageExit = (fade, .eased(.milliseconds(160), curve: .linear))
        return (runtime, clock, stack)
    }

    /// `count` display frames, sixteen milliseconds apart.
    private func frames(_ count: Int, _ runtime: HostRuntime, _ clock: WoundClock) {
        for _ in 0..<count {
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
        }
    }

    /// A PAGE POPPED LEAVES BY ITS STACK'S MOVE, ALONE: the top page is kept as it goes, drawn on - the
    /// application's no more - and released as the move ends; a page popped with it from under it goes at once, as a
    /// pop is one move back however many pages go.
    func testAPagePoppedLeavesByItsStacksMoveAlone() throws {
        let (runtime, clock, stack) = try running()
        let pages = stack.arrangedChildren
        XCTAssertEqual(pages.count, 3)
        let (under, top) = (pages[1], pages[2])

        Popped.path.wrappedValue = []
        runtime.pump.turn()
        XCTAssertEqual(stack.arrangedChildren.count, 1, "the root alone arranged")
        XCTAssertEqual(top.lifecycle, .exiting, "the top page kept as it leaves")
        XCTAssertTrue(stack.presentedChildren.contains { $0 === top }, "and drawn on")
        XCTAssertNotEqual(under.lifecycle, .exiting, "the page under it gone at once")
        XCTAssertFalse(stack.presentedChildren.contains { $0 === under })

        frames(20, runtime, clock)
        XCTAssertFalse(stack.presentedChildren.contains { $0 === top }, "released as its move ended")
    }

    /// A PAGE POPPED FROM A STACK DECLARING SOMETHING AROUND ITS PAGES LEAVES BY ITS MOVE ALL THE SAME: a stack's
    /// path is its pages, and what it declares around them - held after them - stays as they change.
    func testAPagePoppedFromAStackDeclaringAroundItsPagesLeavesByItsMove() throws {
        DeclaringPoppedApplication.register()
        let (runtime, clock, stack) = try running()
        XCTAssertFalse(stack.slots.isEmpty, "the stack holds its declaration after its pages")
        let top = try XCTUnwrap(stack.arrangedChildren.last)

        Popped.path.wrappedValue = [1]
        runtime.pump.turn()
        XCTAssertEqual(top.lifecycle, .exiting, "the top page kept as it leaves")
        XCTAssertTrue(stack.presentedChildren.contains { $0 === top }, "and drawn on")
        XCTAssertFalse(stack.slots.isEmpty, "the declaration stays")
        frames(20, runtime, clock)
        XCTAssertFalse(stack.presentedChildren.contains { $0 === top }, "released as its move ended")
    }

    /// A PAGE POPPED OUT AT AN EDGE GOES AS FAR AS ITS STACK IS WIDE: no layout places a stack's page, which fills its
    /// stack's room, so the move out of it is the stack's width - nothing at all, read off a place nobody gave it.
    func testAPagePoppedOutAtAnEdgeGoesAsFarAsItsStackIsWide() throws {
        let (runtime, clock, stack) = try running()
        let view = try XCTUnwrap(stack.native as? NoView)
        view.frame = [0, 0, 390, 800, 0, 0, 0, 0]
        var slide = HostTransitionEffect()
        slide.outside = .right
        view.poppedPageExit = (slide, .eased(.milliseconds(160), curve: .linear))
        let top = try XCTUnwrap(stack.arrangedChildren.last)

        Popped.path.wrappedValue = [1]
        runtime.pump.turn()
        XCTAssertEqual(top.lifecycle, .exiting, "kept as it slides out")
        frames(5, runtime, clock)
        let moved = runtime.tree.presentedPropertyValue(mount: top.mount, property: .translationX)?.number ?? 0
        XCTAssertGreaterThan(moved, 0, "on its way to the trailing edge")
        XCTAssertLessThanOrEqual(moved, 390)
        frames(20, runtime, clock)
        XCTAssertFalse(stack.presentedChildren.contains { $0 === top }, "out, and released")
    }

    /// A USER WHO ASKED FOR LESS MOTION SEES A POPPED PAGE GO AT ONCE, as no change of a stack moves for them.
    func testAPagePoppedGoesAtOnceForLessMotion() throws {
        let (runtime, _, stack) = try running(reducesMotion: true)
        let top = try XCTUnwrap(stack.arrangedChildren.last)

        Popped.path.wrappedValue = [1]
        runtime.pump.turn()
        XCTAssertNotEqual(top.lifecycle, .exiting)
        XCTAssertFalse(stack.presentedChildren.contains { $0 === top })
    }

    /// A PAGE PUSHED OVER STAYS, AND ONE REPLACED GOES AT ONCE: only a pop moves a page out.
    func testOnlyAPopMovesAPageOut() throws {
        let (runtime, _, stack) = try running()
        let top = try XCTUnwrap(stack.arrangedChildren.last)

        Popped.path.wrappedValue = [1, 3]
        runtime.pump.turn()
        XCTAssertNotEqual(top.lifecycle, .exiting, "replaced, not popped")
        XCTAssertFalse(stack.presentedChildren.contains { $0 === top })
    }
}
