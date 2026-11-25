// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI

/// The rule a view declares for a binding, `.motionLaw(_:for:)`: the law its state's destinations travel under while
/// the view stands, what several declarations come to, and what a disagreement does.
@MainActor
final class MotionRuleTests: XCTestCase {
    private let renders = Renders()
    private let slow = MotionLaw.eased(.milliseconds(900), curve: .linear)
    private let quick = MotionLaw.eased(.milliseconds(120), curve: .linear)
    private let own = MotionLaw.spring(response: .milliseconds(300))

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A page showing `fade` on a rectangle, with the views of `rules` beside it, each declaring its motion for it.
    private func page(_ fade: State<Double>, rules: [(id: String, motion: MotionLaw)]) -> Node {
        let shown = Rectangle().opacity(fade.projectedValue).node
        let declaring = rules.map { VStack {}.motionLaw($0.motion, for: fade.projectedValue).id($0.id).node }
        return stack([shown] + declaring, id: "page")
    }

    /// The law the state's journey was last laid with, and whether it stands where it is going.
    private func laid(_ fade: State<Double>) throws -> (motion: MotionLaw, landed: Bool) {
        let lanes = try XCTUnwrap(fade.projectedValue.storage.journeyLanes)
        return (lanes.motion, lanes.value == lanes.destination)
    }

    // MARK: - The law of a write

