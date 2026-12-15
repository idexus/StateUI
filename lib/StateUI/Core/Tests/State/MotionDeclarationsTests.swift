// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI

/// The law a view declares for a binding, `.motionLaw(_:for:)`: the law its state's destinations travel under while
/// the view stands, what several declarations come to, and what a disagreement does.
@MainActor
final class MotionDeclarationsTests: XCTestCase {
    private let renders = Renders()
    private let slow = MotionLaw.eased(.milliseconds(900), curve: .linear)
    private let quick = MotionLaw.eased(.milliseconds(120), curve: .linear)

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A page showing `fade` on a rectangle, with the views of `laws` beside it, each declaring its motion for it.
    private func page(_ fade: State<Double>, laws: [(id: String, law: MotionLaw)]) -> Node {
        let shown = Rectangle().opacity(fade.projectedValue).node
        let declaring = laws.map { VStack {}.motionLaw($0.law, for: fade.projectedValue).id($0.id).node }
        return stack([shown] + declaring, id: "page")
    }

    /// The law the state's channel lanes were last laid with, and whether it stands where it is going.
    private func laid(_ fade: State<Double>) throws -> (law: MotionLaw, landed: Bool) {
        let lanes = try XCTUnwrap(fade.projectedValue.storage.channelLanes)
        return (lanes.law, lanes.value == lanes.destination)
    }

    // MARK: - The law of a write

