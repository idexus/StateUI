// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// What a command through a binding's channel does to the state, in the core: a stop takes where the views stand,
/// or throws and leaves the movement going; a conversion's result goes back to its sources whole or not at all;
/// a refusal is answered before anything is written.
@MainActor
final class ChannelMovementTests: XCTestCase {
    private var model = Model()
    private var generation: Int32 = 0

    override func setUp() async throws {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        model = Model()
        held = model
        Renderer.shared.setApplication(ChannelsApplication())
        generation = Renderer.shared.renderHost(baseline: 0).generation
    }

    override func tearDown() async throws {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
    }

    /// The next message, as the host that holds the last one is given it.
    private func message() {
        generation = Renderer.shared.renderHost(baseline: generation).generation
    }

    /// The host shows `state` at `value` on its way: a frame's report, as its channel says it.
    private func shown<Value: ChannelValue>(_ state: Binding<Value>, at value: Value) throws {
        let image = try XCTUnwrap(state.storage.shownChannel)
        var lanes = try XCTUnwrap(state.storage.channelLanes)
        lanes.value = value
        Renderer.shared.board.told(
            ImageBytes.bytes(of: lanes.carried(in: .current)), mask: ChannelLanes<Value>.mask(of: .value), to: image)
    }

    private let eased = MotionLaw.eased(.milliseconds(260), curve: .linear)

    // MARK: - A stop

    /// A STOP TAKES WHERE THE HOST LAST SHOWED THE STATE: the state holds that value at once, and the host is told
    /// the number stands there, bound nowhere else.
    func testAStopTakesWhereTheViewsStand() throws {
        let channel = try XCTUnwrap(model.$fade.motionChannel)
        try channel.move(to: 0.2, eased)
        try shown(model.$fade, at: 0.6)
        let before = try XCTUnwrap(model.$fade.storage.channelLanes).stopped

        try channel.stop()

        XCTAssertEqual(model.fade, 0.6, "the state takes where its views stood")
        let lanes = try XCTUnwrap(model.$fade.storage.channelLanes)
        XCTAssertEqual([lanes.value, lanes.destination], [0.6, 0.6], "bound for where it stands")
        XCTAssertEqual(lanes.stopped, before + 1)
    }

    /// A STOP OF A STATE AT REST WRITES NOTHING: no counter raised, no message asked for.
    func testAStopOfAStateAtRestWritesNothing() throws {
        let before = try XCTUnwrap(model.$fade.storage.channelLanes)

        try XCTUnwrap(model.$fade.motionChannel).stop()

        XCTAssertEqual(model.$fade.storage.channelLanes, before)
        XCTAssertFalse(Renderer.shared.needsRender)
    }

    /// A STOP THE STATE WILL NOT TAKE THROWS, AND THE MOVEMENT GOES ON: the value its views stand at is refused,
    /// so the state keeps where it is going and nothing is told to stop.
    func testAStopTheStateRefusesThrowsAndTheMovementGoesOn() throws {
        let channel = try XCTUnwrap(model.$fade.motionChannel)
        let run = try channel.move(to: 0.2, eased)
        try shown(model.$fade, at: 0.6)
        let before = try XCTUnwrap(model.$fade.storage.channelLanes)
        model.$fade.storage.refuses = { $0 == 0.6 ? "channels.fade will not stand at 0.6" : nil }

        XCTAssertThrowsError(try channel.stop()) { error in
            guard case StateUIError.notPerformed = error else { return XCTFail("\(error)") }
        }

        XCTAssertEqual(model.fade, 0.2)
        XCTAssertNil(run.resultSoFar, "the movement goes on")
        XCTAssertEqual(model.$fade.storage.channelLanes, before)
    }

    /// A STOP OF A CONVERSION'S RESULT GOES BACK TO ITS SOURCE: with no way back it throws and the source stands,
    /// with one the source takes what the stopped value makes of it.
    func testAStopOfAConversionsResultGoesBackToItsSource() throws {
        model.level = 0.9
        message()
        let width = try XCTUnwrap(model.barWidth), span = try XCTUnwrap(model.rodWidth)
        XCTAssertEqual(width.storage.channelLanes?.destination, 260, "the result is on its way")

        try shown(width, at: 200)
        XCTAssertThrowsError(try XCTUnwrap(width.motionChannel).stop(), "no way back")
        XCTAssertEqual(model.level, 0.9, "the source stands")

        try shown(span, at: 200)
        try XCTUnwrap(span.motionChannel).stop()
        XCTAssertEqual(model.level, 0.6, accuracy: 0.000_1, "written back: (200 - 80) / 200")
        XCTAssertEqual(span.storage.channelLanes?.destination, 200)
    }

