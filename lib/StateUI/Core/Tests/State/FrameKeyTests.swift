// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A view's frame read by key, in the core: the key names the contract's member and one number of it, a render
/// names the frame among its reads and drives nothing, and one number is delivered as that number changes - with
/// the test answering as the host.
@MainActor
final class FrameKeyTests: XCTestCase {
    private var model = Model()
    private var generation: Int32 = 0

    private let layoutFrame = ViewContract.layoutFrame.token
    private let presentationFrame = ViewContract.presentationFrame.token

    override func setUp() async throws {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        model = Model()
        held = model
        Renderer.shared.setApplication(FramedApplication())
        generation = Renderer.shared.renderHost(baseline: 0).generation
    }

    override func tearDown() async throws {
        HostBoundary.setRegister(nil)
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
    }

    /// Where the box stands: the keys from the root down.
    private func box() throws -> [ElementID] {
        func find(_ node: RenderedNode, _ above: [ElementID]) -> [ElementID]? {
            let here = above + [node.id]
            return node.id == .named("box") ? here : node.children.lazy.compactMap { find($0, here) }.first
        }
        return try XCTUnwrap(Renderer.shared.rendered.flatMap { find($0, []) }, "no box stands")
    }

    /// The host shows the box's layout frame as `frame`, and then the frame at `time`; what the core asks to be
    /// woken for.
    @discardableResult
    private func stands(_ frame: Rect, at time: Double) throws -> Double? {
        let numbers = [frame.x, frame.y, frame.width, frame.height, frame.x + 100, frame.y + 100, frame.x + 100, frame.y + 60]
        XCTAssertTrue(HostBoundary.shown(.numbers(numbers), of: layoutFrame, at: try box()), "nothing reads it there")
        return HostBoundary.frameApplied(at: time)
    }

    /// A FRAME KEY NAMES THE CONTRACT'S MEMBER, ITS COORDINATES AND ONE NUMBER OF IT: the whole reads back a rectangle in
    /// the space it names, a number of it that number - of a frame's eight numbers alone.
    func testAFrameKeyNamesTheMemberItsSpaceAndANumberOfIt() {
        let keys = SampleKeys<Rectangle>()
        let report = MemberValue.numbers([10, 20, 100, 60, 110, 120, 110, 80])

        XCTAssertEqual(keys.layoutFrame.property, layoutFrame)
        XCTAssertEqual(keys.presentationFrame.property, presentationFrame)
        let spaces: [(SampleKey<Rect>, CoordinateSpace, Rect)] = [
            (keys.layoutFrame, .parent, Rect(x: 10, y: 20, width: 100, height: 60)),
            (keys.layoutFrame[in: .global], .global, Rect(x: 110, y: 120, width: 100, height: 60)),
            (keys.layoutFrame[in: .safeArea], .safeArea, Rect(x: 110, y: 80, width: 100, height: 60)),
        ]
        for (key, space, rect) in spaces {
            XCTAssertEqual(key.part, FramePart(space: space))
            XCTAssertEqual(key.reading(report), rect, "\(space)")
            XCTAssertEqual(key.part?.of(report), rect.memberValue, "\(space)")
        }

        let numbers: [(SampleKey<Double>, FramePart, Double)] = [
            (keys.layoutFrame.x, FramePart(number: .x), 10), (keys.layoutFrame.y, FramePart(number: .y), 20),
            (keys.layoutFrame.width, FramePart(number: .width), 100),
            (keys.presentationFrame.height, FramePart(number: .height), 60),
            (keys.layoutFrame[in: .safeArea].y, FramePart(space: .safeArea, number: .y), 80),
        ]
        for (key, part, number) in numbers {
            XCTAssertEqual(key.part, part)
            XCTAssertEqual(key.reading(report), number, "\(part)")
            XCTAssertEqual(part.of(report), .number(number), "\(part)")
        }
        XCTAssertEqual(keys.presentationFrame.height.property, presentationFrame)
        XCTAssertNil(keys.layoutFrame.width.reading(.number(3)), "what is no frame has no width")
    }

