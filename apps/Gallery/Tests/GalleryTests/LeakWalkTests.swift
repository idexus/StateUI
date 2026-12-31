// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Every sample visited and left, over the core and the host layer: what stands alive after the way back is what
// stood before the visit. A host's own suite proves its toolkit lets go of each view; this walk proves the gallery's
// pages, states and runs do.

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import GalleryUI

/// The gallery walked sample by sample, the live counts read back on each group's page.
@MainActor
final class LeakWalkTests: XCTestCase {
    /// EVERY SAMPLE, VISITED AND LEFT, LEAVES NOTHING ALIVE AND HANDS THE LIBRARY NOTHING IT CANNOT USE: the rendered
    /// elements, the runs, the movements awaited, the native halves and everything the runtime holds stand where
    /// they stood on the group's page before the visit, and the library says nothing during it (`Complaints`) - a
    /// sample's code is what an application writes. Each complaint is said once a process, so it is caught on the
    /// visit that first says it.
    func testEverySampleVisitedLeavesNothingAliveAndIsSaidNothingOf() async throws {
        let walk = Walk()
        var visited = 0
        var unopened: [String] = []
        var outlived: [String] = []
        var complained: [String] = []

        for group in Catalog(
            nav: Navigation(), appearance: SessionAppearance(), bar: WindowBarState(), log: WindowLog(),
            editors: WindowEditors()).groups {
            try walk.tap(handle("menu", group.title))
            // The group's page at rest: what launched the gallery moves for longer than a second.
            for _ in 0..<5 {
                await walk.settle()
                if !walk.alive.held.holdsClock { break }
            }
            let base = walk.alive
            XCTAssertFalse(base.held.holdsClock, "\(group.route) never came to rest")

            for sample in group.samples {
                let said = SaidOnce.shared.everySaid.count
                try walk.tap(handle("row", sample.title))
                await walk.settle()
                if walk.alive.elements <= base.elements { unopened.append("\(group.route)/\(sample.id)") }
                try walk.back()
                await walk.settle()
                visited += 1
                let after = walk.alive
                if after != base { outlived.append("\(group.route)/\(sample.id): \(base) -> \(after)") }
                let heard = SaidOnce.shared.everySaid.dropFirst(said)
                if !heard.isEmpty { complained.append("\(group.route)/\(sample.id): \(heard.joined(separator: " / "))") }
            }
        }

        XCTAssertGreaterThan(visited, 100, "the walk reached the gallery's samples")
        XCTAssertEqual(unopened, [], "a tap on these rows opened no page")
        XCTAssertEqual(outlived, [], "a sample left something alive behind it")
        XCTAssertEqual(complained, [], "a sample handed the library what it cannot use")
    }
}

/// What stands alive: the core's rendered elements, runs and movements awaited, the native halves, and what the
/// runtime holds.
private struct Alive: Equatable, CustomStringConvertible {
    let elements: Int
    let runs: Int
    let movements: Int
    let halves: Int
    let held: RuntimeHoldings

    var description: String {
        "elements \(elements), runs \(runs), movements \(movements), halves \(halves), \(held)"
    }
}

/// The gallery running over the core and the host layer on a clock wound by hand, its windows shown by the host
/// layer's own presentation and its native halves counted.
@MainActor
private final class Walk: RuntimeToolkit {
        var localClock: HostLocalClock { HostLocalClock { _ in 0 } }
    private(set) var runtime: HostRuntime!
    private let clock = WalkClock()
    private let roster = WindowRoster<ShownWindow>()
    fileprivate var halves = 0

    init() {
        GalleryApp.register()
        runtime = HostRuntime(
            clock: clock, reducesMotion: { false }, makeNative: { [unowned self] _ in WalkedHalf(self) },
            log: { _ in })
        runtime.toolkit = self
        runtime.connectWindow()
        runtime.pump.turn()
    }

    var alive: Alive {
        let tally = HostBoundary.tally
        return Alive(
            elements: tally.alive, runs: tally.runs, movements: MotionRun.open, halves: halves,
            held: runtime.holdings)
    }

    /// The user chooses the view the gallery names `identifier`: a button by its click - a row is one, showing
    /// content of its own - any other view by a tap.
    func tap(_ identifier: String) throws {
        let view = try XCTUnwrap(runtime.tree.root.flatMap { Self.find(identifier, in: $0) }, identifier)
        if view.type == .button { return view.send(ClickElementContract.clicked.token, [], in: runtime) }
        view.hear(.tap(run: 1), in: runtime)
    }

    /// The first view under `element`, itself first, the gallery names `identifier`.
    private static func find(_ identifier: String, in element: MountedElement) -> MountedElement? {
        if element.value(.accessibilityIdentifier)?.string == identifier { return element }
        for child in element.children {
            if let found = find(identifier, in: child) { return found }
        }
        return nil
    }

    /// The user goes back the way the window offers.
    func back() throws {
        let (window, shownWindow) = try XCTUnwrap(roster.windows.first)
        runtime.goBack(try XCTUnwrap(shownWindow.backNavigation, "no way back"), in: window)
    }

    /// A second of frames, each with its turn, and the UI thread's work run between them.
    func settle() async {
        for _ in 0..<60 {
            clock.time += 1_000 / 60
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
            await Task.yield()
        }
    }

    func presentRendered(touchedChrome: Bool) {
        guard touchedChrome else { return }
        roster.update(root: runtime.tree.root, make: { _ in ShownWindow() }, close: { _ in })
        for (window, shownWindow) in roster.windows { _ = shownWindow.show(window, in: runtime.sessionPhases) }
    }

    func presentFrame(movedChrome: Bool) {}

    /// Answers the act as every host answers what it cannot perform: a run awaiting it goes on, and ends.
    func perform(_ call: HostActCall) {
        if let completion = call.completion { runtime.core.fail(completion, reason: "the walk performs no act") }
    }
    func open(link address: String) {}
    func turn(_ toggle: MountedElement) {}
    func focus(_ element: MountedElement) {}
}

/// A native half with nothing behind it, counted while it stands.
@MainActor
private final class WalkedHalf: NativeElement {
    func measured(width: Double?, height: Double?) -> HostChildSize {
        HostChildSize(size: .zero, firstBaseline: nil)
    }
    private unowned let walk: Walk
    let presentsView = true

    init(_ walk: Walk) {
        self.walk = walk
        walk.halves += 1
    }

    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { false }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {}
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func configureLayoutMotion() {}
    func directionChanged() {}

    func deactivate() {
        walk.halves -= 1
    }
}

/// The clock a walk winds by hand.
@MainActor
private final class WalkClock: FrameClock {
    var time = 0.0
    var held = false
    var onFrame: ((Double) -> Void)?
    var now: () -> Double { { [unowned self] in time } }
}
