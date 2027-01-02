// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A control on a field that is an axis of a state the host animates, through the real display cycle: the control
/// wears that axis of its owner's channel - one channel for the layout on the whole state, the hand on the field
/// and the thumb showing it.
@MainActor
final class FieldLaneCycleTests: XCTestCase {
    private let bench = LayoutBench()
    private let value = RangeElementContract.value.token

    /// A layout on `orbit`, whose hand moves the turn a hundred points a unit, and a slider showing `field` of it
    /// - the zoom, unless said - above the layout or below it, while `shown` says so; the turn travels 320
    /// milliseconds, the zoom under `law`.
    private func page(
        _ orbit: State<Orbit>, sliderFirst: Bool = true,
        showing field: WritableKeyPath<Orbit, Double> & Sendable = \.zoom, shown: State<Bool>? = nil,
        law: MotionLaw = .eased(.milliseconds(320), curve: .linear), showsTurn: State<Bool>? = nil,
        wholeLaw: MotionLaw? = nil
    ) -> () -> Node {
        {
            let layout = Layout([1], parameters: orbit.projectedValue) {
                Text("\($0)")
            } placements: { _, _ in
                [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
            }
            .interaction(
                .value(orbit.projectedValue.turn, gesture: .translation(.horizontal, unit: .points(100)))
                    .reversed(true).range(0...4))
            let field = showsTurn?.wrappedValue == true ? \Orbit.turn : field
            let slider = Slider(orbit.projectedValue[dynamicMember: field]).minimum(0).maximum(4)
            let stands = shown?.wrappedValue ?? true

            return VStack {
                if sliderFirst, stands { slider }
                layout
                if !sliderFirst, stands { slider }
                if let wholeLaw { Text("whole").motionLaw(wholeLaw, for: orbit.projectedValue) }
            }
            .motionLaw(law, for: orbit.projectedValue.zoom)
            .motionLaw(.eased(.milliseconds(320), curve: .linear), for: orbit.projectedValue.turn)
            .node
        }
    }

    private func slider() throws -> MountedElement { try XCTUnwrap(bench.element(.slider)) }

    // MARK: - One channel

    /// THE THUMB IS A LANE OF ITS OWNER'S CHANNEL, whichever of the two was mounted first: one channel, and the
    /// thumb stands at the zoom.
    func testASliderOnAFieldIsALaneOfItsOwnersChannel() throws {
        for sliderFirst in [true, false] {
            let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
            bench.laid(page(orbit, sliderFirst: sliderFirst))

            XCTAssertEqual(bench.runtime?.stateChannels.count, 1, "the thumb opened a channel of its own")
            XCTAssertEqual(try slider().number(value), 2, "slider first: \(sliderFirst)")
            XCTAssertEqual(bench.standing?.value, [1, 2], "the layout's lanes stand whole, slider first: \(sliderFirst)")
        }
    }

    /// A WRITE OF THE FIELD MOVES THE THUMB WITH THE LAYOUT, FRAME FOR FRAME, and a write of another field leaves
    /// the thumb where it stands.
    func testAWriteOfTheFieldMovesTheThumbWithTheLayout() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        bench.laid(page(orbit))
        let thumb = try slider()

        orbit.wrappedValue.zoom = 4
        bench.runtime?.pump.turn()
        for _ in 0..<10 {
            bench.cycle()
            XCTAssertEqual(thumb.number(value), bench.standing?.value[1], "the thumb and the layout's zoom parted")
        }
        let half = try XCTUnwrap(thumb.number(value))
        XCTAssertTrue(half > 2.5 && half < 3.6, "half the 320 milliseconds on: \(half)")

        orbit.wrappedValue.turn = 3
        bench.frames(40)
        XCTAssertEqual(thumb.number(value), 4)
        XCTAssertEqual(bench.standing?.value, [3, 4])
    }

    /// THE THUMB TAKEN BY THE USER MOVES ITS LANE ALONE: the zoom stands where the user put it, the state holds
    /// it, and the turn goes on its way.
    func testTheThumbTakenMovesItsLaneAlone() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        bench.laid(page(orbit))
        let thumb = try slider()
        let runtime = try XCTUnwrap(bench.runtime)

