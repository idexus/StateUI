// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A movement sent to a view's property through its aim, in the core: what the next message carries of it, who
/// holds its target, and how it ends - with the test answering as the host.
@MainActor
final class LocalMovementTests: XCTestCase {
    private var model = Model()
    private var generation: Int32 = 0

    override func setUp() async throws {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        model = Model()
        held = model
        Renderer.shared.setApplication(PanelApplication())
        generation = Renderer.shared.renderHost(baseline: 0).generation
    }

    override func tearDown() async throws {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
    }

    /// The next message, as the host that holds the last one is given it.
    private func message() -> HostRender {
        let render = Renderer.shared.renderHost(baseline: generation)
        generation = render.generation
        return render
    }

    /// The patch of the panel in `render`; nil where the message says nothing of it.
    private func panel(in render: HostRender) -> HostPatch? {
        render.root.subtree.first { $0.id == .manual("panel") }
    }

    private let eased = Motion.eased(.milliseconds(260), curve: .linear)
    private let width = VisualElementContract.width.token
    private let background = BackgroundElementContract.background.token

    // MARK: - What a message carries

    /// A MOVEMENT IS CARRIED ONCE, AS A PATCH OF ITS ELEMENT: the property with its target, a transition under the
    /// law it was sent with, and the waiter the host answers. The message after it says nothing of the panel.
    func testAMovementIsCarriedOnceAsAPatchOfItsElement() throws {
        let run = try model.panel.move(\.width, to: 200, eased)

        XCTAssertNil(run.outcome, "under way until the host answers")
        XCTAssertTrue(Renderer.shared.needsRender, "a movement asks for its message")
        let carried = try XCTUnwrap(panel(in: message()))
        XCTAssertEqual(carried.props[width], .number(200))
        XCTAssertEqual(carried.transitions[width]?.motion, eased)
        XCTAssertNotNil(carried.transitions[width]?.completion)
        XCTAssertEqual(carried.type, .vStack)

        XCTAssertNil(panel(in: message()), "carried once")
    }

    /// THE HOST'S ANSWER ENDS IT: reached as the host says, once.
    func testTheHostsAnswerEndsTheMovement() throws {
        let run = try model.panel.move(\.width, to: 200, eased)
        let id = try XCTUnwrap(panel(in: message())?.transitions[width]?.completion)

        XCTAssertTrue(HostBoundary.complete(id, as: .animated))

        XCTAssertEqual(run.outcome, .reached(.animated))
        XCTAssertFalse(HostBoundary.complete(id, as: .superseded), "nobody waits a second time")
        XCTAssertEqual(run.outcome, .reached(.animated))
    }

    /// A MOVEMENT WITH NO MOTION SAID MOVES AS A DESCRIBED CHANGE OF THE PROPERTY WOULD: the panel's own rule for a
    /// size, and its own motion for a color.
    func testAMovementWithNoMotionSaidTakesTheViewsOwnRule() throws {
        try model.panel.move(\.width, to: 200)
        try model.panel.move(\.background, to: .color(.red))

        let carried = try XCTUnwrap(panel(in: message()))
        XCTAssertEqual(carried.transitions[width]?.motion, Motion.none, "the panel says its size does not animate")
        XCTAssertEqual(carried.transitions[background]?.motion, .spring(response: .milliseconds(240)))
    }

    /// A MOVEMENT SENT WITH `.none` IS CARRIED WITH ITS WAITER AND A MOTION THAT DOES NOT ANIMATE: the host puts
    /// the property there and answers why.
    func testAMovementSentWithNoneIsCarriedToBePutThere() throws {
        let run = try model.panel.move(\.background, to: .color(.red), .none)

        let sent = try XCTUnwrap(panel(in: message())?.transitions[background])
        XCTAssertEqual(sent.motion, Motion.none, "the call's word, over the panel's spring")
        XCTAssertTrue(HostBoundary.complete(try XCTUnwrap(sent.completion), as: .immediate(.motionDisabled)))
        XCTAssertEqual(run.outcome, .reached(.immediate(.motionDisabled)))
    }

