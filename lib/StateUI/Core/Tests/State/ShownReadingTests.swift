// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI

/// A reading of what a view shows, `.samples(key…)`, in the core: which properties a render names for the host,
/// how what the host says is shown is delivered, and what is refused - with the test answering as the host.
@MainActor
final class ShownReadingTests: XCTestCase {
    private var model = Model()
    private var generation: Int32 = 0

    override func setUp() async throws {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        model = Model()
        held = model
        Renderer.shared.setApplication(ReadApplication())
        generation = Renderer.shared.renderHost(baseline: 0).generation
    }

    override func tearDown() async throws {
        HostBoundary.setRegister(nil)
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
    }

    /// The next message, as the host that holds the last one is given it.
    @discardableResult
    private func message(baseline: Int32? = nil) -> HostRender {
        let render = Renderer.shared.renderHost(baseline: baseline ?? generation)
        generation = render.generation
        return render
    }

    /// Where the view written with the key `id` stands: the keys from the root down.
    private func place(_ id: String) throws -> [ElementID] {
        func find(_ node: RenderedNode, _ above: [ElementID]) -> [ElementID]? {
            let here = above + [node.id]
            return node.id == .named(id) ? here : node.children.lazy.compactMap { find($0, here) }.first
        }
        return try XCTUnwrap(Renderer.shared.rendered.flatMap { find($0, []) }, "nothing stands under \(id)")
    }

    /// The host shows `value` for `property` on the view `id`, and then the frame at `time`.
    private func shown(_ value: MemberValue, of property: PropertyKey, on id: String, at time: Double) throws {
        XCTAssertTrue(HostBoundary.shown(value, of: property, at: try place(id)), "nothing reads it there")
        HostBoundary.frameApplied(at: time)
    }

    private let value = RangeElementContract.value.token
    private let width = VisualElementContract.width.token

    // MARK: - What a render names

    /// A RENDER NAMES EVERY PROPERTY READ, ONCE: a property two readings read is named once, the set is said again
    /// only where it changed - a view read comes or goes - and by every complete message.
    func testARenderNamesEveryPropertyRead() throws {
        let first = try XCTUnwrap(Renderer.shared.renderHost(baseline: -1).shownReadings, "a complete message says the set")
        XCTAssertEqual(first.filter { $0.place == (try? place("thumb")) }.map(\.property), [value])
        XCTAssertEqual(first.filter { $0.place == (try? place("panel")) }.map(\.property), [width], "read twice, named once")
        generation = Renderer.shared.renderHost(baseline: -1).generation

        model.caption = "another"
        XCTAssertNil(message().shownReadings, "nothing of what is read changed")

        model.panelShown = false
        let without = try XCTUnwrap(message().shownReadings, "a view read left")
        XCTAssertFalse(without.contains { $0.property == width })
    }

    // MARK: - A delivery

    /// WHAT THE HOST SAYS IS SHOWN IS DELIVERED ONCE THE FRAME IS: not as it is said, and not again while the view
    /// shows the same.
    func testWhatIsShownIsDeliveredOnceItsFrameIs() throws {
        let at = try place("thumb")

        XCTAssertTrue(HostBoundary.shown(.number(0.5), of: value, at: at))
        XCTAssertEqual(model.read, [], "delivered ahead of its frame")
        HostBoundary.frameApplied(at: 16)
        XCTAssertEqual(model.read, [0.5])

        try shown(.number(0.5), of: value, on: "thumb", at: 32)
        XCTAssertEqual(model.read, [0.5], "the same value again")
        try shown(.number(0.75), of: value, on: "thumb", at: 48)
        XCTAssertEqual(model.read, [0.5, 0.75])
    }

    /// A READING INTO A STATE LANDS: a view showing that state stands at the value read at once - it does not
    /// travel there, which would be a second movement beside the one read.
    func testAReadingIntoAStateLandsIt() throws {
        try shown(.number(180), of: width, on: "panel", at: 16)

        XCTAssertEqual(model.shownWidth, 180)
        let lanes = try XCTUnwrap(model.$shownWidth.storage.channelLanes, "the bar shows the state read into")
        XCTAssertEqual(lanes.value, 180, "the state was sent to the value read instead of put there")
        XCTAssertEqual(lanes.destination, 180)
    }

    /// THE WINDOW IS KEPT ACROSS THE RENDER ITS OWN DELIVERY ASKS FOR: the first value comes at once and builds the
    /// body again; the next, inside the window, waits for its end.
    func testTheWindowIsKeptAcrossTheRenderItsOwnDeliveryAsks() throws {
        try shown(.number(130), of: width, on: "panel", at: 10)
        XCTAssertEqual(model.paced, [130], "the first at once")
        // The body is built again, the panel described anew with its readings.
        model.caption = "built again"
        message()

        try shown(.number(150), of: width, on: "panel", at: 20)
        XCTAssertEqual(model.paced, [130], "the body was built again, and the window began again with it")
        try shown(.number(170), of: width, on: "panel", at: 60)
        XCTAssertEqual(HostBoundary.frameApplied(at: 60), 110, "one frame is owed at the window's end")

        HostBoundary.frameApplied(at: 110)
        XCTAssertEqual(model.paced, [130, 170], "what stands as the window ends")
    }