        orbit.wrappedValue.turn = 3
        runtime.pump.turn()
        bench.frames(6)
        thumb.reportUserChange(value, .valueChanged, .number(3.5), in: runtime)
        bench.cycle()

        let standing = try XCTUnwrap(bench.standing)
        XCTAssertEqual(standing.value[1], 3.5, "the zoom where the user put it")
        XCTAssertEqual(standing.destination[1], 3.5)
        XCTAssertTrue(standing.value[0] > 1 && standing.value[0] < 3, "the turn on its way: \(standing.value)")
        XCTAssertEqual(orbit.wrappedValue, Orbit(turn: 3, zoom: 3.5), "the state holds the user's zoom")

        bench.frames(40)
        XCTAssertEqual(bench.standing?.value, [3, 3.5], "the turn arrived, the zoom stayed")
        XCTAssertEqual(thumb.number(value), 3.5)
    }

    /// THE THUMB'S VELOCITY IS ITS LANE'S: it goes while its field travels, and stands while another does.
    func testTheThumbsVelocityIsItsLanes() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        bench.laid(page(orbit))
        let thumb = try slider()

        orbit.wrappedValue.turn = 3
        bench.runtime?.pump.turn()
        bench.frames(5)
        XCTAssertEqual(thumb.velocity(of: value), 0, "the turn travels, not the thumb's zoom")

        orbit.wrappedValue.zoom = 4
        bench.runtime?.pump.turn()
        bench.frames(5)
        XCTAssertEqual(thumb.velocity(of: value), 2 / 0.32, accuracy: 0.01, "two units in 320 milliseconds")
    }

    /// WHAT THE CORE HEARS OF THE CHANNEL NAMES THE STATE WHOLE, whichever wore it first or asked last: a property
    /// wearing a lane never becomes the channel's own binding.
    func testTheChannelIsKnownByItsStateWhole() throws {
        let standing = HostChannelLanes(
            value: [1, 2], destination: [1, 4], velocity: [0, 0],
            law: .eased(.milliseconds(320), curve: .linear), completion: nil, stopped: 0)
        let whole = HostStateAttachment(state: 7, direction: .inOut, door: .animated, laneKind: .number)
        let lane = HostStateAttachment(state: 7, direction: .inOut, door: .animated, laneKind: .number, lane: 1)

        for order in [[whole, lane], [lane, whole], [lane]] {
            let animator = Animator()
            let channels = StateChannels(animator: animator)
            channels.attach(7)
            for attachment in order {
                _ = channels.standingValue(
                    for: attachment, from: HostBoundary.value(of: standing), now: 0, reducesMotion: false)
            }
            channels.follow(animator.advance(to: 100))

            let said = try XCTUnwrap(channels.takeFrames().last)
            XCTAssertNil(said.attachment.lane, "the channel took a lane's attachment for its own: \(order.map(\.lane))")
            XCTAssertEqual(said.standing.value.count, 2)
        }
    }

    /// A HAND ON THE FIELD MOVES A THUMB ON THE SAME FIELD: the thumb stands under the hand frame for frame.
    func testAHandOnTheFieldMovesAThumbOnIt() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        bench.laid(page(orbit, showing: \.turn))
        let thumb = try slider()

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -140, y: 0))

        XCTAssertEqual(bench.runtime?.stateChannels.count, 1)
        XCTAssertEqual(try XCTUnwrap(thumb.number(value)), 2.4, accuracy: 0.000_1, "the thumb under the hand")
        XCTAssertEqual(bench.standing?.value[1], 2, "the zoom untouched")
    }

    /// A THUMB THAT JOINS HALF WAY STANDS WHERE ITS LANE DOES, and one that leaves takes no channel with it.
    func testAThumbJoinsWhereItsLaneStandsAndLeavesTheChannel() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        let shown = State(wrappedValue: false)
        bench.laid(page(orbit, shown: shown))
        XCTAssertNil(bench.element(.slider))

        orbit.wrappedValue.zoom = 4
        bench.runtime?.pump.turn()
        bench.frames(10)
        shown.wrappedValue = true
        bench.runtime?.pump.turn()
        bench.cycle()

        let thumb = try slider()
        let joined = try XCTUnwrap(thumb.number(value))
        XCTAssertEqual(joined, bench.standing?.value[1], "the late thumb stands where its lane does")
        XCTAssertTrue(joined > 2.5 && joined < 4, "on its way: \(joined)")
        XCTAssertEqual(bench.runtime?.stateChannels.count, 1)

        shown.wrappedValue = false
        bench.runtime?.pump.turn()
        bench.frames(30)
        XCTAssertNil(bench.element(.slider))
        XCTAssertEqual(bench.runtime?.stateChannels.count, 1, "the layout keeps the channel")
        XCTAssertEqual(bench.standing?.value, [1, 4])
    }

    /// A THUMB ALONE ON AN AXIS, with no layout showing the state: one channel of the owner's numbers, the thumb
    /// at its own, a write of the field moving it and the user's take landing in the state.
    func testAThumbAloneOnAnAxisIsItsOwnersLane() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        bench.mounted { Slider(orbit.projectedValue.zoom).minimum(0).maximum(4).node }
        let thumb = try slider()
        let runtime = try XCTUnwrap(bench.runtime)
        XCTAssertEqual(runtime.stateChannels.count, 1)
        XCTAssertEqual(thumb.number(value), 2)

        orbit.wrappedValue.zoom = 4
        runtime.pump.turn()
        bench.frames(60)
        XCTAssertEqual(thumb.number(value), 4)

        thumb.reportUserChange(value, .valueChanged, .number(0.5), in: runtime)
        bench.cycle()
        XCTAssertEqual(orbit.wrappedValue, Orbit(turn: 1, zoom: 0.5))
        XCTAssertEqual(thumb.number(value), 0.5)
    }

    /// A SCROLLER'S OFFSET AND A THUMB ON ITS y ARE ONE CHANNEL, a point's field being its lane: the user's scroll puts
    /// the thumb where the scroller stands, and the thumb taken scrolls, the other way left as it was.
    func testAThumbOnAScrollersOffsetStandsWhereTheScrollerDoes() throws {
        let offset = State(wrappedValue: Point(x: 5, y: 0))
        bench.mounted {
            VStack {
                ScrollView { Text("long") }.scrollOffset(offset.projectedValue)
                Slider(offset.projectedValue.y).maximum(400)
            }
            .node
        }
        let (thumb, strip) = (try slider(), try XCTUnwrap(bench.element(.scrollView)))
        let runtime = try XCTUnwrap(bench.runtime)
        XCTAssertEqual(runtime.stateChannels.count, 1, "the thumb opened a channel of its own")

        strip.reportScrolled(from: Point(x: 5, y: 0), to: Point(x: 5, y: 120), in: runtime)
        bench.cycle()
        XCTAssertEqual(offset.wrappedValue, Point(x: 5, y: 120))
        XCTAssertEqual(thumb.number(value), 120, "the thumb stands where the user scrolled")

        thumb.reportUserChange(value, .valueChanged, .number(300), in: runtime)
        bench.cycle()
        XCTAssertEqual(offset.wrappedValue, Point(x: 5, y: 300))
        XCTAssertEqual(strip.driven[.scrollOffset].flatMap { runtime.stateChannels.standing($0.state) }?.value, [5, 300],
                       "the scroller stands where the thumb was put")
    }

    /// A THUMB BOUND AGAIN TO ANOTHER AXIS OF THE SAME STATE SHOWS THAT ONE: the channel is the same, and the
    /// thumb stands at the turn.
    func testAThumbBoundAgainToAnotherAxisShowsThatOne() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        let showsTurn = State(wrappedValue: false)
        bench.laid(page(orbit, showsTurn: showsTurn))
        XCTAssertEqual(try slider().number(value), 2)

        showsTurn.wrappedValue = true
        bench.runtime?.pump.turn()
        bench.cycle()

        XCTAssertEqual(try slider().number(value), 1, "the thumb kept the lane it wore before")
        XCTAssertEqual(bench.runtime?.stateChannels.count, 1)
    }
}

