// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension ViewFamily {
    /// What a hand does to a number its view's interaction names, on a placement layout: it rests on a snap, a throw
    /// carries it on, a wheel's notch steps it, a program's write takes it, a hand across its way leaves it, and two
    /// fingers spread and turn it.
    @MainActor
    static var layoutUnderTheHand: [ConformanceCase] {
        [
            ConformanceCase("PlacementLayout.theHandMovesTheRunAndRestsItOnTheNearestTarget", proves: [
                VerdictSubject(ViewContract.interaction, on: PlacementLayoutContract.self),
            ]) { s in
                let (clock, phase) = (DriverClock(), State(wrappedValue: 0.0))
                let layout = try HandLayouts.hand(s, clock: clock, phase: phase)

                // 140 points to the left is 1.4 targets on: let go still, it rests on the nearest.
                try s.perform(.sweep(by: Point(x: -140, y: 0), velocity: .zero), on: layout)
                s.frames(of: clock, until: 1_600)

                s.expect(phase.wrappedValue, 1, "the target nearest where the hand let it go")
            },
            ConformanceCase("PlacementLayout.aThrowGoesOnToTheTargetNearestWhereItWouldEnd", proves: [
                VerdictSubject(ViewContract.interaction, on: PlacementLayoutContract.self),
            ]) { s in
                let (clock, phase) = (DriverClock(), State(wrappedValue: 0.0))
                let layout = try HandLayouts.hand(s, clock: clock, phase: phase)

                // Let go at 2,250 points a second, 22.5 targets a second, the throw carries it three targets on.
                try s.perform(.sweep(by: Point(x: -10, y: 0), velocity: Point(x: -2_250, y: 0)), on: layout)
                s.frames(of: clock, until: 1_600)

                s.expect(phase.wrappedValue, 3, "not the nearest to where the hand let go, but to where the throw ends")
            },
            ConformanceCase("PlacementLayout.aThrowGoesOnAsThePhasesMovement", proves: [
                VerdictSubject(ViewContract.interaction, on: PlacementLayoutContract.self),
            ]) { s in
                let (clock, phase, sampled) = (DriverClock(), State(wrappedValue: 0.0), Received<MotionSample<Double>>())
                let layout = try HandLayouts.hand(s, clock: clock, phase: phase, sampled: sampled)

                try s.perform(.sweep(by: Point(x: -10, y: 0), velocity: Point(x: -2_250, y: 0)), on: layout)
                // Each frame read as the host animates it: on its way to the target named already, going on.
                var (fastest, onItsWay) = (0.0, false)
                while clock.now < 1_600 {
                    clock.now += 16
                    s.frame()
                    guard let sample = sampled.values.last else { continue }

                    fastest = max(fastest, sample.velocity)
                    if phase.wrappedValue == 3, sample.value > 0.1, sample.value < 3 { onItsWay = true }
                }
                s.expect(fastest > 0, true, "going on, as the host animates the phase")
                s.expect(onItsWay, true, "on its way to the target it named")
                s.expect(sampled.values.last?.value, 3, "on its target")
                s.expect(sampled.values.last?.velocity, 0, "at rest")
            },
            ConformanceCase("PlacementLayout.aWheelsNotchStepsTheRunToTheNextTarget", proves: [
                VerdictSubject(ViewContract.interaction, on: PlacementLayoutContract.self),
            ]) { s in
                let (clock, phase) = (DriverClock(), State(wrappedValue: 0.0))
                let layout = try HandLayouts.hand(s, clock: clock, phase: phase)

                // A notch is a step, however far a target stands: one on, then two more.
                try s.perform(.notch(by: Point(x: -1, y: 0)), on: layout)
                s.frames(of: clock, until: 800)
                s.expect(phase.wrappedValue, 1, "the next target")

                try s.perform(.notch(by: Point(x: -2, y: 0)), on: layout)
                s.frames(of: clock, until: 1_600)
                s.expect(phase.wrappedValue, 3, "a target a notch")
            },
            ConformanceCase("PlacementLayout.aProgramsWriteTakesTheRunFromTheHand", proves: [
                VerdictSubject(ViewContract.interaction, on: PlacementLayoutContract.self),
            ]) { s in
                let (clock, phase, sampled) = (DriverClock(), State(wrappedValue: 0.0), Received<MotionSample<Double>>())
                let layout = try HandLayouts.hand(s, clock: clock, phase: phase, sampled: sampled)

                // The hand takes the run and holds it 0.4 targets on, bound for the first.
                try s.perform(.pressDown(at: Point(x: 60, y: 10)), on: layout)
                try s.perform(.drag(to: Point(x: 20, y: 10)), on: layout)
                s.frames(of: clock, until: clock.now + 48)
                s.expect(phase.wrappedValue, 0, "under the hand, bound for the nearest target")

                // The program sends it to the fifth: the hand's gesture ends there, whatever it says after.
                phase.wrappedValue = 4
                s.frames(of: clock, until: clock.now + 48)
                try s.perform(.drag(to: Point(x: 90, y: 10)), on: layout)
                s.frames(of: clock, until: clock.now + 48)
                try s.perform(.lift(at: Point(x: 90, y: 10)), on: layout)
                s.frames(of: clock, until: clock.now + 1_600)

                s.expect(phase.wrappedValue, 4, "where the program sent it")
                s.expect(sampled.values.last?.value, 4, "and standing there")
            },
            ConformanceCase("PlacementLayout.aHandAcrossItsAxisLeavesTheRun", proves: [
                VerdictSubject(ViewContract.interaction, on: PlacementLayoutContract.self),
            ]) { s in
                let (clock, phase) = (DriverClock(), State(wrappedValue: 0.0))
                let layout = try HandLayouts.hand(s, clock: clock, phase: phase)

                try s.perform(.sweep(by: Point(x: 0, y: -140), velocity: Point(x: 0, y: -600)), on: layout)
                s.frames(of: clock, until: 1_600)

                s.expect(phase.wrappedValue, 0, "a hand moving down is not the run's, which moves across")
            },
            ConformanceCase("PlacementLayout.aPanMovesTheRunEveryWayAndRestsOnTheNearestSquare", proves: [
                VerdictSubject(ViewContract.interaction, on: PlacementLayoutContract.self),
            ]) { s in
                let (clock, square) = (DriverClock(), State(wrappedValue: HandLayouts.Square()))
                let layout = try HandLayouts.pan(s, clock: clock, square: square)

                // 140 points to the left and 60 up are 1.4 squares on across and 0.6 down: let go still, the nearest.
                try s.perform(.sweep(by: Point(x: -140, y: -60), velocity: .zero), on: layout)
                s.frames(of: clock, until: clock.now + 1_600)
                s.expect(square.wrappedValue, HandLayouts.Square(x: 1, y: 1), "both axes on the square nearest")
            },
            ConformanceCase("PlacementLayout.twoFingersSpreadTheMagnification", proves: [
                VerdictSubject(ViewContract.interaction, on: PlacementLayoutContract.self),
            ]) { s in
                let (clock, phase) = (DriverClock(), State(wrappedValue: 1.0))
                let layout = try HandLayouts.fingers(s, clock: clock, phase: phase, gesture: .magnification)

                try s.perform(.pinch(scale: 2, at: Point(x: 0.5, y: 0.5)), on: layout)
                s.frames(of: clock, until: clock.now + 1_000)
                s.expect(phase.wrappedValue, 2, "spread to twice their distance: twice the size")

                // To the ends, so a lift at the driver's speed rests where a still one does.
                try s.perform(.pinch(scale: 0.25, at: Point(x: 0.5, y: 0.5)), on: layout)
                s.frames(of: clock, until: clock.now + 1_000)
                s.expect(phase.wrappedValue, 0.5, "and pinched in to a quarter: the smallest")
            },
            ConformanceCase("PlacementLayout.twoFingersTurnTheRotation", proves: [
                VerdictSubject(ViewContract.interaction, on: PlacementLayoutContract.self),
            ]) { s in
                let (clock, phase) = (DriverClock(), State(wrappedValue: 1.0))
                let layout = try HandLayouts.fingers(s, clock: clock, phase: phase, gesture: .rotation(degreesPerUnit: 90))

                try s.perform(.rotate(degrees: 90, at: Point(x: 0.5, y: 0.5)), on: layout)
                s.frames(of: clock, until: clock.now + 1_000)
                s.expect(phase.wrappedValue, 2, "a quarter turn clockwise: a unit on")

                try s.perform(.rotate(degrees: -180, at: Point(x: 0.5, y: 0.5)), on: layout)
                s.frames(of: clock, until: clock.now + 1_000)
                s.expect(phase.wrappedValue, 0.5, "and back the other way, to the lowest")
            },
        ]
    }
}
