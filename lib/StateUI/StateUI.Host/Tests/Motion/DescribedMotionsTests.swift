// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// The transitions a patch describes: a value moves only within one shape,
/// and lands exactly.
@MainActor
final class DescribedMotionsTests: XCTestCase {
    func testPathsInterpolateCoordinatesButNeverSegmentKindsOrArcChoices() {
        let animator = Animator()
        let motion = DescribedMotions(animator: animator)
        func outline(_ x: Double, sweep: PathGeometry.Sweep = .clockwise) -> PathGeometry {
            PathGeometry(from: .zero) { path in
                path.cubic(to: Point(x: x, y: 20), control1: Point(x: x, y: 0), control2: .zero)
                path.arc(to: .zero, radii: Size(width: x, height: 10), size: .small, sweep: sweep)
            }
        }
        func drawing(_ x: Double) -> MemberValue {
            [Draw.strokePath(outline(x)), Draw.fillPath(outline(x))].memberValue
        }
        func halfway(_ property: PropertyKey, _ from: MemberValue, _ to: MemberValue) -> MemberValue? {
            let key = DescribedMotionKey(mount: 1, property: property)
            motion.receive(key: key, standing: from, target: to, law: .eased(.milliseconds(200), curve: .linear),
                           now: 0, reducesMotion: false)
            motion.follow(animator.advance(to: 100))
            return motion.presentedValue(for: key)
        }
        XCTAssertTrue(TravelingProperties.presents(.geometry, on: .path))
        XCTAssertEqual(halfway(.geometry, outline(10).memberValue, outline(30).memberValue), outline(20).memberValue)
        XCTAssertEqual(halfway(.drawing, drawing(10), drawing(30)), drawing(20))
        let reversed = outline(30, sweep: .counterclockwise)
        XCTAssertNil(halfway(.geometry, outline(10).memberValue, reversed.memberValue))
        let line = PathGeometry(from: .zero) { $0.line(to: Point(x: 1, y: 2)) }
        let move = PathGeometry(from: .zero) { $0.move(to: Point(x: 1, y: 2)) }
        XCTAssertNil(halfway(.geometry, line.memberValue, move.memberValue))
    }

    @MainActor
    func testAStructuredBrushMovesOnlyInsideItsStableShape() throws {
        let animator = Animator()
        let described = DescribedMotions(animator: animator)
        let key = DescribedMotionKey(mount: 1, property: .fill)
        let source = MemberValue.values([
            .enumeration(2),
            .numbers([0, 0, 1, 0]),
            .number(0), .color(red: 0, green: 0, blue: 0, alpha: 255),
            .number(1), .color(red: 255, green: 255, blue: 255, alpha: 255),
        ])
        let target = MemberValue.values([
            .enumeration(2),
            .numbers([0, 1, 1, 1]),
            .number(0.2), .color(red: 255, green: 0, blue: 0, alpha: 255),
            .number(0.8), .color(red: 0, green: 0, blue: 255, alpha: 255),
        ])

        described.receive(
            key: key,
            standing: source,
            target: target,
            law: .eased(.milliseconds(200), curve: .linear),
            now: 0,
            reducesMotion: false)
        XCTAssertEqual(described.presentedValue(for: key), source)

        described.follow(animator.advance(to: 100))
        XCTAssertEqual(described.takeFrames().last?.value, .values([
            .enumeration(2),
            .numbers([0, 0.5, 1, 0.5]),
            .number(0.1), .color(red: 128, green: 0, blue: 0, alpha: 255),
            .number(0.9), .color(red: 128, green: 128, blue: 255, alpha: 255),
        ]))
    }

