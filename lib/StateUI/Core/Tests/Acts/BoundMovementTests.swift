// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A movement sent through an aim to a property a state drives, in the core: the movement is the state's - its
/// destination written as the program's, under the state's law - and what is refused before anything is written.
@MainActor
final class BoundMovementTests: XCTestCase {
    private var model = Model()
    private var generation: Int32 = 0

    override func setUp() async throws {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        model = Model()
        held = model
        Renderer.shared.setApplication(BoundApplication())
        generation = Renderer.shared.renderHost(baseline: 0).generation
    }

    override func tearDown() async throws {
        HostBoundary.setRegister(nil)
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
    }

    /// The next message, as the host that holds the last one is given it.
    @discardableResult
    private func message() -> HostRender {
        let render = Renderer.shared.renderHost(baseline: generation)
        generation = render.generation
        return render
    }

    /// The patch of the view written with the key `id` in `render`; nil where the message says nothing of it.
    private func patch(_ id: String, in render: HostRender) -> HostPatch? {
        render.root.subtree.first { $0.id == .manual(id) }
    }

    /// The element standing under the key `id`, as the core holds it.
    private func standing(_ id: String) throws -> RenderedNode {
        func find(_ node: RenderedNode) -> RenderedNode? {
            node.id == .manual(id) ? node : node.children.lazy.compactMap(find).first
        }
        return try XCTUnwrap(Renderer.shared.rendered.flatMap(find), "nothing stands under \(id)")
    }

    /// The host shows `state` at `value` on its way: a frame's report, as its channel says it.
    private func shown<Value: Walked>(_ state: Binding<Value>, at value: Value) throws {
        let image = try XCTUnwrap(state.storage.walkedImage())
        var lanes = try XCTUnwrap(state.storage.journeyLanes)
        lanes.value = value
        Renderer.shared.board.told(
            StateImage.bytes(of: lanes.carried(in: .current)), mask: JourneyLanes<Value>.mask(of: .value), to: image)
    }

    private let eased = Motion.eased(.milliseconds(260), curve: .linear)
    private let opacity = VisualElementContract.opacity.token
    private let value = RangeElementContract.value.token

    // MARK: - The movement is the state's

    /// A MOVEMENT OF A PROPERTY A STATE DRIVES IS THE STATE'S: the destination is written at once, under the law
    /// the call names, and the host's answer to the state's journey ends the movement the aim answered.
    func testAMovementOfABoundPropertyIsTheStates() throws {
        let run = try model.panel.move(\.opacity, to: 0.2, eased)

        XCTAssertEqual(model.fade, 0.2, "the destination is the state's value at once")
        XCTAssertNil(run.outcome, "under way until the host answers")
        let lanes = try XCTUnwrap(model.$fade.storage.journeyLanes)
        XCTAssertEqual(lanes.destination, 0.2)
        XCTAssertEqual(lanes.motion, eased, "the call's own law")

        XCTAssertTrue(HostBoundary.complete(Int(lanes.completion), as: .animated))
        XCTAssertEqual(run.outcome, .reached(.animated))
    }

    /// THE VIEW KEEPS NO TARGET OF ITS OWN FOR IT: nothing of the property rides the panel's patch - no value, no
    /// transition, no waiter - and the element holds no local target, so the state alone says where it goes.
    func testTheViewKeepsNoTargetOfItsOwnForABoundProperty() throws {
        try model.panel.move(\.opacity, to: 0.2, eased)

        let carried = patch("panel", in: message())
        XCTAssertNil(carried?.props[opacity], "the state carries the value, not the element's description")
        XCTAssertNil(carried?.transitions[opacity], "a second road for the same property")
        XCTAssertNil(try standing("panel").targets, "the view took a target of its own beside the state")
    }

    /// A MOVEMENT WITH NO MOTION SAID TRAVELS UNDER THE STATE'S LAW - the rule a view declares for the binding -
    /// never under the `.motion` of the view the aim stands on; `.inherited` said aloud is the same.
    func testAMovementWithNoMotionSaidTravelsUnderTheStatesLaw() throws {
        try model.panel.move(\.opacity, to: 0.2)
        XCTAssertEqual(model.$fade.storage.journeyLanes?.motion, Model.rule, "the panel's own spring is not the law")

        try model.panel.move(\.opacity, to: 0.6, .inherited)
        XCTAssertEqual(model.$fade.storage.journeyLanes?.motion, Model.rule)
        XCTAssertEqual(model.fade, 0.6)
    }