    /// A SCROLL IS DELIVERED TO THE SPACE IT MOVES: the window's corner moves, and the parent's reading hears nothing.
    func testAMoveIsDeliveredToTheSpaceItMovesAlone() {
        let renders = Renders()
        var (inParent, inWindow): ([Double], [Double]) = ([], [])
        renders.render(Rectangle().samples(\.layoutFrame.y) { inParent.append($0) }
            .samples(\.layoutFrame[in: .global].y) { inWindow.append($0) }.node)
        for y in [120.0, 90, 60] { renders.stands(.numbers([10, 20, 100, 60, 110, y, 110, y - 40])) }
        XCTAssertEqual(inParent, [20])
        XCTAssertEqual(inWindow, [120, 90, 60])
    }

    /// A RENDER NAMES A FRAME READ, ONCE A STAGE, AND DRIVES NOTHING: the whole and its numbers are one read of
    /// the property, and no state stands behind it in the patch.
    func testARenderNamesAFrameReadAndDrivesNothing() throws {
        let reads = try XCTUnwrap(Renderer.shared.renderHost(baseline: -1).shownReadings, "a complete message says the set")
        let place = try box()
        XCTAssertEqual(reads.filter { $0.place == place }.map(\.property), [layoutFrame, presentationFrame])

        let room = State(wrappedValue: Rect.zero)
        let patch = Renders().render(Rectangle().samples(\.layoutFrame, into: room.projectedValue).id("read").node)
        XCTAssertNil(patch.driven?[layoutFrame], "a reading is no state driving the property")
    }

    /// ONE NUMBER OF A FRAME IS DELIVERED AS THAT NUMBER CHANGES: the box moved aside hands the whole a new
    /// rectangle and its width nothing.
    func testANumberOfAFrameIsDeliveredAsItChanges() throws {
        try stands(Rect(x: 10, y: 20, width: 100, height: 60), at: 0)
        XCTAssertEqual(model.rooms.map(\.x), [10])
        XCTAssertEqual(model.sides, [100])

        try stands(Rect(x: 30, y: 20, width: 100, height: 60), at: 16)
        XCTAssertEqual(model.rooms.map(\.x), [10, 30], "the whole changed")
        XCTAssertEqual(model.sides, [100], "its width stands")

        try stands(Rect(x: 30, y: 20, width: 140, height: 60), at: 32)
        XCTAssertEqual(model.sides, [100, 140])
    }

    /// A PACED NUMBER THAT STANDS BOOKS NO WAKE: inside its window the box moves aside, and the core asks to be
    /// woken for nothing - while a width that changed there is booked for the window's end.
    func testAPacedNumberThatStandsBooksNoWake() throws {
        try stands(Rect(x: 10, y: 20, width: 100, height: 60), at: 0)
        XCTAssertEqual(model.paced, [100], "the first at once")

        XCTAssertNil(try stands(Rect(x: 30, y: 20, width: 100, height: 60), at: 16), "its width stands")
        XCTAssertEqual(try stands(Rect(x: 30, y: 20, width: 140, height: 60), at: 32), 100, "the window's end")
        XCTAssertEqual(model.paced, [100], "inside the window")
        HostBoundary.frameApplied(at: 100)
        XCTAssertEqual(model.paced, [100, 140])
    }

    /// ANOTHER NUMBER READ IN THE SAME PLACE IS ANOTHER OBSERVATION: it begins with the rectangle the one before
    /// it was told, and is handed its number with the next frame applied - the host says nothing again.
    func testAnotherNumberReadInTheSamePlaceIsHandedWhatTheViewShows() throws {
        try stands(Rect(x: 10, y: 20, width: 100, height: 60), at: 0)
        XCTAssertEqual(model.sides, [100])

        model.tall = true
        generation = Renderer.shared.renderHost(baseline: generation).generation
        HostBoundary.frameApplied(at: 16)
        XCTAssertEqual(model.sides, [100, 60])
    }