    /// A MOVEMENT FIRST CARRIED BY A COMPLETE MESSAGE KEEPS ITS WAITER: an element such a message brings arrives
    /// at its values with no transition, but a movement sent to it is answered wherever it arrives.
    func testAMovementFirstCarriedByACompleteMessageKeepsItsWaiter() throws {
        let run = try model.panel.move(\.width, to: 200, eased)

        let whole = Renderer.shared.renderHost(baseline: -1)
        generation = whole.generation

        XCTAssertTrue(whole.complete)
        XCTAssertEqual(panel(in: whole)?.props[width], .number(200))
        let id = try XCTUnwrap(panel(in: whole)?.transitions[width]?.completion, "the movement lost its waiter")
        XCTAssertTrue(HostBoundary.complete(id, as: .animated))
        XCTAssertEqual(run.outcome, .reached(.animated))
    }

    // MARK: - Whose the target is

    /// THE SAME DESCRIPTION AGAIN KEEPS THE TARGET AND THE MOVEMENT: the body built again says the width it said,
    /// the host is told nothing of it, and the element made of that build holds what the one before it held - a
    /// complete message still says the target with its waiter, and the host's answer ends the movement.
    func testTheSameDescriptionAgainKeepsTheTarget() throws {
        let run = try model.panel.move(\.width, to: 200, eased)
        let id = try XCTUnwrap(panel(in: message())?.transitions[width]?.completion)

        model.caption = "Another word"
        let after = message()

        XCTAssertNotNil(after.root.subtree.first { $0.props[TextElementContract.text.token] == .string("Another word") })
        XCTAssertNil(panel(in: after)?.props[width], "the width was described as before: nothing to say")
        XCTAssertNil(run.outcome)

        let whole = Renderer.shared.renderHost(baseline: -1)
        generation = whole.generation
        XCTAssertEqual(panel(in: whole)?.props[width], .number(200), "the element built again lost its target")
        XCTAssertEqual(panel(in: whole)?.transitions[width]?.completion, id)
        XCTAssertTrue(HostBoundary.complete(id, as: .animated))
        XCTAssertEqual(run.outcome, .reached(.animated))
    }

    /// A DESCRIPTION THAT SAYS OTHERWISE TAKES THE PROPERTY BACK: the host is told the description, and from
    /// then on the target stands no more - a complete message says the description.
    func testADescriptionThatSaysOtherwiseTakesThePropertyBack() throws {
        try model.panel.move(\.width, to: 200, eased)
        _ = message()

        model.width = 160
        XCTAssertEqual(panel(in: message())?.props[width], .number(160))

        let whole = Renderer.shared.renderHost(baseline: -1)
        XCTAssertEqual(panel(in: whole)?.props[width], .number(160))
    }

    /// A WRITE AND A MOVEMENT OF ONE TURN: the description wins, whichever came first - the movement ends
    /// superseded in the core and never reaches the host.
    func testADescriptionChangedInTheSameTurnWinsWhicheverCameFirst() throws {
        model.width = 160
        let after = try model.panel.move(\.width, to: 200, eased)
        var carried = try XCTUnwrap(panel(in: message()))
        XCTAssertEqual(carried.props[width], .number(160))
        XCTAssertNil(carried.transitions[width]?.completion, "the movement is not carried")
        XCTAssertEqual(after.outcome, .superseded)

        let before = try model.panel.move(\.width, to: 200, eased)
        model.width = 120
        carried = try XCTUnwrap(panel(in: message()))
        XCTAssertEqual(carried.props[width], .number(120))
        XCTAssertNil(carried.transitions[width]?.completion)
        XCTAssertEqual(before.outcome, .superseded)
    }

    /// A COMPLETE MESSAGE SAYS THE TARGET THAT STANDS, over the description, and sends the movement the host
    /// walks with it again: a host that never heard of it starts it. Once answered, the target is said alone.
    func testACompleteMessageSaysTheTargetThatStands() throws {
        let run = try model.panel.move(\.width, to: 200, eased)
        let id = try XCTUnwrap(panel(in: message())?.transitions[width]?.completion)

        var whole = Renderer.shared.renderHost(baseline: -1)
        XCTAssertTrue(whole.complete)
        XCTAssertEqual(panel(in: whole)?.props[width], .number(200))
        XCTAssertEqual(panel(in: whole)?.transitions[width]?.completion, id)
        XCTAssertEqual(panel(in: whole)?.transitions[width]?.motion, eased)

        XCTAssertTrue(HostBoundary.complete(id, as: .animated))
        XCTAssertEqual(run.outcome, .reached(.animated))
        whole = Renderer.shared.renderHost(baseline: -1)
        generation = whole.generation
        XCTAssertEqual(panel(in: whole)?.props[width], .number(200))
        XCTAssertNil(panel(in: whole)?.transitions[width])
    }