extension FieldLaneCycleTests {
    /// A STOP THROUGH THE FIELD'S CHANNEL STOPS ITS LANE ALONE: the zoom stands where it was, the state holds
    /// that, and the turn travels on to where it was going.
    func testAStopThroughTheFieldsChannelStopsItsLaneAlone() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        bench.laid(page(orbit))
        let thumb = try slider()
        let zoom = try XCTUnwrap(orbit.projectedValue.zoom.motionChannel)

        let run = try zoom.move(to: 4)
        orbit.wrappedValue.turn = 3
        bench.runtime?.pump.turn()
        bench.frames(8)

        try zoom.stop()
        let stood = orbit.wrappedValue.zoom
        XCTAssertTrue(stood > 2 && stood < 4, "the state holds where the zoom stood: \(stood)")
        XCTAssertEqual(orbit.wrappedValue.turn, 3, "the turn's destination stands")
        bench.runtime?.pump.turn()
        bench.cycle()
        XCTAssertEqual(run.resultSoFar, .stopped)
        XCTAssertEqual(thumb.number(value), stood)

        bench.frames(40)
        XCTAssertEqual(bench.standing?.value, [3, stood], "the turn arrived, the zoom stayed stopped")
    }

    /// A MOVEMENT SENT THROUGH THE FIELD'S CHANNEL IS THE LANE'S: the zoom travels under the law declared for the
    /// field - 640 milliseconds, not the turn's 320 - the turn stands, and the movement ends as the lane
    /// arrives.
    func testAMovementSentThroughTheFieldsChannelIsTheLanes() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        bench.laid(page(orbit, law: .eased(.milliseconds(640), curve: .linear)))
        let thumb = try slider()

        let run = try XCTUnwrap(orbit.projectedValue.zoom.motionChannel).move(to: 4)
        XCTAssertEqual(orbit.wrappedValue, Orbit(turn: 1, zoom: 4), "the owner holds the destination at once")
        bench.runtime?.pump.turn()
        bench.frames(10)
        let quarter = try XCTUnwrap(thumb.number(value))
        XCTAssertEqual(quarter, 2.5, accuracy: 0.15, "a quarter of the field's law on, not half the turn's")
        XCTAssertNil(run.resultSoFar, "under way")
        XCTAssertEqual(bench.standing?.value[0], 1, "the turn stands")

        bench.frames(40)
        XCTAssertEqual(thumb.number(value), 4)
        XCTAssertEqual(run.resultSoFar, .reached)
    }

    /// LAWS THAT DIFFER ON THE STATE AND ON ITS FIELD REFUSE A COMMAND OF THE FIELD THAT ANIMATES, before
    /// anything is written; `.none` puts the field there all the same - under a hand holding another axis, which
    /// stays under the hand.
    func testDifferingLawsRefuseTheFieldsCommandAndNonePutsIt() throws {
        let orbit = State(wrappedValue: Orbit(turn: 1, zoom: 2))
        bench.laid(page(
            orbit, law: .eased(.milliseconds(640), curve: .linear),
            wholeLaw: .eased(.milliseconds(200), curve: .linear)))
        let thumb = try slider()
        let zoom = try XCTUnwrap(orbit.projectedValue.zoom.motionChannel)

        XCTAssertEqual(try zoom.move(to: 4).resultSoFar, .notStarted(.conflictingDeclarations))
        XCTAssertEqual(orbit.wrappedValue.zoom, 2, "refused before anything is written")

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: -140, y: 0))
        let put = try zoom.move(to: 4, .none)
        bench.runtime?.pump.turn()
        bench.cycle()

        XCTAssertEqual(thumb.number(value), 4, "put there at once")
        XCTAssertEqual(put.resultSoFar, .reached)
        XCTAssertEqual(try XCTUnwrap(bench.standing).value[0], 2.4, accuracy: 0.000_1, "the turn stays under the hand")
    }
}

/// A phase of two axes: how far a ring is turned, and how near it stands.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}
