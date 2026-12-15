// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// The height a placement layout's own measure is handed is the one the tree states - its own, or the room of the
/// ZStacks it stands in - and none where a toolkit decides it; one width has one answer, and a stated height
/// written is measured again.
/// Design: docs/design/host/layout.md#a-known-height
@MainActor
final class KnownRoomTests: XCTestCase {
    private var runtime: HostRuntime!
    private let toolkit = Presenting()
    private let handed = Handed()
    private let tall = State(wrappedValue: 60.0)
    private let room = State(wrappedValue: 70.0)
    private let moving = State(wrappedValue: 70.0)

    override func setUp() async throws {
        let page = ProbePage(
            handed: handed, tall: tall.projectedValue, room: room.projectedValue, moving: moving.projectedValue)
        Renderer.shared.setApplication(OneWindowApplication { page })
        runtime = .still()
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
    }

    private func layout(_ tag: String) throws -> MountedElement {
        try XCTUnwrap(runtime.tree.root?.first(id: .named(tag)))
    }

    /// The height `tag`'s measure is handed where its toolkit asks it in `width`.
    private func height(_ tag: String, width: Double? = 200) throws -> Double? {
        _ = try layout(tag).programSize(width)
        return try XCTUnwrap(handed.heights[tag]?.last)
    }

    func testAStatedHeightIsHanded() throws {
        XCTAssertEqual(try height("stated"), 60)
        XCTAssertEqual(try layout("stated").programSize(200), Size(width: 200, height: 60))
        XCTAssertEqual(try height("carried"), 70, "a height a state carries stands as the host shows it")
    }

    func testAZStacksStatedHeightIsItsChildsRoom() throws {
        XCTAssertEqual(try height("layer"), 55, "the room within the padding, less the child's own margin")
        XCTAssertEqual(try height("nested"), 80, "through a ZStack that states none")
        XCTAssertEqual(try height("bounded"), 50, "no taller than the most the layout takes")
    }

    func testWhatAToolkitDecidesIsNoKnownHeight() throws {
        for tag in ["column", "row", "scrolled"] {
            XCTAssertNil(try height(tag), "\(tag): its share is its toolkit's to say")
        }
        XCTAssertNil(try height("part"), "a part of the room is no room of the tree's")
        XCTAssertNil(try height("placed"), "a view a program places stands where arithmetic puts it")
    }

    /// A toolkit asking twice in one width - with a height offered, and with none - is answered alike.
    func testOneWidthHasOneAnswer() throws {
        let stated = try layout("stated")

        XCTAssertEqual(stated.programSize(200), stated.programSize(200))
        XCTAssertEqual(
            ZStackArithmetic.size(
                of: [Nothing](), padding: Insets(4), width: 208, height: 999, placementLayout: true,
                program: stated.programSize),
            ZStackArithmetic.size(
                of: [Nothing](), padding: Insets(4), width: 208, height: nil, placementLayout: true,
                program: stated.programSize))
    }

    /// The same width, another known height: the toolkit measures the layout again, and it answers by the new one -
    /// its own height written, and the height of the ZStack it stands in, with the layout itself built by no render.
    func testAKnownHeightWrittenIsMeasuredAgain() throws {
        let (stated, layer) = (try layout("stated"), try layout("layer"))
        XCTAssertEqual(stated.programSize(200)?.height, 60)
        XCTAssertEqual(layer.programSize(200)?.height, 55)
        let (statedView, layerView) = (try XCTUnwrap(stated.native as? NoView), try XCTUnwrap(layer.native as? NoView))
        let built = handed.built
        (statedView.measuredAgain, layerView.measuredAgain) = (0, 0)

        tall.wrappedValue = 90
        runtime.pump.turn()
        XCTAssertEqual(handed.built, built, "no probe is built again: its program stands")
        XCTAssertGreaterThan(statedView.measuredAgain, 0, "its own height written")
        XCTAssertEqual(layerView.measuredAgain, 0, "another layout's height is none of its")
        XCTAssertEqual(stated.programSize(200)?.height, 90)

        room.wrappedValue = 100
        runtime.pump.turn()
        XCTAssertEqual(handed.built, built)
        XCTAssertGreaterThan(layerView.measuredAgain, 0, "the height of the ZStack it stands in written")
        XCTAssertEqual(layer.programSize(200)?.height, 85)
    }

    /// A host whose toolkit takes the layout's size as written - the Web - writes it as wide as the program says
    /// by itself and as tall as it says in the width the view was laid out to; the width asked is never one this
    /// answer gave, so writing it moves no width.
    func testTheSizeAHostWritesFollowsTheWidthItsViewWasLaidOutTo() throws {
        let wrapping = try layout("wrapping")
        XCTAssertEqual(wrapping.writtenProgramSize(), Size(width: 76, height: 20), "laid out nowhere yet")

        wrapping.laidOutRoom = (50, 20)
        XCTAssertEqual(wrapping.writtenProgramSize(), Size(width: 76, height: 48), "two lines in fifty points")
        wrapping.laidOutRoom = (50, 48)
        XCTAssertEqual(wrapping.writtenProgramSize(), Size(width: 76, height: 48), "the height written moves no ask")
        XCTAssertEqual(handed.widths["wrapping"].map(Set.init), [nil, 50])

        wrapping.laidOutRoom = (120, 48)
        XCTAssertEqual(wrapping.writtenProgramSize(), Size(width: 76, height: 20), "one line again")
        XCTAssertNil(try layout("nothing").writtenProgramSize(), "a layout saying no size writes none")
    }