    // MARK: - A stop

    /// `STOP` STOPS THE STATE'S MOVEMENT WHERE THE HOST LAST SHOWED IT: the state takes that value at once, and
    /// the host is told the number stands there, bound nowhere else.
    func testStopStopsTheStatesMovementWhereItStands() throws {
        try model.panel.move(\.opacity, to: 0.2, eased)
        try shown(model.$fade, at: 0.6)
        let before = try XCTUnwrap(model.$fade.storage.journeyLanes).stopped

        try model.panel.stop(\.opacity)

        XCTAssertEqual(model.fade, 0.6, "the state takes where its views stood")
        let lanes = try XCTUnwrap(model.$fade.storage.journeyLanes)
        XCTAssertEqual(lanes.value, 0.6)
        XCTAssertEqual(lanes.destination, 0.6, "bound for where it stands")
        XCTAssertEqual(lanes.stopped, before + 1)
        XCTAssertNil(try standing("panel").targets)
    }

    /// A STOP OF A PROPERTY AT REST WRITES NOTHING: no counter raised, no message asked for.
    func testAStopOfAPropertyAtRestWritesNothing() throws {
        let before = try XCTUnwrap(model.$fade.storage.journeyLanes)

        try model.panel.stop(\.opacity)

        XCTAssertEqual(model.$fade.storage.journeyLanes, before)
        XCTAssertFalse(Renderer.shared.needsRender)
    }

    /// A STOP THE STATE WILL NOT TAKE THROWS, AND THE MOVEMENT GOES ON: the value its views stand at is refused,
    /// so the state keeps where it is going and nothing is told to stop.
    func testAStopTheStateRefusesThrowsAndTheMovementGoesOn() throws {
        let run = try model.panel.move(\.opacity, to: 0.2, eased)
        try shown(model.$fade, at: 0.6)
        let before = try XCTUnwrap(model.$fade.storage.journeyLanes)
        model.$fade.storage.refuses = { $0 == 0.6 ? "bound.fade will not stand at 0.6" : nil }

        XCTAssertThrowsError(try model.panel.stop(\.opacity))

        XCTAssertEqual(model.fade, 0.2)
        XCTAssertNil(run.outcome, "the movement goes on")
        XCTAssertEqual(model.$fade.storage.journeyLanes, before)
    }

    /// A STOP OF A CONVERSION'S RESULT GOES BACK TO ITS SOURCE: with no way back it throws and the source stands,
    /// with one the source takes what the stopped value makes of it.
    func testAStopOfAConversionsResultGoesBackToItsSource() throws {
        model.level = 0.9
        message()
        let width = try XCTUnwrap(model.barWidth), span = try XCTUnwrap(model.rodWidth)
        XCTAssertEqual(width.storage.journeyLanes?.destination, 260, "the result is on its way")

        try shown(width, at: 200)
        XCTAssertThrowsError(try model.bar.stop(\.width), "no way back")
        XCTAssertEqual(model.level, 0.9, "the source stands")

        try shown(span, at: 200)
        try model.rod.stop(\.width)
        XCTAssertEqual(model.level, 0.6, accuracy: 0.000_1, "written back: (200 - 80) / 200")
        XCTAssertEqual(span.storage.journeyLanes?.destination, 200)
    }

    /// A CONTROL'S VALUE MOVES WITH THE STATE IT SHOWS, and by itself where it shows none: a slider on a state
    /// writes the state, one given a number takes a target of its own, carried by its patch.
    func testAControlsValueMovesWithItsStateOrByItself() throws {
        let bound = try model.slider.move(\.value, to: 0.9, eased)
        XCTAssertEqual(model.level, 0.9)
        XCTAssertNil(bound.outcome)
        XCTAssertNil(patch("slider", in: message())?.transitions[value])

        let alone = try model.free.move(\.value, to: 0.8, eased)
        let carried = try XCTUnwrap(patch("free", in: message()))
        XCTAssertEqual(carried.props[value], .number(0.8))
        XCTAssertEqual(carried.transitions[value]?.motion, eased)
        XCTAssertNotNil(carried.transitions[value]?.completion)
        XCTAssertNil(alone.outcome)
    }

