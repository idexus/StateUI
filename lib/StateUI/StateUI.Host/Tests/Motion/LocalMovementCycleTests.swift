// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A movement sent to a view's property through its aim, through the real display cycle: the property travels
/// from where it stands on the frames of a wound clock, and its movement is answered as it ends.
@MainActor
final class LocalMovementCycleTests: XCTestCase {
    private let clock = WoundClock()
    private var reducesMotion = false
    private var animates = true
    private let linear = Motion.eased(.milliseconds(200), curve: .linear)
    private let width = VisualElementContract.width.token
    private let height = VisualElementContract.height.token

    /// The page mounted on a runtime whose views take their properties' movements, and its panel.
    private func mounted() throws -> (runtime: HostRuntime, model: Model, panel: MountedElement) {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(PanelApplication())
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { [unowned self] in reducesMotion },
            makeNative: { [unowned self] _ in
                let view = NoView()
                view.animatesProperties = animates
                return view
            },
            log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, model, try XCTUnwrap(runtime.tree.root?.first(type: .zStack)))
    }

    /// Winds the clock `frames` frames on, each presented, and answers the width the panel showed on each.
    private func frames(_ frames: Int, _ runtime: HostRuntime, _ panel: MountedElement) -> [Double] {
        (0..<frames).map { _ in
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
            return panel.number(width) ?? .nan
        }
    }

    /// Hands the runtime the whole tree again, as its pump does after a message that drifted.
    private func resync(_ runtime: HostRuntime, file: StaticString = #filePath, line: UInt = #line) {
        let whole = HostBoundary.render(baseline: 0)
        XCTAssertTrue(whole.complete, file: file, line: line)
        runtime.tree.stop(whole.stops)
        runtime.tree.intake.take(whole.root, generation: whole.generation) {
            runtime.tree.apply($0, complete: whole.complete)
        }
    }

    /// A MOVEMENT TRAVELS FROM WHERE THE PROPERTY STANDS AND REACHES ITS TARGET: frame for frame, never back, and
    /// its waiter hears `.reached(.animated)` once the last frame is shown - not before.
    func testAMovementTravelsAndReachesItsTarget() throws {
        let (runtime, model, panel) = try mounted()
        XCTAssertEqual(panel.number(width), 120)

        let run = try model.panel.move(\.width, to: 200, linear)
        runtime.pump.turn()
        let early = frames(6, runtime, panel)
        XCTAssertTrue(early.allSatisfy { $0 > 120 && $0 < 200 }, "it travels: \(early)")
        XCTAssertNil(run.outcome, "not there yet")

        let shown = early + frames(20, runtime, panel)
        XCTAssertEqual(shown, shown.sorted(), "it went back on its way")
        XCTAssertEqual(shown.last, 200)
        XCTAssertEqual(run.outcome, .reached(.animated))
    }

    /// A LATER MOVEMENT BENDS THE PROPERTY FROM WHERE IT STANDS, AT THE SPEED IT HAS: no frame jumps, the first is
    /// answered `.superseded`, the second reached.
    func testALaterMovementBendsFromWhereThePropertyStands() throws {
        let (runtime, model, panel) = try mounted()
        let first = try model.panel.move(\.width, to: 200, linear)
        runtime.pump.turn()
        let half = try XCTUnwrap(frames(6, runtime, panel).last)

        let second = try model.panel.move(\.width, to: 120, linear)
        runtime.pump.turn()
        let back = frames(30, runtime, panel)

        XCTAssertEqual(first.outcome, .superseded)
        let steps = zip([half] + back, back).map { abs($1 - $0) }
        XCTAssertLessThan(steps.max() ?? .infinity, 8, "it bends from \(half), a frame's way at a time: \(back.prefix(4))")
        XCTAssertEqual(back.last, 120)
        XCTAssertEqual(second.outcome, .reached(.animated))
    }

    /// A MOVEMENT STOPPED STANDS WHERE IT WAS SHOWN: answered `.stopped`, the frames after it move nothing, and a
    /// complete message afterwards leaves it there.
    func testAMovementStoppedStandsWhereItWasShown() throws {
        let (runtime, model, panel) = try mounted()
        let run = try model.panel.move(\.width, to: 200, linear)
        runtime.pump.turn()
        let half = try XCTUnwrap(frames(6, runtime, panel).last)

        try model.panel.stop(\.width)
        runtime.pump.turn()
        let after = frames(4, runtime, panel)

        XCTAssertEqual(run.outcome, .stopped)
        XCTAssertEqual(Set(after), [after[0]], "it moves no more: \(after)")
        XCTAssertTrue(after[0] >= half && after[0] < 200)

        resync(runtime)
        XCTAssertEqual(frames(2, runtime, panel).last, after[0], "the core holds where it stopped")
    }

    /// AN ELEMENT THAT LEAVES ENDS ITS MOVEMENT DETACHED, once.
    func testAnElementThatLeavesEndsItsMovementDetached() throws {
        let (runtime, model, panel) = try mounted()
        let run = try model.panel.move(\.width, to: 200, linear)
        runtime.pump.turn()
        _ = frames(6, runtime, panel)

        model.shown = false
        runtime.pump.turn()
        _ = frames(4, runtime, panel)

        XCTAssertEqual(run.outcome, .detached)
    }

    /// A DESCRIPTION THAT SAYS OTHERWISE TAKES THE PROPERTY FROM WHERE IT STANDS: the movement is answered
    /// `.superseded`, and the property goes on to what the description says.
    func testADescriptionThatSaysOtherwiseTakesThePropertyFromWhereItStands() throws {
        let (runtime, model, panel) = try mounted()
        let run = try model.panel.move(\.width, to: 200, linear)
        runtime.pump.turn()
        _ = frames(6, runtime, panel)

        model.width = 160
        runtime.pump.turn()
        let after = frames(30, runtime, panel)

        XCTAssertEqual(run.outcome, .superseded)
        XCTAssertEqual(after.last, 160)
    }

    /// A COMPLETE MESSAGE HALF WAY CUTS NOTHING SHORT: the element holds the target as the property's value, so
    /// the message naming it is no change.
    func testACompleteMessageHalfWayCutsNothingShort() throws {
        let (runtime, model, panel) = try mounted()
        let run = try model.panel.move(\.width, to: 200, linear)
        runtime.pump.turn()
        let before = frames(4, runtime, panel)

        resync(runtime)
        let next = frames(1, runtime, panel)
        XCTAssertNil(run.outcome, "named again on its way, it is not there yet")
        let after = next + frames(30, runtime, panel)

        XCTAssertNotEqual(after[0], 200, "the movement was cut short: \(before) then \(after.prefix(3))")
        XCTAssertEqual((before + after), (before + after).sorted())
        XCTAssertEqual(after.last, 200)
        XCTAssertEqual(run.outcome, .reached(.animated))
    }

    /// THE BODY BUILT AGAIN SAYING THE SAME WIDTH LEAVES THE MOVEMENT ALONE: it travels on, frame for frame, and
    /// arrives.
    func testTheBodyBuiltAgainSayingTheSameLeavesTheMovementAlone() throws {
        let (runtime, model, panel) = try mounted()
        let run = try model.panel.move(\.width, to: 200, linear)
        runtime.pump.turn()
        let before = frames(5, runtime, panel)

        model.caption = "Another word"
        runtime.pump.turn()
        let after = frames(30, runtime, panel)

        XCTAssertEqual(before + after, (before + after).sorted(), "it went back, or began again")
        XCTAssertTrue(after[0] > 120 && after[0] < 200, "it was cut short: \(after.prefix(3))")
        XCTAssertEqual(after.last, 200)
        XCTAssertEqual(run.outcome, .reached(.animated))
    }

    /// A MOVEMENT TO WHERE THE PROPERTY RESTS, FIRST HEARD OF IN A COMPLETE MESSAGE, IS THERE: the message names
    /// the value the element holds, nothing changes, and the waiter is answered all the same.
    func testAMovementToWhereThePropertyRestsHeardInACompleteMessageIsThere() throws {
        let (runtime, model, panel) = try mounted()
        try model.panel.move(\.width, to: 200, .none)
        runtime.pump.turn()
        XCTAssertEqual(frames(1, runtime, panel), [200])

        let run = try model.panel.move(\.width, to: 200, linear)
        resync(runtime)
        _ = frames(2, runtime, panel)

        XCTAssertEqual(run.outcome, .reached(.immediate(.alreadyAtDestination)))
    }

    /// WHY NOTHING TRAVELS IS SAID, the property put at its target at once: no motion, less motion asked for, there
    /// already, no value to start from, a view that takes no movement of it.
    func testAMovementThatDoesNotTravelSaysWhy() throws {
        var (runtime, model, panel) = try mounted()

        let none = try model.panel.move(\.width, to: 200, .none)
        runtime.pump.turn()
        XCTAssertEqual(frames(1, runtime, panel), [200])
        XCTAssertEqual(none.outcome, .reached(.immediate(.motionDisabled)))

        let there = try model.panel.move(\.width, to: 200, linear)
        runtime.pump.turn()
        _ = frames(1, runtime, panel)
        XCTAssertEqual(there.outcome, .reached(.immediate(.alreadyAtDestination)))

        let unstarted = try model.panel.move(\.height, to: 90, linear)
        runtime.pump.turn()
        _ = frames(1, runtime, panel)
        XCTAssertEqual(panel.number(height), 90, "a size nothing asked for is put there")
        XCTAssertEqual(unstarted.outcome, .reached(.immediate(.noStartingValue)))

        reducesMotion = true
        let reduced = try model.panel.move(\.width, to: 120, linear)
        runtime.pump.turn()
        XCTAssertEqual(frames(1, runtime, panel), [120])
        XCTAssertEqual(reduced.outcome, .reached(.immediate(.reducedMotion)))
        reducesMotion = false

        animates = false
        (runtime, model, panel) = try mounted()
        let unwalked = try model.panel.move(\.width, to: 200, linear)
        runtime.pump.turn()
        XCTAssertEqual(frames(1, runtime, panel), [200])
        XCTAssertEqual(unwalked.outcome, .reached(.immediate(.notInterpolated)))
    }
}

/// What the page under test shows, and the aim a test moves through.
@MainActor
private final class Model {
    @State var width = 120.0
    @State var shown = true
    @State var caption = "A property, carried"

    let panel = Aim(ZStack.self)
}

@MainActor private var held = Model()

private struct PanelApplication: Application {
    var body: some Scene { WindowGroup { PanelPage() } }
}

private struct PanelPage: View {
    var body: some View {
        let model = held

        VStack {
            if model.shown {
                ZStack { Text(model.caption) }
                    .width(model.width)
                    .aim(model.panel)
            }
        }
    }
}
