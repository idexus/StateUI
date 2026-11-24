// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// The transitions a patch describes: a value moves only within one shape,
/// and lands exactly.
@MainActor
final class DescribedMotionTests: XCTestCase {
    @MainActor
    func testAStructuredBrushMovesOnlyInsideItsStableShape() throws {
        let animator = Animator()
        let described = DescribedMotion(animator: animator)
        let key = DescribedKey(mount: 1, property: .fill)
        let source = HostValue.values([
            .enumeration(2),
            .numbers([0, 0, 1, 0]),
            .number(0), .color(red: 0, green: 0, blue: 0, alpha: 255),
            .number(1), .color(red: 255, green: 255, blue: 255, alpha: 255),
        ])
        let target = HostValue.values([
            .enumeration(2),
            .numbers([0, 1, 1, 1]),
            .number(0.2), .color(red: 255, green: 0, blue: 0, alpha: 255),
            .number(0.8), .color(red: 0, green: 0, blue: 255, alpha: 255),
        ])

        described.receive(
            key: key,
            standing: source,
            target: target,
            motion: .eased(.milliseconds(200), curve: .linear),
            now: 0,
            reducesMotion: false)
        XCTAssertEqual(described.presentedValue(for: key), source)

        described.follow(animator.advance(to: 100))
        XCTAssertEqual(described.takeOutputs().last?.value, .values([
            .enumeration(2),
            .numbers([0, 0.5, 1, 0.5]),
            .number(0.1), .color(red: 128, green: 0, blue: 0, alpha: 255),
            .number(0.9), .color(red: 128, green: 128, blue: 255, alpha: 255),
        ]))
    }

    @MainActor
    func testChangingAStructuredBrushShapeSnapsInsteadOfInventingAnIntermediate() {
        let animator = Animator()
        let described = DescribedMotion(animator: animator)
        let key = DescribedKey(mount: 1, property: .fill)
        let linear = HostValue.values([
            .enumeration(2),
            .numbers([0, 0, 1, 1]),
            .number(0), .color(red: 0, green: 0, blue: 0, alpha: 255),
        ])
        let solid = HostValue.values([
            .enumeration(1),
            .color(red: 255, green: 255, blue: 255, alpha: 255),
        ])

        described.receive(
            key: key,
            standing: linear,
            target: solid,
            motion: .eased(.milliseconds(200), curve: .linear),
            now: 0,
            reducesMotion: false)

        XCTAssertNil(described.presentedValue(for: key))
        XCTAssertFalse(described.isActive)
    }

    /// `background` is one property whichever it carries: two colors on it
    /// move as colors, and a color never blends into a brush.
    @MainActor
    func testAColorBackgroundMovesAsAColorAndSnapsToABrush() {
        let animator = Animator()
        let described = DescribedMotion(animator: animator)
        let color = DescribedKey(mount: 1, property: .background)
        let black = HostValue.color(red: 0, green: 0, blue: 0, alpha: 255)

        described.receive(
            key: color,
            standing: black,
            target: .color(red: 255, green: 255, blue: 255, alpha: 255),
            motion: .eased(.milliseconds(200), curve: .linear),
            now: 0,
            reducesMotion: false)

        described.follow(animator.advance(to: 100))
        XCTAssertEqual(described.takeOutputs().last?.value,
                       .color(red: 128, green: 128, blue: 128, alpha: 255))

        let brush = DescribedKey(mount: 2, property: .background)
        described.receive(
            key: brush,
            standing: black,
            target: .values([.enumeration(1), .color(red: 255, green: 0, blue: 0, alpha: 255)]),
            motion: .eased(.milliseconds(200), curve: .linear),
            now: 100,
            reducesMotion: false)

        XCTAssertNil(described.presentedValue(for: brush))
    }

    /// A property sent somewhere new mid-animation starts again from where it stands, at the speed it has; the
    /// animation it cut short ends once, there, and the new one lands exactly where it was sent.
    @MainActor
    func testARetargetedPropertyBendsFromWhereItStandsAndLandsItsFirstOnce() throws {
        let animator = Animator()
        let described = DescribedMotion(animator: animator)
        let key = DescribedKey(mount: 1, property: .opacity)
        var firstEnded = 0
        var secondEnded = 0
        described.receive(
            key: key, standing: .number(0), target: .number(1), motion: .eased(.milliseconds(200), curve: .linear),
            landed: { firstEnded += 1 }, now: 0, reducesMotion: false)
        described.follow(animator.advance(to: 100))
        _ = described.takeOutputs()

        described.receive(
            key: key, standing: .number(1), target: .number(0), motion: .eased(.milliseconds(200), curve: .linear),
            landed: { secondEnded += 1 }, now: 100, reducesMotion: false)

        XCTAssertEqual(described.presentedValue(for: key), .number(0.5), "it bends from where it stands")
        let bent = try XCTUnwrap(animator.animation(for: .described(key)))
        XCTAssertEqual(bent.velocity[0], 5, accuracy: 1e-9, "at the speed it had, per second")
        XCTAssertEqual(firstEnded, 1, "the animation cut short ends there")
        XCTAssertEqual(secondEnded, 0)

        described.follow(animator.advance(to: 300))
        XCTAssertEqual(described.takeOutputs().last?.value, .number(0), "and lands exactly where it was sent")
        XCTAssertFalse(described.isActive)
        described.follow(animator.advance(to: 400))
        XCTAssertEqual([firstEnded, secondEnded], [1, 1], "each ends once")
    }