    /// A LAYOUT'S PARAMETERS MOVE IN THEIR OWN TYPE: the key takes the layout's own parameters, and the state the
    /// layout was given holds them at once.
    func testALayoutsParametersMoveInTheirOwnType() throws {
        let run = try model.board.move(\.parameters, to: Orbit(turn: 2, zoom: 0.5), eased)

        XCTAssertEqual(model.orbit, Orbit(turn: 2, zoom: 0.5))
        XCTAssertNil(run.outcome)
        XCTAssertEqual(model.$orbit.storage.journeyLanes?.motion, eased)

        let key = PresentationKeys<MotionLayout<[Int], Int, Orbit>>().parameters
        XCTAssertEqual(key.crossing(Orbit(turn: 2, zoom: 0.5)), [2.0, 0.5].propValue, "a number an axis, in order")
    }

    // MARK: - A state the host carries as it stands

    /// A STATE THE HOST CARRIES AS IT STANDS IS PUT THERE AT ONCE, and the first reason that holds is the one
    /// answered: it stood there already, the call said `.none`, or nothing leads from one value to the other.
    func testAStateCarriedAsItStandsIsPutThereAtOnce() throws {
        let put = try model.sheet.move(\.background, to: .glass(.regular), eased)
        XCTAssertEqual(put.outcome, .reached(.immediate(.notInterpolated)))
        XCTAssertEqual(model.surface, .glass(.regular))

        let again = try model.sheet.move(\.background, to: .glass(.regular), eased)
        XCTAssertEqual(again.outcome, .reached(.immediate(.alreadyAtDestination)))

        let said = try model.sheet.move(\.background, to: .color(.blue), .none)
        XCTAssertEqual(said.outcome, .reached(.immediate(.motionDisabled)))
        XCTAssertEqual(model.surface, .color(.blue))

        XCTAssertNoThrow(try model.sheet.stop(\.background), "nothing of it is under way")
    }

    // MARK: - What is refused

    /// A PROPERTY THAT MOVES ONLY THROUGH A STATE HAS NO RECEIVER WITHOUT ONE: a scroller with no offset bound is
    /// sent nothing, and one with an offset bound takes the destination into its state.
    func testAPropertyMovedOnlyThroughAStateHasNoReceiverWithoutOne() throws {
        let nowhere = try model.loose.move(\.scrollOffset, to: Point(x: 0, y: 120), eased)

        XCTAssertEqual(nowhere.outcome, .notStarted(.noReceiver))
        XCTAssertFalse(Renderer.shared.needsRender, "nothing was written, and no message is asked for")
        XCTAssertNil(try standing("loose").targets)

        let run = try model.strip.move(\.scrollOffset, to: Point(x: 0, y: 120), eased)
        XCTAssertEqual(model.offset, Point(x: 0, y: 120))
        XCTAssertNil(run.outcome)
    }

    /// A VALUE THE STATE CANNOT HOLD IS REFUSED BEFORE ANYTHING IS WRITTEN: glass sent to a background a state of
    /// a color drives; a color sent to it is the state's new value.
    func testAValueTheStateCannotHoldIsRefused() throws {
        let glass = try model.panel.move(\.background, to: .glass(.regular), eased)

        XCTAssertEqual(glass.outcome, .notStarted(.unsupportedValue))
        XCTAssertEqual(model.tone, .red)

        let color = try model.panel.move(\.background, to: .color(.blue), eased)
        XCTAssertEqual(model.tone, .blue)
        XCTAssertNil(color.outcome, "a color travels to a color")
    }

    /// FOUR CORNERS CANNOT BE SENT TO A STATE OF ONE RADIUS: the same radius on every corner is the state's
    /// number, four that differ are refused, and the state stands.
    func testFourCornersCannotBeSentToAStateOfOneRadius() throws {
        let same = try model.bar.move(\.cornerRadius, to: .uniform(12), eased)
        XCTAssertEqual(model.radius, 12)
        XCTAssertNil(same.outcome)

        let four = try model.bar.move(
            \.cornerRadius, to: .corners(topLeft: 16, topRight: 16, bottomLeft: 0, bottomRight: 0), eased)
        XCTAssertEqual(four.outcome, .notStarted(.unsupportedValue))
        XCTAssertEqual(model.radius, 12)
    }