    /// A DECLARED RULE IS THE LAW A WRITE TRAVELS UNDER, and a movement with no motion named; one named at the
    /// call is that movement's alone.
    func testADeclaredRuleIsTheLawAWriteTravelsUnder() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, rules: [("rule", slow)]))

        fade.wrappedValue = 0
        XCTAssertEqual(try laid(fade).motion, slow)
        XCTAssertFalse(try laid(fade).landed, "it travels")

        fade.projectedValue.journey.move(to: 0.5, quick)
        XCTAssertEqual(try laid(fade).motion, quick, "the call's own")
        fade.projectedValue.journey.move(to: 0.8)
        XCTAssertEqual(try laid(fade).motion, slow, "the rule again")
    }

    /// THE STATE'S OWN MOTION IS THE FALLBACK: set while a rule stands it changes nothing, and it is what the next
    /// write travels under once the rule's view is gone.
    func testTheStatesOwnMotionShowsOnlyOnceTheRuleIsGone() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, rules: [("rule", slow)]))

        try fade.projectedValue.journey.setMotion(own)
        fade.wrappedValue = 0
        XCTAssertEqual(try laid(fade).motion, slow, "the rule stands over it")

        renders.render(page(fade, rules: []))
        fade.wrappedValue = 1
        XCTAssertEqual(try laid(fade).motion, own, "the rule gone, the state's own")
    }

    // MARK: - Several places

    /// THE SAME MOTION FROM A SECOND PLACE CUTS NOTHING: a movement under way goes on, and the rule is the one.
    func testTheSameMotionFromASecondPlaceCutsNothing() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, rules: [("first", slow)]))
        let run = fade.projectedValue.journey.move(to: 0)

        renders.render(page(fade, rules: [("first", slow), ("second", slow)]))

        XCTAssertNil(run.outcome)
        XCTAssertFalse(try laid(fade).landed, "the movement was cut short")
        let key = ObjectIdentifier(fade.projectedValue.storage)
        XCTAssertEqual(Renderer.shared.motionRules.rule(of: key, part: nil), .one(slow))
    }

    /// TWO PLACES SWITCHING TOGETHER PASS THROUGH NO DISAGREEMENT: the rules are weighed once the walk is done.
    func testTwoPlacesSwitchingTogetherNeverDisagree() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, rules: [("first", slow), ("second", slow)]))
        fade.projectedValue.journey.move(to: 0)

        renders.render(page(fade, rules: [("first", quick), ("second", quick)]))

        XCTAssertFalse(try laid(fade).landed, "a disagreement on the way landed it")
        let key = ObjectIdentifier(fade.projectedValue.storage)
        XCTAssertEqual(Renderer.shared.motionRules.rule(of: key, part: nil), .one(quick))
    }

    /// DIFFERENT MOTIONS ARE A DISAGREEMENT: said with both places, the movement under way put where it was bound,
    /// a write landing at once, a movement refused before anything is written - with no motion and with one - and
    /// `.none` alone going through.
    func testDifferentMotionsAreADisagreement() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, rules: [("agreeing.place", slow)]))
        fade.projectedValue.journey.move(to: 0)
        XCTAssertFalse(try laid(fade).landed)

        renders.render(page(fade, rules: [("agreeing.place", slow), ("differing.place", quick)]))

        XCTAssertTrue(hasComplained("agreeing.place"), "the first place is named")
        XCTAssertTrue(hasComplained("differing.place"), "and the second")
        XCTAssertTrue(try laid(fade).landed, "the movement under way is put where it was bound")

        fade.wrappedValue = 0.4
        XCTAssertTrue(try laid(fade).landed, "a write lands at once")

        XCTAssertEqual(fade.projectedValue.journey.move(to: 0.9).outcome, .notStarted(.conflictingMotion))
        XCTAssertEqual(fade.projectedValue.journey.move(to: 0.9, quick).outcome, .notStarted(.conflictingMotion))
        XCTAssertEqual(fade.wrappedValue, 0.4, "refused before anything is written")

        let put = fade.projectedValue.journey.move(to: 0.9, .none)
        XCTAssertNil(put.outcome, "the one command that goes through: the host answers it")
        XCTAssertEqual(fade.wrappedValue, 0.9)
    }

    /// ONE PLACE GONE, THE NEXT TARGET TRAVELS UNDER THE RULE THAT REMAINS.
    func testOnePlaceGoneTheNextTargetTravelsUnderTheRemainingRule() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, rules: [("staying", slow), ("leaving", quick)]))
        fade.wrappedValue = 0
        XCTAssertTrue(try laid(fade).landed, "they disagree")

        renders.render(page(fade, rules: [("staying", slow)]))
        fade.wrappedValue = 1

        XCTAssertEqual(try laid(fade).motion, slow)
        XCTAssertFalse(try laid(fade).landed)
        XCTAssertNil(fade.projectedValue.journey.move(to: 0.5).outcome, "and a movement is taken again")
    }

    // MARK: - A field beside its whole state

    /// A RULE FOR A FIELD IS THAT NUMBER'S ALONE: the zoom travels under its own rule, the turn under the state's.
    func testARuleForAFieldIsThatNumbersAlone() throws {
        let orbit = State(wrappedValue: Orbit())
        try orbit.projectedValue.journey.setMotion(own)
        renders.render(table(orbit) { $0.motionLaw(quick, for: orbit.projectedValue.zoom) })

        orbit.wrappedValue.zoom = 2
        XCTAssertEqual(orbit.projectedValue.storage.journeyLanes?.motion, quick)

        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        orbit.wrappedValue.turn = 1
        XCTAssertEqual(orbit.projectedValue.storage.journeyLanes?.motion, own, "no rule names the turn")
    }

    /// A RULE ON THE WHOLE AND ANOTHER ON A FIELD DISAGREE ON THAT FIELD ALONE: the zoom lands at once and its
    /// movement is refused; the turn travels under the whole state's rule.
    func testARuleOnTheWholeAndAnotherOnAFieldDisagreeOnTheFieldAlone() throws {
        let orbit = State(wrappedValue: Orbit())
        renders.render(table(orbit) {
            $0.motionLaw(slow, for: orbit.projectedValue).motionLaw(quick, for: orbit.projectedValue.zoom)
        })

        orbit.wrappedValue.zoom = 2
        var lanes = try XCTUnwrap(orbit.projectedValue.storage.journeyLanes)
        XCTAssertEqual(lanes.value.zoom, 2, "the zoom lands where it is sent")

        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        orbit.wrappedValue.turn = 1
        lanes = try XCTUnwrap(orbit.projectedValue.storage.journeyLanes)
        XCTAssertEqual(lanes.motion, slow, "the turn under the whole state's rule")
        XCTAssertEqual(lanes.value.turn, 0, "on its way")

        var sent = orbit.wrappedValue
        sent.zoom = 3
        XCTAssertEqual(orbit.projectedValue.journey.move(to: sent).outcome, .notStarted(.conflictingMotion))
    }

    /// A layout on `orbit`, which carries it, dressed by `declaring`.
    private func table(_ orbit: State<Orbit>, _ declaring: (VStack) -> VStack) -> Node {
        let layout = MotionLayout([1], parameters: orbit.projectedValue) { Text("\($0)") } placements: { _, _ in
            [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
        }
        return declaring(VStack { layout }).id("table").node
    }

    // MARK: - A conversion's result, an engine's state

    /// A RULE FOR A CONVERSION'S RESULT IS THE RESULT'S: the width worked out of the level travels under it as the
    /// level is written, whatever the level's own motion.
    func testARuleForAConversionsResultIsTheResults() throws {
        let level = State(wrappedValue: 0.0, motion: own)
        let width = level.projectedValue.convert { 80 + 200 * $0 }
        renders.render(stack([
            VStack { Rectangle().width(width) }.motionLaw(quick, for: width).node,
        ], id: "page"))

        level.wrappedValue = 0.5
        Renderer.shared.board.conversions.settle()

        let lanes = try XCTUnwrap(width.storage.journeyLanes)
        XCTAssertEqual(lanes.destination, 180)
        XCTAssertEqual(lanes.motion, quick)
    }

    /// AN ENGINE'S STATE TAKES NO RULE: one declared for it is said, and its law stays the engine's.
    func testAnEnginesStateTakesNoRule() throws {
        let turn = State(wrappedValue: 0.0, animatedBy: .engine)
        renders.render(stack([
            VStack { Rectangle().rotation(turn.projectedValue) }.motionLaw(quick, for: turn.projectedValue).node,
        ], id: "page"))

        XCTAssertEqual(turn.projectedValue.storage.travelling().law.kind, .custom)
        XCTAssertTrue(hasComplained("is animated by an engine and takes no rule"))
    }

    // MARK: - What a declaration costs

    /// A RULE DECLARED WHERE NOTHING SHOWS THE STATE OPENS NOTHING: no state is carried for it, no field's source
    /// made, no model heard.
    func testARuleDeclaredWithNoReceiverOpensNothing() {
        let fade = State(wrappedValue: 1.0)
        let player = State(Player())
        let armed = ObjectHearing.armed

        renders.render(stack([
            VStack {}
                .motionLaw(slow, for: fade.projectedValue)
                .motionLaw(slow, for: player.projectedValue.progress)
                .node,
        ], id: "page"))

        XCTAssertNil(fade.projectedValue.storage.image, "no image, no channel")
        XCTAssertEqual(ObjectHearing.armed, armed, "no model is heard for a rule")
        XCTAssertEqual(player.projectedValue.storage.madeParts?.count ?? 0, 0, "no source of the field was made")
    }
}

/// A phase of two axes.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}

/// A model of the kind another package ships.
@MainActor @Observable
private final class Player {
    var progress = 0.2
}
