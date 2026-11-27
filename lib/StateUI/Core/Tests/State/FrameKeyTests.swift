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

    private let layoutFrame = VisualElementContract.layoutFrame.token
    private let presentationFrame = VisualElementContract.presentationFrame.token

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
        XCTAssertTrue(HostBoundary.shown(frame.memberValue, of: layoutFrame, at: try box()), "nothing reads it there")
        return HostBoundary.frameApplied(at: time)
    }

    /// A FRAME KEY NAMES THE CONTRACT'S MEMBER, AND ONE NUMBER OF IT: the whole reads back a rectangle, a number
    /// of it that number - of what is a rectangle alone.
    func testAFrameKeyNamesTheMemberAndANumberOfIt() {
        let keys = SampleKeys<Rectangle>()
        let standing = Rect(x: 10, y: 20, width: 100, height: 60)

        XCTAssertEqual(keys.layoutFrame.property, layoutFrame)
        XCTAssertEqual(keys.presentationFrame.property, presentationFrame)
        XCTAssertNil(keys.layoutFrame.part, "the whole")
        XCTAssertEqual(keys.layoutFrame.reading(standing.memberValue), standing)

        let numbers: [(SampleKey<Double>, RectPart, Double)] = [
            (keys.layoutFrame.x, .x, 10), (keys.layoutFrame.y, .y, 20),
            (keys.layoutFrame.width, .width, 100), (keys.presentationFrame.height, .height, 60),
        ]
        for (key, part, number) in numbers {
            XCTAssertEqual(key.part, part)
            XCTAssertEqual(key.reading(standing.memberValue), number, "\(part)")
            XCTAssertEqual(part.of(standing.memberValue), .number(number), "\(part)")
        }
        XCTAssertEqual(keys.presentationFrame.height.property, presentationFrame)
        XCTAssertNil(keys.layoutFrame.width.reading(.number(3)), "what is no rectangle has no width")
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
}

/// What the page reads of its box, and what was read.
@MainActor
private final class Model {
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
        }
    }
}