    /// The size written is held to whole: a program answering another height in the width laid out to - its natural
    /// size the same - has the host write it again.
    func testAWrittenSizeWhoseFittedHeightMovedIsWrittenAgain() throws {
        let wrapping = try layout("wrapping")
        wrapping.laidOutRoom = (50, 48)
        XCTAssertEqual(wrapping.writtenProgramSize(), Size(width: 76, height: 48))
        let view = try XCTUnwrap(wrapping.native as? NoView)
        view.measuredAgain = 0

        wrapping.measuredAgainWhereItsSizeMoved()
        XCTAssertEqual(view.measuredAgain, 0, "nothing answers otherwise")

        handed.wrapped = 72
        wrapping.measuredAgainWhereItsSizeMoved()
        XCTAssertEqual(view.measuredAgain, 1, "three lines where two stood, in the same width")
        XCTAssertEqual(wrapping.writtenProgramSize(), Size(width: 76, height: 72))
    }

    /// A height a state carries to the host - written with no render at all - moves the known height on its frame.
    func testAKnownHeightAStateCarriesIsMeasuredAgainOnItsFrame() throws {
        let carried = try layout("carried")
        XCTAssertEqual(carried.programSize(200)?.height, 70)
        let view = try XCTUnwrap(carried.native as? NoView)
        view.measuredAgain = 0

        moving.wrappedValue = 110
        runtime.pump.turn()
        runtime.displayCycle.frame(now: 16)
        XCTAssertGreaterThan(view.measuredAgain, 0, "on its way already, the layout is measured again")
        for frame in 2..<200 { runtime.displayCycle.frame(now: Double(frame) * 16) }

        XCTAssertEqual(carried.programSize(200)?.height, 110)
    }
}

/// A toolkit that presents nothing: with one, the runtime presents its frames.
@MainActor
private final class Presenting: RuntimeToolkit {
    func presentRendered(touchedChrome: Bool) {}
    func presentFrame(movedChrome: Bool) {}
    func perform(_ call: HostActCall) {}
    func open(link address: String) {}
    func focus(_ element: MountedElement) {}
    func turn(_ toggle: MountedElement) {}
}

/// What each probe's measure was handed for a height, in the order asked, and how many probes were built.
@MainActor
private final class Handed {
    var heights: [String: [Double?]] = [:]
    var widths: [String: [Double?]] = [:]
    var built = 0
    /// How tall the wrapping probe's words stand where they wrap.
    var wrapped = 48.0
}

private struct ProbePage: View {
    let handed: Handed
    @Binding var tall: Double
    @Binding var room: Double
    @Binding var moving: Double

    var body: some View {
        VStack {
            Probe(tag: "column", handed: handed).id("column")
            HStack { Probe(tag: "row", handed: handed).id("row") }
            ScrollView { Probe(tag: "scrolled", handed: handed).id("scrolled") }
            ZStack { Probe(tag: "stated", handed: handed).id("stated") }.height(tall)
            ZStack { Probe(tag: "layer", handed: handed).id("layer").margin(start: 0, top: 3, end: 0, bottom: 2) }
                .padding(5).height(room)
            ZStack { ZStack { Probe(tag: "nested", handed: handed).id("nested") } }.height(80)
            ZStack { Probe(tag: "part", handed: handed).id("part").area(.absolute(Rect(x: 0, y: 0, width: 40, height: 30))) }
                .height(70)
            ZStack { Probe(tag: "bounded", handed: handed).id("bounded").maximumHeight(50) }.height(70)
            ZStack { Probe(tag: "carried", handed: handed).id("carried") }.height($moving)
            Probe(tag: "wrapping", handed: handed).id("wrapping")
            PlacementLayout([0]) { _ in Rectangle().fill(.blue) } placements: { context in [Placement(context.bounds)] }
                .id("nothing")
            PlacementLayout([0]) { _ in Probe(tag: "placed", handed: handed).id("placed") } placements: { context in
                [Placement(context.bounds)]
            }
            .height(90)
        }
    }
}

/// A layout answering as tall as it is offered, twenty where it is offered nothing: a view of its own, built again
/// only where its tag changes.
private struct Probe: View, Equatable {
    let tag: String
    let handed: Handed

    nonisolated static func == (one: Probe, other: Probe) -> Bool { one.tag == other.tag }

    var body: some View {
        let (tag, handed) = (tag, handed)
        handed.built += 1
        return PlacementLayout([0]) { _ in
            Rectangle().fill(.red)
        } placements: { context in
            [Placement(context.bounds)]
        }
        .measure { context in
            handed.heights[tag, default: []].append(context.proposal.height)
            handed.widths[tag, default: []].append(context.proposal.width)
            // Words seventy-six points long: one line twenty tall, two lines where it is offered less than sixty.
            guard tag != "wrapping" else {
                let width = context.proposal.width ?? 76
                return Size(width: min(76, width), height: width < 60 ? handed.wrapped : 20)
            }
            return Size(width: context.proposal.width ?? 50, height: context.proposal.height ?? 20)
        }
    }
}

/// No child: a placement layout's size is its program's.
private struct Nothing: LayoutChild {
    var values = LayoutValues()
    var isShown: Bool { true }
    func size(offered width: Double?) -> Size { .zero }
    func firstBaseline(offered width: Double?) -> Double? { nil }
}