    /// An element that leaves takes its animations with it: none of its properties is drawn again, not even a frame
    /// drawn before it left, while another element's animations go on.
    @MainActor
    func testALeavingElementsAnimationsEndAndDrawNothingMore() {
        let animator = Animator()
        let described = DescribedMotion(animator: animator)
        let fading = DescribedKey(mount: 1, property: .opacity)
        let turning = DescribedKey(mount: 1, property: .rotation)
        let staying = DescribedKey(mount: 2, property: .opacity)
        for key in [fading, turning, staying] {
            described.receive(
                key: key, standing: .number(0), target: .number(1), motion: .eased(.milliseconds(200), curve: .linear),
                now: 0, reducesMotion: false)
        }
        let channel = Animation(from: [0], destination: [1], velocity: [0], motion: .eased(.milliseconds(200), curve: .linear), began: 0)
        animator.start(channel, for: .state(1, run: 0))
        described.follow(animator.advance(to: 50))

        described.remove(mount: 1)

        XCTAssertEqual(described.takeOutputs().map(\.key), [staying], "the frame drawn before it left is not drawn")
        XCTAssertNil(described.presentedValue(for: fading))
        XCTAssertNil(described.presentedValue(for: turning))
        XCTAssertNil(animator.animation(for: .described(fading)))
        XCTAssertNotNil(animator.animation(for: .state(1, run: 0)), "what is not the element's goes on")

        described.follow(animator.advance(to: 100))
        XCTAssertEqual(described.takeOutputs().map(\.key), [staying])
        described.follow(animator.advance(to: 200))
        XCTAssertEqual(described.takeOutputs().map(\.key), [staying])
        XCTAssertFalse(described.isActive)
    }
}

/// A movement sent to a property with a waiter: answered once, however it ends, and with why where nothing starts.
extension DescribedMotionTests {
    private static let linear = Motion.eased(.milliseconds(200), curve: .linear)

    /// WHY NOTHING STARTS IS ONE DECISION, THE FIRST THAT HOLDS: there already before anything else, then a motion
    /// that does not animate, less motion asked for, no value to start from, a property the toolkit does not walk.
    @MainActor
    func testWhyNothingStartsIsTheFirstReasonThatHolds() {
        func why(
            _ standing: HostValue?, _ target: HostValue?, _ motion: Motion?, reduces: Bool = false, walks: Bool = true
        ) -> MotionImmediateReason? {
            DescribedMotion.immediate(
                standing: standing, target: target, motion: motion, reducesMotion: reduces, interpolates: walks)
        }

        XCTAssertNil(why(.number(0), .number(1), Self.linear), "a walk is worked out")
        XCTAssertEqual(why(.number(1), .number(1), nil, reduces: true, walks: false), .alreadyAtDestination)
        XCTAssertEqual(why(.number(0), .number(1), Motion.none, reduces: true, walks: false), .motionDisabled)
        XCTAssertEqual(why(nil, .number(1), nil, reduces: true), .motionDisabled)
        XCTAssertEqual(why(nil, .number(1), Self.linear, reduces: true, walks: false), .reducedMotion)
        XCTAssertEqual(why(nil, .number(1), Self.linear, walks: false), .noStartingValue)
        XCTAssertEqual(why(.number(0), .number(1), Self.linear, walks: false), .notInterpolated)
    }