    // MARK: - A movement

    /// A LAYOUT'S PARAMETERS MOVE IN THEIR OWN TYPE: the channel of the state the layout was given takes the
    /// parameters whole, and the state holds them at once.
    func testALayoutsParametersMoveInTheirOwnType() throws {
        let channel: MotionChannel<Orbit> = try XCTUnwrap(model.$orbit.motionChannel)

        let run = try channel.move(to: Orbit(turn: 2, zoom: 0.5), eased)

        XCTAssertEqual(model.orbit, Orbit(turn: 2, zoom: 0.5))
        XCTAssertNil(run.resultSoFar)
        XCTAssertEqual(model.$orbit.storage.channelLanes?.law, eased)
    }

    /// A DESTINATION THE STATE REFUSES IS NO MOVEMENT: the state stands.
    func testADestinationTheStateRefusesIsNoMovement() throws {
        model.$fade.storage.refuses = { $0 < 0 ? "channels.fade takes nothing below zero" : nil }

        let run = try XCTUnwrap(model.$fade.motionChannel).move(to: -1, eased)

        XCTAssertEqual(run.resultSoFar, .notStarted(.invalidDestination))
        XCTAssertEqual(model.fade, 1)
    }

    /// A RESULT WITH A WAY BACK WRITES ITS SOURCE, AND TRAVELS: the source holds what the destination makes of it
    /// at once.
    func testAMovementOfAResultWithAWayBackWritesItsSource() throws {
        let span = try XCTUnwrap(model.rodWidth)

        let run = try XCTUnwrap(span.motionChannel).move(to: 180, eased)

        XCTAssertEqual(model.level, 0.5, "written back whole: 80 + 200 * 0.5")
        XCTAssertNil(run.resultSoFar)
    }

    /// A RESULT OF SEVERAL SOURCES GOES BACK TO THEM WHOLE OR NOT AT ALL: one source refusing what the destination
    /// makes of it leaves the other unwritten too, and a destination both take is written into both at once.
    func testAMovementOfAResultOfSeveralSourcesIsWrittenWholeOrNotAtAll() throws {
        let total = try XCTUnwrap(model.clockWidth)
        let channel = try XCTUnwrap(total.motionChannel)
        model.$minutes.storage.refuses = { $0 > 45 ? "channels.minutes take no more than 45" : nil }

        let refused = try channel.move(to: 170, eased)
        XCTAssertEqual(refused.resultSoFar, .notStarted(.invalidDestination), "2 hours and 50 minutes")
        XCTAssertEqual([model.hours, model.minutes], [1, 30], "the hours were written though the minutes refused")

        let run = try channel.move(to: 130, eased)
        XCTAssertEqual([model.hours, model.minutes], [2, 10])
        XCTAssertNil(run.resultSoFar)
    }

    /// LAWS THAT DISAGREE REFUSE A MOVEMENT THAT ANIMATES before anything is written; `.none` goes through.
    func testAMovementUnderDisagreeingLawsIsRefused() throws {
        model.disagreeing = true
        message()
        let channel = try XCTUnwrap(model.$fade.motionChannel)

        XCTAssertEqual(try channel.move(to: 0.2, eased).resultSoFar, .notStarted(.conflictingDeclarations))
        XCTAssertEqual(try channel.move(to: 0.2).resultSoFar, .notStarted(.conflictingDeclarations))
        XCTAssertEqual(model.fade, 1)

        try channel.move(to: 0.2, .none)
        XCTAssertEqual(model.fade, 0.2)
    }

    // MARK: - Where no command is taken

    /// A command thrown back as not performed, for the reason that says `why`.
    private func refused<T>(_ why: String, line: UInt = #line, _ command: () throws -> T) {
        XCTAssertThrowsError(try command(), line: line) { error in
            guard case StateUIError.notPerformed(_, let reason) = error else { return XCTFail("\(error)", line: line) }
            XCTAssertTrue(reason.contains(why), reason, line: line)
        }
    }