    // MARK: - How it ends

    /// A LATER MOVEMENT OF THE PROPERTY: one still waiting for its message ends superseded at once and is not
    /// carried; one the host walks is the host's to answer.
    func testALaterMovementSupersedesTheOneBeforeIt() throws {
        let first = try model.panel.move(\.width, to: 200, eased)
        let second = try model.panel.move(\.width, to: 240, eased)
        XCTAssertEqual(first.outcome, .superseded, "it never left")

        let carried = try XCTUnwrap(panel(in: message()))
        XCTAssertEqual(carried.props[width], .number(240))
        let walked = try XCTUnwrap(carried.transitions[width]?.completion)

        let third = try model.panel.move(\.width, to: 280, eased)
        XCTAssertNil(second.outcome, "the host walks it: the host answers it")
        _ = message()
        XCTAssertTrue(HostBoundary.complete(walked, as: .superseded))
        XCTAssertEqual(second.outcome, .superseded)
        XCTAssertNil(third.outcome)
    }

    /// AN ELEMENT THAT LEAVES ENDS THE MOVEMENT ITS HOST WALKS DETACHED, ONCE, AT ONCE: in the render that lets
    /// it go, before the host says a word - and what the host says of it afterwards finds nobody.
    func testAnElementThatLeavesEndsTheMovementItsHostWalksDetachedOnce() throws {
        let walked = try model.panel.move(\.width, to: 200, eased)
        let id = try XCTUnwrap(panel(in: message())?.transitions[width]?.completion)

        model.shown = false
        _ = message()

        XCTAssertEqual(walked.outcome, .detached)
        XCTAssertFalse(HostBoundary.complete(id, as: .animated))
        XCTAssertEqual(walked.outcome, .detached, "answered once")
    }

    /// AND THE ONE STILL WAITING FOR ITS MESSAGE, which then carries nothing of it.
    func testAnElementThatLeavesEndsTheMovementStillWaitingDetached() throws {
        let waiting = try model.panel.move(\.width, to: 200, eased)

        model.shown = false
        let after = message()

        XCTAssertEqual(waiting.outcome, .detached)
        XCTAssertNil(panel(in: after)?.transitions[width])
        XCTAssertTrue(after.stops.isEmpty)
    }

    /// A VIEW REPLACED UNDER THE SAME ID BEFORE THE MOVEMENT IS CARRIED: the movement was the old element's - it
    /// ends detached once, and the new view is told nothing of it.
    func testAViewReplacedUnderTheSameIdIsNotMoved() throws {
        let run = try model.panel.move(\.width, to: 200, eased)

        model.sideways = true
        let carried = try XCTUnwrap(panel(in: message()))

        XCTAssertTrue(carried.replace, "another kind of view stands under the id")
        XCTAssertEqual(carried.type, .hStack)
        XCTAssertEqual(carried.props[width], .number(120), "as it describes itself")
        XCTAssertNil(carried.transitions[width])
        XCTAssertEqual(run.outcome, .detached)
        XCTAssertNil(panel(in: message()), "and nothing of the old movement follows")
    }

    /// A MOVEMENT STOPPED BEFORE ITS MESSAGE ends stopped at once and is not carried; one the host walks is stopped
    /// by the next message, and where the host says it stood is the target from then on.
    func testAMovementIsStoppedWhereItStands() throws {
        let early = try model.panel.move(\.width, to: 200, eased)
        try model.panel.stop(\.width)
        XCTAssertEqual(early.outcome, .stopped)
        XCTAssertNil(panel(in: message()), "nothing left: nothing to carry")

        let run = try model.panel.move(\.width, to: 200, eased)
        let id = try XCTUnwrap(panel(in: message())?.transitions[width]?.completion)
        try model.panel.stop(\.width)
        XCTAssertNil(run.outcome, "the host walks it: the host stops it")
        let stopping = message()
        XCTAssertEqual(stopping.stops.map(\.property), [width])
        XCTAssertEqual(stopping.stops.first?.place.last, .manual("panel"))
        XCTAssertNil(panel(in: stopping), "a stop is no description")

        XCTAssertTrue(HostBoundary.complete(id, as: .stopped, standing: .number(163)))
        XCTAssertEqual(run.outcome, .stopped)
        let whole = Renderer.shared.renderHost(baseline: -1)
        XCTAssertEqual(panel(in: whole)?.props[width], .number(163), "it stands where it was stopped")
    }