    /// A MOVEMENT THAT DOES NOT START IS ANSWERED AT ONCE WITH WHY, its two last reasons worked out with the walk:
    /// nothing leads from a color to a brush of another shape, and a walk that would arrive at once is there.
    @MainActor
    func testAMovementThatDoesNotStartIsAnsweredWithWhy() {
        let described = DescribedMotion(animator: Animator())
        let key = DescribedKey(mount: 1, property: .background)
        let gradient = HostValue.values([
            .enumeration(2), .numbers([0, 0, 1, 1]), .number(0), .color(red: 0, green: 0, blue: 0, alpha: 255),
            .number(1), .color(red: 255, green: 255, blue: 255, alpha: 255),
        ])

        XCTAssertFalse(described.receive(
            key: key, standing: .color(red: 9, green: 9, blue: 9, alpha: 255), target: gradient, motion: Self.linear,
            completion: -7, now: 0, reducesMotion: false))
        XCTAssertFalse(described.receive(
            key: DescribedKey(mount: 1, property: .opacity), standing: .number(1), target: .number(1 + 1e-12),
            motion: Self.linear, completion: -8, now: 0, reducesMotion: false))

        XCTAssertEqual(described.takeCompletions(), [
            JourneyCompletion(id: -7, outcome: .immediate(.notInterpolated)),
            JourneyCompletion(id: -8, outcome: .immediate(.alreadyAtDestination)),
        ])
        XCTAssertFalse(described.isActive)
        XCTAssertEqual(described.takeCompletions(), [], "each once")
    }

    /// A MOVEMENT THAT STARTS IS ANSWERED AS IT ENDS, ONCE: `.animated` at rest, `.superseded` as another change of
    /// the property arrives, `.detached` as its element is released - and a described change, sent with no waiter,
    /// answers nobody.
    @MainActor
    func testAMovementThatStartsIsAnsweredAsItEnds() {
        let animator = Animator()
        let described = DescribedMotion(animator: animator)
        let (resting, bent, leaving) = (
            DescribedKey(mount: 1, property: .opacity), DescribedKey(mount: 1, property: .rotation),
            DescribedKey(mount: 2, property: .opacity))
        for (key, id) in [(resting, -1), (bent, -2), (leaving, -3)] {
            described.receive(
                key: key, standing: .number(0), target: .number(1), motion: Self.linear, completion: id, now: 0,
                reducesMotion: false)
        }
        described.follow(animator.advance(to: 100))
        XCTAssertEqual(described.takeCompletions(), [], "under way")

        described.receive(key: bent, standing: nil, target: .number(0), motion: Self.linear, now: 100, reducesMotion: false)
        described.remove(mount: 2)
        XCTAssertEqual(described.takeCompletions(), [
            JourneyCompletion(id: -2, outcome: .superseded), JourneyCompletion(id: -3, outcome: .detached),
        ])

        described.follow(animator.advance(to: 400))
        XCTAssertEqual(described.takeCompletions(), [JourneyCompletion(id: -1, outcome: .animated)])
        XCTAssertFalse(described.isActive)
    }

    /// A MOVEMENT STOPPED STANDS WHERE IT WAS AT THAT MOMENT: answered `.stopped` with the value, which is drawn as
    /// a frame of it is; nothing runs after it, and a stop of a property at rest answers nothing.
    @MainActor
    func testAMovementStoppedIsAnsweredWithWhereItStood() {
        let animator = Animator()
        let described = DescribedMotion(animator: animator)
        let key = DescribedKey(mount: 1, property: .opacity)
        described.receive(
            key: key, standing: .number(0), target: .number(1), motion: Self.linear, completion: -4, now: 0,
            reducesMotion: false)
        described.follow(animator.advance(to: 50))
        _ = described.takeOutputs()

        XCTAssertEqual(described.stop(key, now: 100), .number(0.5))

        XCTAssertEqual(described.takeCompletions(), [JourneyCompletion(id: -4, outcome: .stopped, standing: .number(0.5))])
        XCTAssertEqual(described.takeOutputs(), [DescribedOutput(key: key, value: .number(0.5))])
        XCTAssertFalse(described.isActive)
        XCTAssertNil(animator.animation(for: .described(key)))
        XCTAssertNil(described.stop(key, now: 120), "nothing runs: nothing to stop")
        XCTAssertEqual(described.takeCompletions(), [])
    }

    /// A MOVEMENT NAMED AGAIN WHILE IT IS ON ITS WAY - a complete message says it - IS NOT THERE YET: it answers as
    /// it ends. One whose property holds its target with nothing running is there.
    @MainActor
    func testAMovementNamedAgainOnItsWayIsNotAnsweredAsThere() {
        let animator = Animator()
        let described = DescribedMotion(animator: animator)
        let key = DescribedKey(mount: 1, property: .opacity)
        described.receive(
            key: key, standing: .number(0), target: .number(1), motion: Self.linear, completion: -5, now: 0,
            reducesMotion: false)

        described.arrived(-5, at: key)
        XCTAssertEqual(described.takeCompletions(), [], "its own movement is on its way")

        described.arrived(-6, at: DescribedKey(mount: 1, property: .rotation))
        XCTAssertEqual(described.takeCompletions(), [JourneyCompletion(id: -6, outcome: .immediate(.alreadyAtDestination))])
    }
}