    /// TWO READINGS OF ONE PROPERTY ARE TWO, each with its own window: the one with no cadence takes every value
    /// shown, the paced one the first and then what stands as its window ends.
    func testTwoReadingsOfOnePropertyKeepTheirOwnWindows() throws {
        try shown(.number(130), of: width, on: "panel", at: 10)
        try shown(.number(150), of: width, on: "panel", at: 26)

        XCTAssertEqual(model.shownWidth, 150, "every value shown")
        XCTAssertEqual(model.paced, [130], "the paced one inside its window")
        HostBoundary.frameApplied(at: 110)
        XCTAssertEqual(model.paced, [130, 150], "and what stands as it ends")
    }

    /// A VIEW THAT LEFT IS READ NO MORE: what the host says of it afterwards reaches nobody.
    func testAViewThatLeftIsReadNoMore() throws {
        let at = try place("panel")
        model.panelShown = false
        message()

        XCTAssertFalse(HostBoundary.shown(.number(180), of: width, at: at))
        HostBoundary.frameApplied(at: 16)
        XCTAssertEqual(model.shownWidth, 0)
    }

    /// WHAT WAITED FOR ITS FRAME AS THE VIEW LEFT IS DELIVERED TO NOBODY: a view's leaving ends its readings at once.
    func testWhatWaitedAsTheViewLeftIsNotDelivered() throws {
        XCTAssertTrue(HostBoundary.shown(.number(180), of: width, at: try place("panel")))
        model.panelShown = false
        message()

        HostBoundary.frameApplied(at: 16)
        XCTAssertEqual(model.shownWidth, 0, "a view that left was read into a state")
        XCTAssertEqual(model.paced, [], "and its closure ran")
    }

    // MARK: - An observation

    /// A READING INTO ANOTHER STATE IS A NEW OBSERVATION: the state named now is handed what the view shows with
    /// the next frame, at rest too - the host says nothing again, as the view shows what it showed - and what
    /// waited for the state named before is let go.
    func testAReadingIntoAnotherStateIsANewObservation() throws {
        try shown(.number(0.4), of: value, on: "swapped", at: 10)
        XCTAssertEqual(model.early, 0.4)

        model.swapped = true
        XCTAssertNil(message().shownReadings, "the host reads what it read")
        HostBoundary.frameApplied(at: 30)
        XCTAssertEqual(model.late, 0.4, "the state named now was not handed what the view shows at rest")

        // Told, its frame not yet shown, as the reading is turned back.
        XCTAssertTrue(HostBoundary.shown(.number(0.6), of: value, at: try place("swapped")))
        model.swapped = false
        message()
        HostBoundary.frameApplied(at: 50)
        XCTAssertEqual(model.early, 0.6)
        XCTAssertEqual(model.late, 0.4, "what waited for the state named before was written to it")
    }

    /// A VALUE LOST LETS GO OF WHAT WAITED: a view that comes to show nothing of the property is read nothing at
    /// its window's end, the state read into keeps its last reading, and a value shown afterwards is read.
    func testAValueLostLetsGoOfWhatWaited() throws {
        try shown(.number(130), of: width, on: "panel", at: 10)
        try shown(.number(150), of: width, on: "panel", at: 20)
        XCTAssertEqual(model.paced, [130], "inside the window")

        try shown(.nothing, of: width, on: "panel", at: 30)
        HostBoundary.frameApplied(at: 110)
        XCTAssertEqual(model.paced, [130], "what waited was read although the view shows it no more")
        XCTAssertEqual(model.shownWidth, 150, "the state keeps its last reading")

        try shown(.number(170), of: width, on: "panel", at: 300)
        XCTAssertEqual(model.paced, [130, 170])
    }

    /// A VIEW THAT SHOWS NOTHING OF THE PROPERTY TAKES NO WINDOW: the first value it comes to show is read at
    /// once, and so is the one after a value was lost with its window long ended.
    func testAViewShowingNothingTakesNoWindow() throws {
        try shown(.nothing, of: width, on: "panel", at: 10)
        try shown(.number(130), of: width, on: "panel", at: 20)
        XCTAssertEqual(model.paced, [130], "the first value waited for a window nothing was read in")

        try shown(.nothing, of: width, on: "panel", at: 200)
        try shown(.number(170), of: width, on: "panel", at: 210)
        XCTAssertEqual(model.paced, [130, 170], "a value lost began a window")
    }

    /// A LAYOUT'S PARAMETERS ARE READ IN THEIR OWN TYPE: the numbers the host shows, an axis each, come back as
    /// the layout's parameters.
    func testALayoutsParametersAreReadInTheirOwnType() throws {
        try shown([2.0, 0.5].memberValue, of: PlacementLayoutContract.parameters.token, on: "board", at: 16)

        XCTAssertEqual(model.orbits, [Orbit(turn: 2, zoom: 0.5)])
    }

    // MARK: - What is refused