    /// A DESTINATION THE STATE REFUSES IS NO MOVEMENT, on either road: the state stands.
    func testADestinationTheStateRefusesIsNoMovement() throws {
        model.$fade.storage.refuses = { $0 < 0 ? "bound.fade takes nothing below zero" : nil }
        model.$surface.storage.refuses = { $0 == .glass(.clear) ? "bound.surface takes no clear glass" : nil }

        XCTAssertEqual(try model.panel.move(\.opacity, to: -1, eased).outcome, .notStarted(.invalidDestination))
        XCTAssertEqual(model.fade, 1)
        XCTAssertEqual(
            try model.sheet.move(\.background, to: .glass(.clear)).outcome, .notStarted(.invalidDestination))
        XCTAssertEqual(model.surface, .color(.red))
    }

    /// A CONVERSION WITH NO WAY BACK IS REFUSED, and its source stands; one with a way back writes its source, and
    /// the result travels.
    func testAMovementOfAConversionsResultGoesBackToItsSource() throws {
        let refused = try model.bar.move(\.width, to: 180, eased)
        XCTAssertEqual(refused.outcome, .notStarted(.readOnlyDerived))
        XCTAssertEqual(model.level, 0.4, "the source stands")

        let run = try model.rod.move(\.width, to: 180, eased)
        XCTAssertEqual(model.level, 0.5, "written back whole: 80 + 200 * 0.5")
        XCTAssertNil(run.outcome)
    }

    /// A RESULT OF SEVERAL SOURCES GOES BACK TO THEM WHOLE OR NOT AT ALL: one source refusing what the destination
    /// makes of it leaves the other unwritten too, and a destination both take is written into both at once.
    func testAMovementOfAResultOfSeveralSourcesIsWrittenWholeOrNotAtAll() throws {
        model.$minutes.storage.refuses = { $0 > 45 ? "bound.minutes take no more than 45" : nil }

        let refused = try model.clock.move(\.width, to: 170, eased)
        XCTAssertEqual(refused.outcome, .notStarted(.invalidDestination), "2 hours and 50 minutes")
        XCTAssertEqual([model.hours, model.minutes], [1, 30], "the hours were written though the minutes refused")

        let run = try model.clock.move(\.width, to: 130, eased)
        XCTAssertEqual([model.hours, model.minutes], [2, 10])
        XCTAssertNil(run.outcome)
    }

    /// THE SAME WHERE THE RESULT IS CARRIED AS IT STANDS: no way back refuses, a way back writes the source, and
    /// the result is put there at once.
    func testAConversionsResultCarriedAsItStandsGoesBackToItsSource() throws {
        let refused = try model.skin.move(\.background, to: .color(.black), eased)
        XCTAssertEqual(refused.outcome, .notStarted(.readOnlyDerived))
        XCTAssertFalse(model.night, "the source stands")

        let put = try model.coat.move(\.background, to: .color(.black), eased)
        XCTAssertEqual(put.outcome, .reached(.immediate(.notInterpolated)))
        XCTAssertTrue(model.night, "written back: black is the night's")
    }

    /// RULES THAT DISAGREE REFUSE A MOVEMENT THAT ANIMATES before anything is written; `.none` goes through.
    func testAMovementUnderDisagreeingRulesIsRefused() throws {
        model.disagreeing = true
        message()

        XCTAssertEqual(try model.panel.move(\.opacity, to: 0.2, eased).outcome, .notStarted(.conflictingMotion))
        XCTAssertEqual(try model.panel.move(\.opacity, to: 0.2).outcome, .notStarted(.conflictingMotion))
        XCTAssertEqual(model.fade, 1)

        try model.panel.move(\.opacity, to: 0.2, .none)
        XCTAssertEqual(model.fade, 0.2)
    }