    /// A PROPERTY THAT RESTS IS LEFT ALONE: nothing is carried for a stop of it.
    func testAStopOfAPropertyThatRestsCarriesNothing() throws {
        try model.panel.stop(\.width)
        XCTAssertFalse(Renderer.shared.needsRender)

        let run = try model.panel.move(\.width, to: 200, eased)
        let id = try XCTUnwrap(panel(in: message())?.transitions[width]?.completion)
        XCTAssertTrue(HostBoundary.complete(id, as: .animated))
        XCTAssertEqual(run.outcome, .reached(.animated))

        try model.panel.stop(\.width)
        XCTAssertNil(panel(in: message()))
    }

    /// ONE OF TWO WAITERS CANCELLED stops waiting alone: the movement goes on for the other.
    func testOneOfTwoWaitersCancelledLeavesTheMovementToTheOther() async throws {
        let run = try model.panel.move(\.width, to: 200, eased)
        let id = try XCTUnwrap(panel(in: message())?.transitions[width]?.completion)

        let leaving = Task.immediate { @MainActor in try await run.result() }
        let staying = Task.immediate { @MainActor in try await run.result() }
        leaving.cancel()
        do {
            _ = try await leaving.value
            XCTFail("a cancelled waiter heard a result")
        } catch is CancellationError {}

        XCTAssertNil(run.outcome, "the movement goes on")
        XCTAssertTrue(HostBoundary.complete(id, as: .animated))
        let heard = try await staying.value
        XCTAssertEqual(heard, .reached(.animated))
    }

    // MARK: - What is refused

    /// A PROPERTY A STATE DRIVES IS THE STATE'S TO MOVE: the call throws before anything is written - the state
    /// stands, and no message is asked for.
    func testAPropertyAStateDrivesIsRefusedBeforeAnythingIsWritten() throws {
        XCTAssertThrowsError(try model.panel.move(\.opacity, to: 0.2, eased))

        XCTAssertEqual(model.fade, 1)
        XCTAssertFalse(Renderer.shared.needsRender)
        XCTAssertThrowsError(try model.panel.stop(\.opacity))
    }

    /// A PROPERTY THE HOST DOES NOT REALIZE ON THAT VIEW IS REFUSED BEFORE ANYTHING IS WRITTEN: the movement has
    /// ended as it is answered, and no message is asked for.
    func testAPropertyTheHostDoesNotRealizeThereIsRefused() throws {
        HostBoundary.setRegister(HostRegister(records: [
            .unrealized(VisualElementContract.rotation, on: VStackContract.self, why: "a stack does not turn"),
        ]))
        defer { HostBoundary.setRegister(nil) }

        let run = try model.panel.move(\.rotation, to: 30, eased)

        XCTAssertEqual(run.outcome, .notStarted(.unsupportedProperty))
        XCTAssertFalse(Renderer.shared.needsRender)
        XCTAssertNil(panel(in: message()))
        XCTAssertNil(try model.panel.move(\.scale, to: 2, eased).outcome, "what the host realizes there moves")
    }

    /// AN AIM ON NO VIEW THROWS, and so does one whose view left.
    func testAnAimThatReachesNoViewThrows() throws {
        XCTAssertThrowsError(try Aim(VStack.self).move(\.width, to: 200))

        model.shown = false
        _ = message()
        XCTAssertThrowsError(try model.panel.move(\.width, to: 200))
        XCTAssertFalse(Renderer.shared.needsRender)
    }
}

/// What the page under test shows, and the aims a test moves through.
@MainActor
private final class Model {
    @State var width = 120.0
    @State var caption = "A property, carried"
    @State var shown = true
    @State var sideways = false
    @State var fade = 1.0

    let panel = Aim(VStack.self)
    let words = Aim(Text.self)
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
                if model.sideways {
                    HStack { Text(model.caption) }
                        .width(model.width)
                        .id("panel")
                } else {
                    VStack { Text(model.caption).fontSize(17).aim(model.words) }
                        .width(model.width)
                        .opacity(model.$fade)
                        .motion(.spring(response: .milliseconds(240)))
                        .motion(.none, .size)
                        .aim(model.panel)
                        .id("panel")
                }
            }
        }
    }
}