    /// A CONVERSION'S ARITHMETIC COMMANDS NOTHING: it is worked out, and may be worked out again - a movement or
    /// a stop sent from it is thrown back, of a state and of one of its numbers alike, and nothing is written.
    func testAConversionsArithmeticCommandsNothing() throws {
        let channel = try XCTUnwrap(model.$fade.motionChannel)
        let turn = try XCTUnwrap(model.$orbit.turn.motionChannel)
        try channel.move(to: 0.4, eased)
        let before = try XCTUnwrap(model.$fade.storage.channelLanes)
        var worked = 0
        let doubled = model.$level.convert { level -> Double in
            worked += 1
            self.refused("arithmetic") { try channel.move(to: 0.2) }
            self.refused("arithmetic") { try channel.stop() }
            self.refused("arithmetic") { try turn.move(to: 3) }
            return level * 2
        }

        XCTAssertEqual(doubled.wrappedValue, 0.8)

        XCTAssertTrue(worked > 0, "the arithmetic never ran")
        XCTAssertEqual(model.fade, 0.4)
        XCTAssertEqual(model.$fade.storage.channelLanes, before, "the movement under way goes on as it was")
        XCTAssertEqual(model.orbit.turn, 0)
    }

    /// A CLOSING HOST TAKES NO COMMAND: what runs as the application's host closes sends no movement and stops
    /// none, and the state stands as it stood.
    func testAClosingHostTakesNoCommand() throws {
        let channel = try XCTUnwrap(model.$fade.motionChannel)
        let turn = try XCTUnwrap(model.$orbit.turn.motionChannel)
        try channel.move(to: 0.4, eased)
        let before = try XCTUnwrap(model.$fade.storage.channelLanes)

        HostTeardown().collect {
            self.refused("closing") { try channel.move(to: 0.2) }
            self.refused("closing") { try channel.stop() }
            self.refused("closing") { try turn.move(to: 3) }
        }

        XCTAssertEqual(model.fade, 0.4)
        XCTAssertEqual(model.$fade.storage.channelLanes, before, "the movement under way goes on as it was")
        XCTAssertEqual(model.orbit.turn, 0)
    }
}

/// The parameters of the layout under test.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}

/// What the page under test shows.
@MainActor
private final class Model {
    static let law = MotionLaw.eased(.milliseconds(900), curve: .linear)
    static let other = MotionLaw.eased(.milliseconds(120), curve: .linear)

    @State var fade = 1.0
    @State var level = 0.4
    @State var orbit = Orbit()
    @State var disagreeing = false
    @State var hours = 1.0
    @State var minutes = 30.0

    /// The conversions' results the page shows, as the page made them: with no way back, with one, and of two
    /// sources.
    var barWidth: Binding<Double>?
    var rodWidth: Binding<Double>?
    var clockWidth: Binding<Double>?

    func made(_ bar: Binding<Double>, _ rod: Binding<Double>, _ clock: Binding<Double>) {
        (barWidth, rodWidth, clockWidth) = (bar, rod, clock)
    }
}

@MainActor private var held = Model()

private struct ChannelsApplication: Application {
    var body: some Scene { WindowGroup { ChannelsPage() } }
}

private struct ChannelsPage: View {
    var body: some View {
        let model = held
        let width = model.$level.convert { 80 + 200 * $0 }
        let span = model.$level.convert({ 80 + 200 * $0 }, back: { ($0 - 80) / 200 })
        let total = Binding<Double>.multi(model.$hours, model.$minutes).convert(
            { $0 * 60 + $1 }, back: { (($0 / 60).rounded(.down), $0.truncatingRemainder(dividingBy: 60)) })
        let _ = model.made(width, span, total)

        VStack {
            VStack { Text("panel") }.opacity(model.$fade).id("panel")
            Rectangle().width(width).id("bar")
            Rectangle().width(span).id("rod")
            Rectangle().width(total).id("clock")
            PlacementLayout([1], parameters: model.$orbit) { Text("\($0)") } placements: { _, _ in
                [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
            }
            .id("board")
            VStack {}.motionLaw(Model.law, for: model.$fade).id("law")
            if model.disagreeing { VStack {}.motionLaw(Model.other, for: model.$fade).id("other") }
        }
    }
}