    /// A VIEW A SCOPE MOVES IS READ WHERE IT STANDS NOW: its keys from the root are others, so the render that moves it
    /// says the places read again, and the same reading goes on there.
    func testAViewAScopeMovesIsReadAtItsNewPlace() throws {
        OpenScenes.shared.reset()
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        model = Model()
        held = model
        Renderer.shared.setApplication(MovingApplication())
        let first = Renderer.shared.renderHost(baseline: 0)
        let before = try XCTUnwrap(first.shownReadings?.first?.place, "the box is read")
        XCTAssertTrue(HostBoundary.shown(
            .numbers([10, 20, 100, 60, 110, 120, 110, 80]), of: layoutFrame, at: before))
        HostBoundary.frameApplied(at: 0)
        XCTAssertEqual(model.rooms.map(\.x), [10])

        model.aside = true
        let moved = Renderer.shared.renderHost(baseline: first.generation)
        let now = try XCTUnwrap(moved.shownReadings?.first?.place, "the host is not told where the box is read now")
        XCTAssertNotEqual(now, before)
        XCTAssertTrue(HostBoundary.shown(
            .numbers([30, 20, 100, 60, 130, 120, 130, 80]), of: layoutFrame, at: now), "nothing reads it there")
        HostBoundary.frameApplied(at: 16)
        XCTAssertEqual(model.rooms.map(\.x), [10, 30], "the same reading goes on")
    }

    /// The ordered list of readings follows surviving siblings as they exchange places.
    func testAnExchangeOfReadersIsSaidInTheNewTreesOrder() throws {
        model.order = ["a", "b"]
        let first = Renderer.shared.renderHost(baseline: generation)
        let order = { (reads: [HostShownReading]) in
            reads.compactMap { read -> String? in
                guard case .named(let name)? = read.place.last, name == "a" || name == "b" else { return nil }
                return name
            }
        }
        XCTAssertEqual(order(try XCTUnwrap(first.shownReadings)), ["a", "b"])

        model.order = ["b", "a"]
        let exchanged = Renderer.shared.renderHost(baseline: first.generation)
        let reads = try XCTUnwrap(exchanged.shownReadings, "the order of the readers changed")
        XCTAssertEqual(order(reads), ["b", "a"])

        let unchanged = Renderer.shared.renderHost(baseline: exchanged.generation)
        XCTAssertNil(unchanged.shownReadings, "the same order needs no second message")
    }
}

/// What the page reads of its box, and what was read.
@MainActor
private final class Model {
    @State var order: [String] = []
    @State var aside = false
    @State var tall = false
    @State var drawn = Rect.zero
    var rooms: [Rect] = []
    var sides: [Double] = []
    var paced: [Double] = []
}

@MainActor private var held = Model()

private struct FramedApplication: Application {
    var body: some Scene { WindowGroup { FramedPage() } }
}

private struct FramedPage: View {
    var body: some View {
        let model = held

        VStack {
            Rectangle()
                .samples(\.layoutFrame) { model.rooms.append($0) }
                .samples(model.tall ? \.layoutFrame.height : \.layoutFrame.width) { model.sides.append($0) }
                .samples(\.layoutFrame.width, .every(.milliseconds(100))) { model.paced.append($0) }
                .samples(\.presentationFrame, into: model.$drawn)
                .id("box")
            ForEach(model.order) { name in
                Rectangle().samples(\.layoutFrame) { _ in }.id(name)
            }
        }
    }
}

private struct MovingApplication: Application {
    var body: some Scene { WindowGroup { MovingPage() } }
}

/// A box a scope keeps as it moves from one stack to the other.
private struct MovingPage: View {
    var body: some View {
        let model = held
        let box = Rectangle().samples(\.layoutFrame) { model.rooms.append($0) }.id("box")

        VStack {
            VStack { if !model.aside { box } }
            VStack { if model.aside { box } }
        }
        .identityScope(keeping: ["box"])
    }
}