    @MainActor
    func testChangingAStructuredBrushShapeSnapsInsteadOfInventingAnIntermediate() {
        let animator = Animator()
        let described = DescribedMotions(animator: animator)
        let key = DescribedMotionKey(mount: 1, property: .fill)
        let linear = MemberValue.values([
            .enumeration(2),
            .numbers([0, 0, 1, 1]),
            .number(0), .color(red: 0, green: 0, blue: 0, alpha: 255),
        ])
        let solid = MemberValue.values([
            .enumeration(1),
            .color(red: 255, green: 255, blue: 255, alpha: 255),
        ])

        described.receive(
            key: key,
            standing: linear,
            target: solid,
            law: .eased(.milliseconds(200), curve: .linear),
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
        let described = DescribedMotions(animator: animator)
        let color = DescribedMotionKey(mount: 1, property: .background)
        let black = MemberValue.color(red: 0, green: 0, blue: 0, alpha: 255)

        described.receive(
            key: color,
            standing: black,
            target: .color(red: 255, green: 255, blue: 255, alpha: 255),
            law: .eased(.milliseconds(200), curve: .linear),
            now: 0,
            reducesMotion: false)

        described.follow(animator.advance(to: 100))
        XCTAssertEqual(described.takeFrames().last?.value,
                       .color(red: 128, green: 128, blue: 128, alpha: 255))

        let brush = DescribedMotionKey(mount: 2, property: .background)
        described.receive(
            key: brush,
            standing: black,
            target: .values([.enumeration(1), .color(red: 255, green: 0, blue: 0, alpha: 255)]),
            law: .eased(.milliseconds(200), curve: .linear),
            now: 100,
            reducesMotion: false)

        XCTAssertNil(described.presentedValue(for: brush))
    }

    /// A property sent somewhere new mid-animation starts again from where it stands, at the speed it has; the
    /// animation it cut short ends once, there, and the new one lands exactly where it was sent.
    @MainActor
    func testARetargetedPropertyBendsFromWhereItStandsAndLandsItsFirstOnce() throws {
        let animator = Animator()
        let described = DescribedMotions(animator: animator)
        let key = DescribedMotionKey(mount: 1, property: .opacity)
        var firstEnded = 0
        var secondEnded = 0
        described.receive(
            key: key, standing: .number(0), target: .number(1), law: .eased(.milliseconds(200), curve: .linear),
            landed: { firstEnded += 1 }, now: 0, reducesMotion: false)
        described.follow(animator.advance(to: 100))
        _ = described.takeFrames()

        described.receive(
            key: key, standing: .number(1), target: .number(0), law: .eased(.milliseconds(200), curve: .linear),
            landed: { secondEnded += 1 }, now: 100, reducesMotion: false)

        XCTAssertEqual(described.presentedValue(for: key), .number(0.5), "it bends from where it stands")
        let bent = try XCTUnwrap(animator.animation(for: .described(key)))
        XCTAssertEqual(bent.velocity[0], 5, accuracy: 1e-9, "at the speed it had, per second")
        XCTAssertEqual(firstEnded, 1, "the animation cut short ends there")
        XCTAssertEqual(secondEnded, 0)

        described.follow(animator.advance(to: 300))
        XCTAssertEqual(described.takeFrames().last?.value, .number(0), "and lands exactly where it was sent")
        XCTAssertFalse(described.isActive)
        described.follow(animator.advance(to: 400))
        XCTAssertEqual([firstEnded, secondEnded], [1, 1], "each ends once")
    }

    /// An element that leaves takes its animations with it: none of its properties is drawn again, not even a frame
    /// drawn before it left, while another element's animations go on.
    @MainActor
    func testALeavingElementsAnimationsEndAndDrawNothingMore() {
        let animator = Animator()
        let described = DescribedMotions(animator: animator)
        let fading = DescribedMotionKey(mount: 1, property: .opacity)
        let turning = DescribedMotionKey(mount: 1, property: .rotation)
        let staying = DescribedMotionKey(mount: 2, property: .opacity)
        for key in [fading, turning, staying] {
            described.receive(
                key: key, standing: .number(0), target: .number(1), law: .eased(.milliseconds(200), curve: .linear),
                now: 0, reducesMotion: false)
        }
        let channel = Animation(from: [0], destination: [1], velocity: [0], law: .eased(.milliseconds(200), curve: .linear), began: 0)
        animator.start(channel, for: .state(1, run: 0))
        described.follow(animator.advance(to: 50))

        described.remove(mount: 1)

        XCTAssertEqual(described.takeFrames().map(\.key), [staying], "the frame drawn before it left is not drawn")
        XCTAssertNil(described.presentedValue(for: fading))
        XCTAssertNil(described.presentedValue(for: turning))
        XCTAssertNil(animator.animation(for: .described(fading)))
        XCTAssertNotNil(animator.animation(for: .state(1, run: 0)), "what is not the element's goes on")

        described.follow(animator.advance(to: 100))
        XCTAssertEqual(described.takeFrames().map(\.key), [staying])
        described.follow(animator.advance(to: 200))
        XCTAssertEqual(described.takeFrames().map(\.key), [staying])
        XCTAssertFalse(described.isActive)
    }
}

/// What starts no animation: the property is put at its target at once.
extension DescribedMotionsTests {
    private static let linear = MotionLaw.eased(.milliseconds(200), curve: .linear)

    /// A CHANGE THAT CANNOT TRAVEL IS PUT THERE AT ONCE - no motion or one that does not animate, less motion
    /// asked for, no value to start from, a target it stands at already - and one that can starts.
    @MainActor
    func testAChangeThatCannotTravelStartsNothing() {
        let described = DescribedMotions(animator: Animator())
        let key = DescribedMotionKey(mount: 1, property: .opacity)

        func starts(_ standing: MemberValue?, _ target: MemberValue?, _ law: MotionLaw?, reduces: Bool = false) -> Bool {
            described.receive(
                key: key, standing: standing, target: target, law: law, now: 0, reducesMotion: reduces)
        }

        XCTAssertFalse(starts(.number(0), .number(1), nil), "no motion")
        XCTAssertFalse(starts(.number(0), .number(1), MotionLaw.none), "a motion that does not animate")
        XCTAssertFalse(starts(.number(0), .number(1), Self.linear, reduces: true), "less motion asked for")
        XCTAssertFalse(starts(nil, .number(1), Self.linear), "no value to start from")
        XCTAssertFalse(starts(.number(1), nil, Self.linear), "no target")
        XCTAssertFalse(starts(.number(1), .number(1 + 1e-12), Self.linear), "it stands there already")
        XCTAssertFalse(described.isActive)

        XCTAssertTrue(starts(.number(0), .number(1), Self.linear), "an animation is worked out")
        XCTAssertTrue(described.isActive)
    }
}