    /// A PROPERTY THE HOST DOES NOT REALIZE ON THAT VIEW IS REFUSED BEFORE THE STATE IS WRITTEN: a plain write of
    /// the state goes on working whatever the host shows.
    func testAPropertyTheHostDoesNotRealizeThereLeavesTheStateStanding() throws {
        HostBoundary.setRegister(HostRegister(records: [
            .unrealized(VisualElementContract.opacity, on: VStackContract.self, why: "a stack does not fade"),
        ]))

        let run = try model.panel.move(\.opacity, to: 0.2, eased)

        XCTAssertEqual(run.outcome, .notStarted(.unsupportedProperty))
        XCTAssertEqual(model.fade, 1)
    }
}

/// The parameters of the layout under test.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}

/// What the page under test shows, and the aims a test moves through.
@MainActor
private final class Model {
    static let rule = Motion.eased(.milliseconds(900), curve: .linear)
    static let other = Motion.eased(.milliseconds(120), curve: .linear)

    @State var fade = 1.0
    @State var tone = Color.red
    @State var surface = Material.color(.red)
    @State var level = 0.4
    @State var offset = Point.zero
    @State var orbit = Orbit()
    @State var night = false
    @State var radius = 4.0
    @State var disagreeing = false
    @State var hours = 1.0
    @State var minutes = 30.0

    let clock = Aim(Rectangle.self)
    let panel = Aim(VStack.self)
    let sheet = Aim(VStack.self)
    let slider = Aim(Slider.self)
    let free = Aim(Slider.self)
    let strip = Aim(ScrollView.self)
    let loose = Aim(ScrollView.self)
    let bar = Aim(Rectangle.self)
    let rod = Aim(Rectangle.self)
    let skin = Aim(VStack.self)
    let coat = Aim(VStack.self)
    let board = Aim(MotionLayout<[Int], Int, Orbit>.self)

    /// The conversions' results the page shows, as its body last made them.
    var barWidth: Binding<Double>?
    var rodWidth: Binding<Double>?

    func made(_ bar: Binding<Double>, _ rod: Binding<Double>) {
        (barWidth, rodWidth) = (bar, rod)
    }
}

@MainActor private var held = Model()

private struct BoundApplication: Application {
    var body: some Scene { WindowGroup { BoundPage() } }
}

private struct BoundPage: View {
    var body: some View {
        let model = held
        let width = model.$level.convert { 80 + 200 * $0 }
        let span = model.$level.convert({ 80 + 200 * $0 }, back: { ($0 - 80) / 200 })
        let skin = model.$night.convert { Material.color($0 ? .black : .white) }
        let _ = model.made(width, span)
        let coat = model.$night.convert({ Material.color($0 ? .black : .white) }, back: { $0 == .color(.black) })
        let total = Binding<Double>.multi(model.$hours, model.$minutes).convert(
            { $0 * 60 + $1 }, back: { (($0 / 60).rounded(.down), $0.truncatingRemainder(dividingBy: 60)) })

        VStack {
            VStack { Text("panel") }
                .opacity(model.$fade)
                .background(model.$tone)
                .motion(.spring(response: .milliseconds(240)))
                .aim(model.panel)
                .id("panel")
            VStack { Text("sheet") }.background(model.$surface).aim(model.sheet).id("sheet")
            Slider(model.$level).aim(model.slider).id("slider")
            Slider(0.4).aim(model.free).id("free")
            ScrollView { Text("strip") }.scrollOffset(model.$offset).aim(model.strip).id("strip")
            ScrollView { Text("loose") }.aim(model.loose).id("loose")
            Rectangle().width(width).cornerRadius(model.$radius).aim(model.bar).id("bar")
            Rectangle().width(span).aim(model.rod).id("rod")
            Rectangle().width(total).aim(model.clock).id("clock")
            VStack { Text("skin") }.background(skin).aim(model.skin).id("skin")
            VStack { Text("coat") }.background(coat).aim(model.coat).id("coat")
            MotionLayout([1], parameters: model.$orbit) { Text("\($0)") } placements: { _, _ in
                [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
            }
            .aim(model.board)
            .id("board")
            VStack {}.motion(Model.rule, for: model.$fade).id("bound.rule")
            if model.disagreeing { VStack {}.motion(Model.other, for: model.$fade).id("bound.other") }
        }
    }
}