    /// A READING INTO WHAT MOVES THE PROPERTY IS REFUSED, AND SAID: into the very state, into a state that one is
    /// worked out of, and into a conversion's result - none is named to the host, and nothing is written.
    func testAReadingThatWouldFeedItselfIsRefused() throws {
        model.feeding = true
        XCTAssertNil(message().shownReadings, "a refused reading changed what the host is told to read")
        let reads = try XCTUnwrap(Renderer.shared.renderHost(baseline: -1).shownReadings)

        XCTAssertTrue(hasComplained("into the very state that moves it"))
        XCTAssertTrue(hasComplained("into a state the one moving it is worked out of"))
        XCTAssertTrue(hasComplained("was handed a conversion's result"))
        for id in ["own", "source", "result"] {
            XCTAssertFalse(reads.contains { $0.place == (try? place(id)) }, "\(id) is read all the same")
        }
    }

    /// A PROPERTY THE HOST DOES NOT REALIZE ON THAT VIEW IS NOT READ, AND SAID.
    func testAPropertyTheHostDoesNotRealizeThereIsNotRead() throws {
        HostBoundary.setRegister(HostRegister(records: [
            .unrealized(VisualElementContract.width, on: StackContract.self, why: "a stack takes no width here"),
        ]))
        model.caption = "again"
        let reads = try XCTUnwrap(Renderer.shared.renderHost(baseline: -1).shownReadings)

        XCTAssertFalse(reads.contains { $0.property == width })
        XCTAssertTrue(hasComplained("a stack takes no width here"))
    }

    /// A STATE THAT COMES TO HOLD THE MODEL THE PROPERTY IS MOVED BY IS WRITTEN NOTHING: the reading that waited in
    /// its window is let go before any setter runs, with a render between or with none.
    func testAStateThatComesToHoldTheSameModelIsWrittenNothing() throws {
        let (first, second) = (model.first, model.second)
        try shown(.number(0.4), of: value, on: "linked", at: 10)
        XCTAssertEqual(second.progress, 0.4, "read into the second model")
        XCTAssertEqual(second.writes, 1)

        try shown(.number(0.6), of: value, on: "linked", at: 20)
        XCTAssertEqual(second.writes, 1, "inside the window")

        // The second state comes to hold the first model: the reading would now write what moves the thumb.
        model.second = first
        HostBoundary.frameApplied(at: 200)

        XCTAssertEqual(first.writes, 0, "the reading that waited wrote the model that moves the thumb")
        XCTAssertEqual(second.writes, 1)
        XCTAssertTrue(hasComplained("the two now hold one model"))

        message()
        try? shown(.number(0.8), of: value, on: "linked", at: 400)
        XCTAssertEqual(first.writes, 0, "and none after the render that saw it")
    }
}

/// A model of the kind another package ships, its setter counted.
@MainActor
private final class Track: Observable {
    private let registrar = ObservationRegistrar()
    private var held = 0.0
    var writes = 0

    var progress: Double {
        get {
            registrar.access(self, keyPath: \.progress)
            return held
        }
        set {
            registrar.withMutation(of: self, keyPath: \.progress) { held = newValue }
            writes += 1
        }
    }
}

/// The parameters of the layout under test.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}

/// What the page under test shows and what was read of it.
@MainActor
private final class Model {
    @State var level = 0.2
    @State var caption = "read"
    @State var panelShown = true
    @State var shownWidth = 0.0
    @State var orbit = Orbit()
    @State var feeding = false
    @State var first = Track()
    @State var second = Track()
    @State var swapped = false
    @State var early = 0.0
    @State var late = 0.0

    var read: [Double] = []
    var paced: [Double] = []
    var orbits: [Orbit] = []
}

@MainActor private var held = Model()

private struct ReadApplication: Application {
    var body: some Scene { WindowGroup { ReadPage() } }
}

private struct ReadPage: View {
    var body: some View {
        let model = held
        let doubled = model.$level.convert { $0 * 2 }

        VStack {
            Text(model.caption)
            Slider(model.$level).samples(\.value) { model.read.append($0) }.id("thumb")
            if model.panelShown {
                VStack { Text("Panel") }
                    .width(120)
                    .samples(\.width, into: model.$shownWidth)
                    .samples(\.width, .every(.milliseconds(100))) { model.paced.append($0) }
                    .id("panel")
            }
            Rectangle().width(model.$shownWidth).id("bar")
            Slider(model.$level)
                .samples(\.value, into: model.swapped ? model.$late : model.$early)
                .id("swapped")
            PlacementLayout([1], parameters: model.$orbit) { Text("\($0)") } placements: { _, _ in [] }
                .samples(\.parameters) { model.orbits.append($0) }
                .id("board")
            Slider(model.$first.progress)
                .samples(\.value, into: model.$second.progress, .every(.milliseconds(100)))
                .id("linked")
            if model.feeding {
                Slider(model.$level).samples(\.value, into: model.$level).id("own")
                Rectangle().width(doubled).samples(\.width, into: model.$level).id("source")
                Slider(model.$level).samples(\.value, into: doubled).id("result")
            }
        }
    }
}