    /// A DECLARED LAW IS THE LAW A WRITE TRAVELS UNDER, and a movement with no motion named; one named at the
    /// call is that movement's alone.
    func testADeclaredLawIsTheLawAWriteTravelsUnder() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, laws: [("law", slow)]))

        fade.wrappedValue = 0
        XCTAssertEqual(try laid(fade).law, slow)
        XCTAssertFalse(try laid(fade).landed, "it travels")

        try XCTUnwrap(fade.projectedValue.motionChannel).move(to: 0.5, quick)
        XCTAssertEqual(try laid(fade).law, quick, "the call's own")
        try XCTUnwrap(fade.projectedValue.motionChannel).move(to: 0.8)
        XCTAssertEqual(try laid(fade).law, slow, "the law again")
    }

    /// ONE VIEW DECLARING TWO LAWS FOR ONE BINDING DECLARES THE LAST: a modifier written after another takes its
    /// place, as on any property, and no disagreement is said.
    func testTheLastLawAViewDeclaresForABindingIsItsLaw() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(stack([
            Rectangle().opacity(fade.projectedValue).node,
            VStack {}.motionLaw(slow, for: fade.projectedValue).motionLaw(quick, for: fade.projectedValue).id("twice").node,
        ], id: "page"))

        fade.wrappedValue = 0
        XCTAssertEqual(try laid(fade).law, quick, "the last law written")
        XCTAssertFalse(try laid(fade).landed, "it travels: no disagreement")
    }

    /// THE APPLICATION'S IS THE FALLBACK: the next write travels under the declared law while its view stands, and
    /// under `.inherited` - the application's - once it is gone.
    func testTheLawGoneTheNextWriteTravelsUnderTheApplications() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, laws: [("law", slow)]))

        fade.wrappedValue = 0
        XCTAssertEqual(try laid(fade).law, slow, "the law stands")

        renders.render(page(fade, laws: []))
        fade.wrappedValue = 1
        XCTAssertEqual(try laid(fade).law, .inherited, "the law gone, the application's")
    }

    // MARK: - Several places

    /// THE SAME MOTION FROM A SECOND PLACE CUTS NOTHING: a movement under way goes on, and the law is the one.
    func testTheSameMotionFromASecondPlaceCutsNothing() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, laws: [("first", slow)]))
        let run = try XCTUnwrap(fade.projectedValue.motionChannel).move(to: 0)

        renders.render(page(fade, laws: [("first", slow), ("second", slow)]))

        XCTAssertNil(run.resultSoFar)
        XCTAssertFalse(try laid(fade).landed, "the movement was cut short")
        let key = ObjectIdentifier(fade.projectedValue.storage)
        XCTAssertEqual(Renderer.shared.motionDeclarations.declared(for: key, part: nil), .one(slow))
    }

    /// TWO PLACES SWITCHING TOGETHER PASS THROUGH NO DISAGREEMENT: the laws are weighed once the walk is done.
    func testTwoPlacesSwitchingTogetherNeverDisagree() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, laws: [("first", slow), ("second", slow)]))
        try XCTUnwrap(fade.projectedValue.motionChannel).move(to: 0)

        renders.render(page(fade, laws: [("first", quick), ("second", quick)]))

        XCTAssertFalse(try laid(fade).landed, "a disagreement on the way landed it")
        let key = ObjectIdentifier(fade.projectedValue.storage)
        XCTAssertEqual(Renderer.shared.motionDeclarations.declared(for: key, part: nil), .one(quick))
    }

    /// DIFFERENT MOTIONS ARE A DISAGREEMENT: said with both places, the movement under way put where it was bound,
    /// a write landing at once, a movement refused before anything is written - with no motion and with one - and
    /// `.none` alone going through.
    func testDifferentMotionsAreADisagreement() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, laws: [("agreeing.place", slow)]))
        try XCTUnwrap(fade.projectedValue.motionChannel).move(to: 0)
        XCTAssertFalse(try laid(fade).landed)

        renders.render(page(fade, laws: [("agreeing.place", slow), ("differing.place", quick)]))

        XCTAssertTrue(hasComplained("agreeing.place"), "the first place is named")
        XCTAssertTrue(hasComplained("differing.place"), "and the second")
        XCTAssertTrue(try laid(fade).landed, "the movement under way is put where it was bound")

        fade.wrappedValue = 0.4
        XCTAssertTrue(try laid(fade).landed, "a write lands at once")

        XCTAssertEqual(try XCTUnwrap(fade.projectedValue.motionChannel).move(to: 0.9).resultSoFar, .notStarted(.conflictingDeclarations))
        XCTAssertEqual(try XCTUnwrap(fade.projectedValue.motionChannel).move(to: 0.9, quick).resultSoFar, .notStarted(.conflictingDeclarations))
        XCTAssertEqual(fade.wrappedValue, 0.4, "refused before anything is written")

        let put = try XCTUnwrap(fade.projectedValue.motionChannel).move(to: 0.9, .none)
        XCTAssertNil(put.resultSoFar, "the one command that goes through: the host answers it")
        XCTAssertEqual(fade.wrappedValue, 0.9)
    }

    /// ONE PLACE GONE, THE NEXT TARGET TRAVELS UNDER THE LAW THAT REMAINS.
    func testOnePlaceGoneTheNextTargetTravelsUnderTheRemainingLaw() throws {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, laws: [("staying", slow), ("leaving", quick)]))
        fade.wrappedValue = 0
        XCTAssertTrue(try laid(fade).landed, "they disagree")

        renders.render(page(fade, laws: [("staying", slow)]))
        fade.wrappedValue = 1

        XCTAssertEqual(try laid(fade).law, slow)
        XCTAssertFalse(try laid(fade).landed)
        XCTAssertNil(try XCTUnwrap(fade.projectedValue.motionChannel).move(to: 0.5).resultSoFar, "and a movement is taken again")
    }

    // MARK: - A field beside its whole state

    /// A LAW FOR A FIELD IS THAT NUMBER'S ALONE: the zoom travels under its own law, the turn under the application's.
    func testALawForAFieldIsThatNumbersAlone() throws {
        let orbit = State(wrappedValue: Orbit())
        renders.render(table(orbit) { $0.motionLaw(quick, for: orbit.projectedValue.zoom) })

        orbit.wrappedValue.zoom = 2
        XCTAssertEqual(orbit.projectedValue.storage.channelLanes?.law, quick)

        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        orbit.wrappedValue.turn = 1
        XCTAssertEqual(orbit.projectedValue.storage.channelLanes?.law, .inherited, "no law names the turn")
    }

    /// A LAW ON THE WHOLE AND ANOTHER ON A FIELD DISAGREE ON THAT FIELD ALONE: the zoom lands at once and its
    /// movement is refused; the turn travels under the whole state's law.
    func testALawOnTheWholeAndAnotherOnAFieldDisagreeOnTheFieldAlone() throws {
        let orbit = State(wrappedValue: Orbit())
        renders.render(table(orbit) {
            $0.motionLaw(slow, for: orbit.projectedValue).motionLaw(quick, for: orbit.projectedValue.zoom)
        })

        orbit.wrappedValue.zoom = 2
        var lanes = try XCTUnwrap(orbit.projectedValue.storage.channelLanes)
        XCTAssertEqual(lanes.value.zoom, 2, "the zoom lands where it is sent")

        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        orbit.wrappedValue.turn = 1
        lanes = try XCTUnwrap(orbit.projectedValue.storage.channelLanes)
        XCTAssertEqual(lanes.law, slow, "the turn under the whole state's law")
        XCTAssertEqual(lanes.value.turn, 0, "on its way")

        var sent = orbit.wrappedValue
        sent.zoom = 3
        XCTAssertEqual(try XCTUnwrap(orbit.projectedValue.motionChannel).move(to: sent).resultSoFar, .notStarted(.conflictingDeclarations))
    }

    /// AN AXIS SENT WHERE IT IS GOING ALREADY IS WEIGHED ALONE: it begins again under its own law, never under the
    /// law of a number beside it, and a disagreement on that other number refuses nothing of it.
    func testAnAxisSentWhereItIsGoingIsWeighedAlone() throws {
        let orbit = State(wrappedValue: Orbit())
        renders.render(table(orbit) {
            $0.motionLaw(slow, for: orbit.projectedValue.turn).motionLaw(quick, for: orbit.projectedValue.zoom)
        })
        let zoom = try XCTUnwrap(orbit.projectedValue.zoom.motionChannel)

        XCTAssertNil(try zoom.move(to: 1).resultSoFar)
        XCTAssertEqual(orbit.projectedValue.storage.channelLanes?.law, quick, "the zoom's own law")

        renders.render(table(orbit) {
            $0.motionLaw(slow, for: orbit.projectedValue).motionLaw(quick, for: orbit.projectedValue.turn)
        })
        XCTAssertNil(try zoom.move(to: 1).resultSoFar, "the turn's disagreement is the turn's")
    }

    /// A STATE NOTHING DECLARES FOR ANY MORE IS FORGOTTEN: what the laws keep of a state goes with its last law.
    func testAStateNothingDeclaresForIsForgotten() {
        let fade = State(wrappedValue: 1.0)
        renders.render(page(fade, laws: [("law", slow)]))
        XCTAssertEqual(Renderer.shared.motionDeclarations.knownStates, 1)

        renders.render(page(fade, laws: []))
        XCTAssertEqual(Renderer.shared.motionDeclarations.knownStates, 0, "kept for a state nothing declares for")
    }

    /// A DECLARATION WHOSE STATE IS GONE WEIGHS NOTHING: an element no walk let go - a tree set aside - declares
    /// for a state that no longer is, and the identity it was keyed by may come to be another state's.
    func testADeclarationWhoseStateIsGoneWeighsNothing() {
        let declarations = MotionDeclarations()
        let standing = State(wrappedValue: 1.0)
        var gone: State<Double>? = State(wrappedValue: 0.0)
        let reused = MotionDeclarations.Key(state: ObjectIdentifier(standing.projectedValue.storage), part: nil)
        var stale = gone!.projectedValue.law(slow)
        stale = MotionDeclarations.Declaration(key: reused, mover: stale.mover, owner: stale.owner)
        declarations.declare([stale], by: ObjectIdentifier(SaidOnce.shared), at: "a tree set aside")
        gone = nil

        let said = SaidOnce.shared.everySaid.count
        declarations.declare(
            [standing.projectedValue.law(quick)], by: ObjectIdentifier(declarations), at: "the view that stands")
        declarations.settle()

        XCTAssertEqual(declarations.declared(for: reused.state, part: nil), .one(quick))
        XCTAssertEqual(SaidOnce.shared.everySaid.dropFirst(said).filter { $0.contains("different motions") }, [],
                       "a state that is gone disagreed")
        _ = gone
    }

    /// AN ANIMATOR BESIDE A LAW FOR A PART IS ONE DISAGREEMENT, said once - on the whole state, naming every place.
    func testAnAnimatorBesideALawForAPartIsSaidOnce() {
        let pair = State(wrappedValue: Pair())
        let said = SaidOnce.shared.everySaid.count
        renders.render(stack([
            PlacementLayout([0], parameters: pair.projectedValue) { Text("\($0)") } placements: { _, _ in [] }
                .engine(animating: pair.projectedValue) { _, _ in .wait }
                .motionLaw(slow, for: pair.projectedValue.a)
                .node,
        ], id: "page"))

        let heard = SaidOnce.shared.everySaid.dropFirst(said).filter { $0.contains("disagree") }
        XCTAssertEqual(heard.count, 1, "\(heard)")
    }

    /// A WRITE WAITING TO CROSS TAKES THE LAW SETTLED AS IT CROSSES: written, its law changed in the render before the
    /// cycle, it reaches the host under the new one - a command alone keeps its own.
    func testAWriteWaitingToCrossTakesTheLawSettledAsItCrosses() throws {
        let fade = State(wrappedValue: 1.0)
        func page(_ law: MotionLaw) -> Node {
            stack([Rectangle().opacity(fade.projectedValue).motionLaw(law, for: fade.projectedValue).node], id: "page")
        }
        renders.render(page(.eased(.milliseconds(320))))
        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)

        fade.wrappedValue = 0
        renders.render(page(.none))
        _ = Renderer.shared.hostCycle(now: 16, reducesMotion: false)

        let image = try XCTUnwrap(fade.projectedValue.storage.image)
        let (_, handed) = try XCTUnwrap(HostAnimatorReport.standing(Renderer.shared.number(for: image)))
        XCTAssertEqual(handed.destination, [0])
        XCTAssertEqual(handed.law, MotionLaw.none, "it crossed under the law settled as it crossed")
    }

    /// A STATE FIRST SHOWN UNDER DIFFERENT LAWS FOR ITS AXES IS WRITTEN BY NOBODY: its first image says nothing of
    /// a write.
    func testAStateFirstShownUnderLawsForItsAxesSaysNoWrite() {
        let pair = State(wrappedValue: Pair())
        func page(shown: Bool) -> Node {
            let laws = VStack {}.motionLaw(slow, for: pair.projectedValue.a).motionLaw(quick, for: pair.projectedValue.b)
            let layout = PlacementLayout([0], parameters: pair.projectedValue) { Text("\($0)") } placements: { _, _ in [] }
            return stack(shown ? [laws.node, layout.node] : [laws.node], id: "page")
        }
        renders.render(page(shown: false))
        let said = SaidOnce.shared.everySaid.count

        renders.render(page(shown: true))

        XCTAssertEqual(SaidOnce.shared.everySaid.dropFirst(said).filter { $0.contains("One write") }, [])
    }

    /// A LAW DECLARED AGAIN BY THE SAME PLACE FOR A NEW STATE AT A GONE ONE'S IDENTITY IS THE NEW STATE'S: the same
    /// key and law, another owner, declare it anew - else the gone owner's is forgotten with it.
    func testALawDeclaredAgainForANewStateAtAGoneOnesIdentityStands() {
        let laws = MotionDeclarations()
        let standing = State(wrappedValue: 1.0), elsewhere = State(wrappedValue: 2.0)
        var gone: State<Double>? = State(wrappedValue: 0.0)
        let reused = MotionDeclarations.Key(state: ObjectIdentifier(standing.projectedValue.storage), part: nil)
        let place = ObjectIdentifier(SaidOnce.shared)
        let old = gone!.projectedValue.law(slow)
        laws.declare([MotionDeclarations.Declaration(key: reused, mover: old.mover, owner: old.owner)], by: place, at: "a place")
        laws.settle()
        gone = nil

        laws.declare([standing.projectedValue.law(slow)], by: place, at: "a place")
        laws.declare([elsewhere.projectedValue.law(quick)], by: ObjectIdentifier(laws), at: "another place")
        laws.settle()

        XCTAssertEqual(laws.declared(for: reused.state, part: nil), .one(slow))
        _ = gone
    }

    /// THE LAST WRITE'S LAW CROSSES: two numbers written in one turn under laws of their own cross under the law the
    /// last was written under, while it still stands.
    func testTheLastWritesLawCrosses() throws {
        let pair = State(wrappedValue: Pair())
        renders.render(stack([
            PlacementLayout([0], parameters: pair.projectedValue) { Text("\($0)") } placements: { _, _ in [] }
                .motionLaw(.none, for: pair.projectedValue.a)
                .motionLaw(slow, for: pair.projectedValue.b)
                .node,
        ], id: "page"))
        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)

        pair.wrappedValue.a = 1
        pair.wrappedValue.b = 1
        _ = Renderer.shared.hostCycle(now: 16, reducesMotion: false)

        let image = try XCTUnwrap(pair.projectedValue.storage.image)
        let (_, handed) = try XCTUnwrap(HostAnimatorReport.standing(Renderer.shared.number(for: image)))
        XCTAssertEqual(handed.law, slow, "the last write's law")
    }

    /// A layout on `orbit`, which carries it, dressed by `declaring`.
    private func table(_ orbit: State<Orbit>, _ declaring: (Stack) -> Stack) -> Node {
        let layout = PlacementLayout([1], parameters: orbit.projectedValue) { Text("\($0)") } placements: { _, _ in
            [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
        }
        return declaring(VStack { layout }).id("table").node
    }

    // MARK: - A conversion's result, an engine's state

    /// A LAW FOR A CONVERSION'S RESULT IS THE RESULT'S: the width worked out of the level travels under it as the
    /// level is written, whatever law the level travels under.
    func testALawForAConversionsResultIsTheResults() throws {
        let level = State(wrappedValue: 0.0)
        let width = level.projectedValue.convert { 80 + 200 * $0 }
        renders.render(stack([
            VStack { Rectangle().width(width) }.motionLaw(quick, for: width).node,
        ], id: "page"))

        level.wrappedValue = 0.5
        Renderer.shared.board.conversions.settle()

        let lanes = try XCTUnwrap(width.storage.channelLanes)
        XCTAssertEqual(lanes.destination, 180)
        XCTAssertEqual(lanes.law, quick)
    }

    /// A LAW WRITTEN ON A COMPOSED VIEW IS DECLARED: a placement layout folds what is written on it onto the view its
    /// body builds - the law among it - and the state travels under it.
    func testALawWrittenOnAComposedViewIsDeclared() throws {
        let phase = State(wrappedValue: 0.0)
        renders.render(stack([
            PlacementLayout([0, 1], parameters: phase.projectedValue) { Text("\($0)") } placements: { _, at in
                [Placement(Rect(x: at, y: 0, width: 10, height: 10))]
            }
            .motionLaw(slow, for: phase.projectedValue)
            .node,
        ], id: "page"))

        phase.wrappedValue = 1
        XCTAssertEqual(try laid(phase).law, slow, "the law written on the layout")
    }

    /// A NUMBER RESTS UNDER THE LAW DECLARED FOR IT FROM THE RENDER THAT DECLARES IT, before any write - what a hand
    /// let go still comes to rest under - and under the new one once the law changes.
    func testANumberRestsUnderTheLawDeclaredForIt() throws {
        let fade = State(wrappedValue: 1.0)
        func page(_ law: MotionLaw) -> Node {
            stack([Rectangle().opacity(fade.projectedValue).motionLaw(law, for: fade.projectedValue).node], id: "page")
        }

        renders.render(page(slow))
        XCTAssertEqual(HostBoundary.restingLaw(of: fade.number, lane: 0), slow, "before any write")

        renders.render(page(.spring()))
        XCTAssertEqual(HostBoundary.restingLaw(of: fade.number, lane: 0), .spring(), "a law changed")
    }

    /// EACH AXIS RESTS UNDER ITS OWN LAW: two numbers of one state with laws of their own are asked apart, so a
    /// hand let go on one rests under that one's, whatever was written last.
    func testEachAxisRestsUnderItsOwnLaw() throws {
        let pair = State(wrappedValue: Pair())
        renders.render(stack([
            PlacementLayout([0], parameters: pair.projectedValue) { Text("\($0)") } placements: { _, _ in [] }
                .motionLaw(slow, for: pair.projectedValue.a)
                .motionLaw(.spring(), for: pair.projectedValue.b)
                .node,
        ], id: "page"))
        pair.wrappedValue.b = 1

        XCTAssertEqual(HostBoundary.restingLaw(of: pair.number, lane: 0), slow)
        XCTAssertEqual(HostBoundary.restingLaw(of: pair.number, lane: 1), .spring())
    }

    // MARK: - What a declaration costs

    /// A LAW DECLARED WHERE NOTHING SHOWS THE STATE OPENS NOTHING: no state is carried for it, no field's source
    /// made, no model heard.
    func testALawDeclaredWithNoConsumerOpensNothing() {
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
        XCTAssertEqual(ObjectHearing.armed, armed, "no model is heard for a law")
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

/// Two numbers a layout's parameters hold.
private struct Pair: LayoutParameters {
    var a = 0.0
    var b = 0.0

    static var axes: [WritableKeyPath<Pair, Double>] { [\.a, \.b] }
}
