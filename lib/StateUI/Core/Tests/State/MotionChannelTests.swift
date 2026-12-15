// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI

/// A binding's channel, in the core: there while a view shows the state and no longer; asking for it makes
/// nothing; a command through it is the state's own movement, and a handle kept past its views refuses and writes
/// nothing.
@MainActor
final class MotionChannelTests: XCTestCase {
    private var model = Model()
    private var generation: Int32 = 0

    override func setUp() async throws {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        model = Model()
        held = model
        Renderer.shared.setApplication(ChannelApplication())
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

    private let eased = MotionLaw.eased(.milliseconds(260), curve: .linear)

    /// A STATE SHOWN ONLY AS A PLAIN VALUE HAS NO CHANNEL: a slider's maximum carries the value as it stands, which
    /// nothing walks, so there is nothing to send a movement through - a derived one's sources untouched - and an
    /// assignment is the whole of it.
    func testAStateShownOnlyAsAPlainValueHasNoChannel() {
        let limit = State(wrappedValue: 0.2)
        let doubled = limit.projectedValue.convert({ $0 * 2 }, back: { $0 / 2 })
        Renders().render(stack([
            Slider(0.5).maximum(limit.projectedValue).node, Slider(0.5).maximum(doubled).node,
        ], id: "root"))

        XCTAssertTrue(limit.storage.carried, "the host carries it")
        XCTAssertNil(limit.projectedValue.motionChannel, "but no channel animates it")
        XCTAssertNil(doubled.motionChannel, "nor the converted one")
        XCTAssertEqual(limit.wrappedValue, 0.2, "and nothing was written")
    }

    /// A STATE NOTHING SHOWS HAS NO CHANNEL, AND ASKING MAKES NOTHING: no image, no source of a field, no number.
    func testAStateNothingShowsHasNoChannelAndAskingMakesNothing() {
        let apart = Model()

        XCTAssertNil(apart.$width.motionChannel)
        XCTAssertNil(apart.$draft.progress.motionChannel)
        XCTAssertNil(apart.$orbit.zoom.motionChannel)

        XCTAssertNil(apart.$width.storage.image, "the ask carried the state")
        XCTAssertNil(apart.$draft.storage.madeParts, "the ask made the field a source")
        XCTAssertNil(apart.$orbit.storage.image, "the ask carried the axis's owner")
        XCTAssertNil(apart.$orbit.storage.madeParts, "the ask made the axis a source of its own")
    }

    /// A STATE A VIEW SHOWS HAS A CHANNEL, AND A COMMAND IS THE STATE'S MOVEMENT: the destination written at
    /// once, the movement answered as the host ends it.
    func testACommandIsTheStatesMovement() throws {
        let channel = try XCTUnwrap(model.$width.motionChannel)

        let run = try channel.move(to: 200, eased)

        XCTAssertEqual(model.width, 200)
        XCTAssertNil(run.resultSoFar, "under way until the host says")
        let lanes = try XCTUnwrap(model.$width.storage.channelLanes)
        XCTAssertEqual(lanes.destination, 200)
        XCTAssertEqual(lanes.law, eased)
        let id = try XCTUnwrap(Int(exactly: lanes.completion))
        XCTAssertTrue(HostBoundary.complete(id, as: .animated))
        XCTAssertEqual(run.resultSoFar, .reached(.animated))
    }

    /// A COMMAND NAMING NO MOTION, OR `.inherited`, TRAVELS UNDER THE LAW DECLARED FOR THE BINDING.
    func testACommandNamingNoMotionTravelsUnderTheBindingsLaw() throws {
        let channel = try XCTUnwrap(model.$width.motionChannel)

        try channel.move(to: 200)
        XCTAssertEqual(model.$width.storage.channelLanes?.law, Model.law)

        try channel.move(to: 220, .inherited)
        XCTAssertEqual(model.$width.storage.channelLanes?.law, Model.law, "`.inherited` is the usual choice")
    }

    /// A FIELD'S CHANNEL WRITES ITS RECORD, THE REST OF IT STANDING.
    func testAFieldsChannelWritesItsRecord() throws {
        let channel = try XCTUnwrap(model.$draft.progress.motionChannel)

        try channel.move(to: 0.9, eased)

        XCTAssertEqual(model.draft.progress, 0.9)
        XCTAssertEqual(model.draft.title, "Draft")
    }

    /// AN AXIS FIELD'S CHANNEL IS ITS OWNER'S, THAT NUMBER ALONE SENT ON: no source of the field's own is made.
    func testAnAxisFieldsChannelSendsThatNumberAlone() throws {
        let channel = try XCTUnwrap(model.$orbit.zoom.motionChannel)
        let stamp = model.$orbit.storage.stamp
        XCTAssertNoThrow(try channel.stop())
        XCTAssertEqual(model.$orbit.storage.stamp, stamp, "a stop at rest wrote the state")

        let run = try channel.move(to: 2, eased)

        XCTAssertEqual(model.orbit.zoom, 2)
        XCTAssertEqual(model.orbit.turn, 0)
        XCTAssertNil(model.$orbit.storage.madeParts, "the axis became a source of its own")

        try channel.stop()
        XCTAssertEqual(model.orbit.zoom, 1, "stopped where the host shows it: it never set out")
        XCTAssertEqual(model.orbit.turn, 0)
        XCTAssertNil(run.resultSoFar, "the host answers the movement it is told was stopped")
    }

    /// A CONVERSION'S RESULT WITH NO WAY BACK HAS A CHANNEL THAT REFUSES: nothing is written.
    func testAResultWithNoWayBackRefuses() throws {
        let channel = try XCTUnwrap(model.span?.motionChannel, "a view shows the result")

        let run = try channel.move(to: 100)

        XCTAssertEqual(run.resultSoFar, .notStarted(.readOnlyConversion))
        XCTAssertEqual(model.level, 0.4)
    }

    /// A HANDLE KEPT PAST ITS VIEWS REFUSES AND WRITES NOTHING: gone with the last view showing the state, and
    /// not come back with the next one - whose channel is another, asked for again.
    func testAHandleKeptPastItsViewsRefusesAndWritesNothing() throws {
        let whole = try XCTUnwrap(model.$width.motionChannel)
        let field = try XCTUnwrap(model.$draft.progress.motionChannel)
        let axis = try XCTUnwrap(model.$orbit.zoom.motionChannel)

        func refused(_ when: String) throws {
            XCTAssertEqual(try whole.move(to: 300).resultSoFar, .notStarted(.noConsumer), when)
            XCTAssertEqual(try field.move(to: 0.9).resultSoFar, .notStarted(.noConsumer), when)
            XCTAssertEqual(try axis.move(to: 2).resultSoFar, .notStarted(.noConsumer), when)
            for stop in [whole.stop, field.stop, axis.stop] {
                XCTAssertThrowsError(try stop(), when) { error in
                    guard case StateUIError.notPerformed = error else { return XCTFail("\(error) \(when)") }
                }
            }
            XCTAssertEqual(model.width, 140, when)
            XCTAssertEqual(model.draft.progress, 0.2, when)
            XCTAssertEqual(model.orbit.zoom, 1, when)
        }

        model.shown = false
        message()
        XCTAssertNil(model.$width.motionChannel)
        XCTAssertNil(model.$draft.progress.motionChannel)
        XCTAssertNil(model.$orbit.zoom.motionChannel)
        try refused("with nothing showing the state")

        model.shown = true
        message()
        try refused("with the state shown again")

        try XCTUnwrap(model.$width.motionChannel).move(to: 300)
        try XCTUnwrap(model.$draft.progress.motionChannel).move(to: 0.9)
        try XCTUnwrap(model.$orbit.zoom.motionChannel).move(to: 2)
        XCTAssertEqual(model.width, 300)
        XCTAssertEqual(model.draft.progress, 0.9)
        XCTAssertEqual(model.orbit.zoom, 2)
    }

    /// A POSITION ITS COLLECTION LOST ENDS WHAT MOVED THERE AND THE HANDLE TAKEN ON IT: the movement `.detached`,
    /// no channel to ask for while nothing stands there, and the element that comes to stand there another's.
    func testAPositionLostEndsItsMovementAndItsHandle() throws {
        let second = model.$rows[1]
        let kept = try XCTUnwrap(second.motionChannel, "a slider shows the second row")
        let run = try kept.move(to: 0.9, eased)
        XCTAssertEqual(model.rows, [0.1, 0.9, 0.3])

        model.rows = [0.1]
        XCTAssertEqual(run.resultSoFar, .detached, "what moved there went with the position")
        XCTAssertNil(second.motionChannel, "nothing stands there")
        XCTAssertEqual(try kept.move(to: 0.5).resultSoFar, .notStarted(.noConsumer))
        XCTAssertEqual(model.rows, [0.1])

        model.rows = [0.1, 0.4]
        message()
        let standing = try XCTUnwrap(second.storage.channelLanes)
        XCTAssertEqual([standing.value, standing.destination], [0.4, 0.4], "what stands there now, still")
        XCTAssertEqual(try kept.move(to: 0.5).resultSoFar, .notStarted(.noConsumer), "the position back is another's")
        XCTAssertEqual(model.rows, [0.1, 0.4])

        try XCTUnwrap(second.motionChannel).move(to: 0.5)
        XCTAssertEqual(model.rows, [0.1, 0.5])
    }

    /// A MODEL EXCHANGED BEHIND AN OBJECT - HEARD ONLY ONCE ITS SETTER HAS RETURNED - IS CAUGHT UP BEFORE A
    /// COMMAND: the handle taken on the model before refuses in that same turn, and the new model's setter has
    /// not run.
    func testAModelExchangedBehindAnObjectIsCaughtUpBeforeACommand() throws {
        let kept = try XCTUnwrap(model.$rig.dial.level.motionChannel, "a slider shows the level")
        let (first, second) = (model.rig.dial, Dial())

        model.rig.dial = second

        XCTAssertEqual(try kept.move(to: 0.9).resultSoFar, .notStarted(.noConsumer))
        XCTAssertEqual([first.sets, second.sets], [0, 0], "a setter ran for a handle of the model before")
    }

    /// A STOP IS CAUGHT UP WITH THE MODEL AS A MOVEMENT IS: asked first in the turn the model was exchanged, it
    /// throws.
    func testAStopIsCaughtUpWithAnExchangedModelToo() throws {
        let kept = try XCTUnwrap(model.$rig.dial.level.motionChannel)

        model.rig.dial = Dial()

        XCTAssertThrowsError(try kept.stop()) { error in
            guard case StateUIError.notPerformed = error else { return XCTFail("\(error)") }
        }
    }

    /// ASKING IN A BODY READS NOTHING: the body is built again neither as the channel comes and goes nor as the
    /// state is written.
    func testAskingInABodyReadsNothing() {
        XCTAssertEqual(model.asked, 1)

        model.shown = false
        message()
        model.shown = true
        message()
        model.width = 180
        message()

        XCTAssertEqual(model.asked, 1, "the ask made its body a reader")
    }

    /// A SUPERSEDED RUN'S COMMAND THROWS ITS CANCELLATION, with nothing written.
    func testASupersededRunsCommandThrowsCancellation() throws {
        let channel = try XCTUnwrap(model.$width.motionChannel)
        let run = HandlerRun()
        run.supersede()

        try HandlerRun.$current.withValue(run) {
            XCTAssertThrowsError(try channel.move(to: 300)) { XCTAssertTrue($0 is CancellationError, "\($0)") }
            XCTAssertThrowsError(try channel.stop()) { XCTAssertTrue($0 is CancellationError, "\($0)") }
        }
        XCTAssertEqual(model.width, 140)
    }
}

/// A record one field of which a view shows.
private struct Draft {
    var title = "Draft"
    var progress = 0.2
}

/// A model of the kind another package ships, which counts what its level is set to.
@MainActor @Observable
private final class Dial {
    private var kept = 0.2
    @ObservationIgnored var sets = 0

    var level: Double {
        get { kept }
        set {
            sets += 1
            kept = newValue
        }
    }
}

/// A model holding another, which it may exchange.
@MainActor @Observable
private final class Rig {
    var dial = Dial()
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

    @State var width = 140.0
    @State var draft = Draft()
    @State var orbit = Orbit()
    @State var level = 0.4
    @State var rows = [0.1, 0.2, 0.3]
    @State var rig = Rig()
    @State var shown = true

    /// The conversion's result the page shows, as the page made it.
    var span: Binding<Double>?

    /// How many times the asking view's body was built.
    var asked = 0

    func noteAsked() { asked += 1 }
}

@MainActor private var held = Model()

private struct ChannelApplication: Application {
    var body: some Scene { WindowGroup { ChannelPage() } }
}

private struct ChannelPage: View {
    var body: some View {
        let model = held
        let span = model.$level.convert { 80 + 200 * $0 }
        let _ = model.span = span

        VStack {
            Asker()
            if model.shown {
                Rectangle().width(model.$width).id("bar")
                Rectangle().opacity(model.$draft.progress).id("field")
                Rectangle().width(span).id("span")
                Slider(model.$rows[1]).id("row")
                Slider(model.$rig.dial.level).id("nested")
                PlacementLayout([1], parameters: model.$orbit) { Text("\($0)") } placements: { _, _ in
                    [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
                }
                .id("board")
            }
        }
        .motionLaw(Model.law, for: model.$width)
    }
}

/// A view whose body asks for a channel and reads nothing.
private struct Asker: View {
    var body: some View {
        let _ = held.noteAsked()
        let _ = held.$width.motionChannel

        Text("asker")
    }
}
