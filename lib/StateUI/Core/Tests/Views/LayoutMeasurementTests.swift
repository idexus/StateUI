// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What a layout's arithmetic measures: the room it offers a view, the views it is handed, the host's measure asked
// once a view and a room in a working-out, and the layout's own size.

import XCTest

@_spi(Host) @testable import StateUI

@MainActor
final class LayoutMeasurementTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    private let bench = LayoutBench()

    /// What a host's measure was asked, a class so the closure that writes it is not walked for state.
    private final class Asked {
        var rooms: [[Double?]] = []
        var sizes: [Size] = []
    }

    /// A measure answering ten points a place across and twenty high, noting what it was asked.
    private func measure(noting asked: Asked) -> HostChildMeasure {
        { place, width, height in
            asked.rooms.append([Double(place), width, height])
            return HostChildSize(size: Size(width: Double(place + 1) * 10, height: 20), firstBaseline: 15)
        }
    }

    // MARK: - The room offered

    /// A SIDE LEFT OUT OFFERS NOTHING; one below nought is nought; one that is no number offers nothing and is said.
    func testAProposalHoldsItsSides() {
        XCTAssertEqual(LayoutProposal(), LayoutProposal(width: nil, height: nil))
        XCTAssertEqual(LayoutProposal(width: -4, height: 30).width, 0)
        XCTAssertEqual(LayoutProposal(width: -4, height: 30).height, 30)

        let endless = LayoutProposal(width: .infinity, height: .nan)
        XCTAssertNil(endless.width)
        XCTAssertNil(endless.height)
        XCTAssertTrue(hasComplained("A LayoutProposal was given a side that is no number"))
    }

    // MARK: - The views

    /// THE VIEWS ARE THE ITEMS', IN THEIR ORDER, found by place and by identity; an identity no item has finds none.
    func testTheViewsAreTheItemsInOrder() {
        let views = LayoutSubviews(["ring", "grid", "pile"], measuring: nil)

        XCTAssertEqual(views.map(\.id), ["ring", "grid", "pile"])
        XCTAssertEqual(views.count, 3)
        XCTAssertEqual(views[1].id, "grid")
        XCTAssertEqual(views[id: "pile"]?.id, "pile")
        XCTAssertNil(views[id: "deck"])
        XCTAssertEqual(views.reversed().map(\.id), ["pile", "grid", "ring"], "a collection walked either way")
    }

    /// A VIEW NOTHING MEASURES IS NOUGHT, and rests no words.
    func testAViewNothingMeasuresIsNought() {
        let view = LayoutSubviews([1], measuring: nil)[0]

        XCTAssertEqual(view.sizeThatFits(width: 100), .zero)
        XCTAssertNil(view.firstBaseline())

        let unsaid = LayoutSubviews([1], measuring: LayoutMeasuring())[0]
        XCTAssertEqual(unsaid.sizeThatFits(), .zero, "before a host said its measure")
    }

    // MARK: - The host's measure

    /// THE ARITHMETIC IS HANDED THE VIEWS AND MEASURES THEM THROUGH THE HOST: each view by its place, in the room
    /// offered - both sides of it.
    func testTheArithmeticMeasuresItsViewsThroughTheHost() {
        let asked = Asked()
        let (_, _) = bench.laid(Renders(), {
            PlacementLayout(["a", "b"], parameters: State(wrappedValue: 0.0).projectedValue) { Text($0) } placements: { context, _ in
                context.subviews.map { view in
                    let size = view.sizeThatFits(width: 120, height: 40)
                    return Placement(Rect(x: 0, y: 0, width: size.width, height: view.firstBaseline(width: 120, height: 40) ?? 0))
                }
            }
            .node
        })
        bench.program?.measuredBy(measure(noting: asked))
        bench.cycle()

        XCTAssertEqual(bench.placed.map(\.bounds), [Rect(x: 0, y: 0, width: 10, height: 15), Rect(x: 0, y: 0, width: 20, height: 15)])
        XCTAssertEqual(asked.rooms, [[0, 120, 40], [1, 120, 40]], "once a view: the baseline asked nothing more")
    }

    /// A VIEW AND A ROOM ARE ASKED ONCE IN A WORKING-OUT, and again in the next: nothing measured outlives it.
    func testAMeasureIsAskedOnceInAWorkingOut() {
        let measuring = LayoutMeasuring()
        let asked = Asked()
        measuring.measure = measure(noting: asked)
        let view = LayoutSubviews([1], measuring: measuring)[0]

        measuring.begin()
        _ = view.sizeThatFits(width: 50)
        _ = view.sizeThatFits(width: 50)
        _ = view.firstBaseline(width: 50)
        XCTAssertEqual(asked.rooms.count, 1)

        _ = view.sizeThatFits(width: 50, height: 10)
        XCTAssertEqual(asked.rooms.count, 2, "another room is another measure, by either side")

        measuring.begin()
        _ = view.sizeThatFits(width: 50)
        XCTAssertEqual(asked.rooms.count, 3, "asked again in the next working-out")
    }

    /// AN ANSWER THAT IS NO SIZE IS NOUGHT, and said.
    func testAMeasureThatIsNoSizeIsNought() {
        let measuring = LayoutMeasuring()
        measuring.measure = { _, _, _ in HostChildSize(size: Size(width: .nan, height: -5), firstBaseline: 3) }
        measuring.begin()

        XCTAssertEqual(LayoutSubviews([1], measuring: measuring)[0].sizeThatFits(), .zero)
        XCTAssertTrue(hasComplained("A view measured for a layout answered a size that is none"))
    }

    // MARK: - The layout's own size

    /// A LAYOUT SAYS NO SIZE OF ITS OWN UNLESS IT MEASURES: its program answers none, and the layout takes the room
    /// it is given.
    func testALayoutSaysNoSizeUnlessItMeasures() {
        _ = bench.laid(Renders(), {
            PlacementLayout([1], parameters: State(wrappedValue: 0.0).projectedValue) { Text("\($0)") } placements: { _, _ in [] }.node
        })

        XCTAssertNil(bench.program?.measure)
    }

    /// `measure` ANSWERS THE LAYOUT'S SIZE from the room offered, the views and the parameters as they stand.
    func testMeasureAnswersTheLayoutsSize() throws {
        let asked = Asked()
        let dial = State(wrappedValue: 2.0)
        _ = bench.laid(Renders(), {
            PlacementLayout(["a", "b"], parameters: dial.projectedValue) { Text($0) } placements: { _, _ in [] }
                .measure { context, dial in
                    let widest = context.subviews.map { $0.sizeThatFits().width }.max() ?? 0
                    return Size(width: context.proposal.width ?? widest, height: dial * 10)
                }
                .node
        })
        let measure = try XCTUnwrap(bench.program?.measure)
        bench.program?.measuredBy(self.measure(noting: asked))

        XCTAssertEqual(measure(nil, nil), Size(width: 20, height: 20), "the widest view, the parameters' height")
        XCTAssertEqual(measure(90, nil), Size(width: 90, height: 20), "the width offered")
    }

    /// What the plan below was handed, a class so the closures that write it are not walked for state.
    private final class Handed {
        var proposals: [LayoutProposal] = []
    }

    /// The views in a row at their own sizes, as wide as the room offered or as the row; noting the room it is handed.
    private static func row(
        _ context: some LayoutContext<String>, noting handed: Handed
    ) -> (size: Size, placements: [Placement]) {
        handed.proposals.append(context.proposal)
        var placements: [Placement] = []
        var across = 0.0
        for view in context.subviews {
            let size = view.sizeThatFits()
            placements.append(Placement(Rect(x: across, y: 0, width: size.width, height: size.height)))
            across += size.width
        }
        return (Size(width: context.proposal.width ?? across, height: 20), placements)
    }

    /// ONE PLAN OF THE AUTHOR'S PLACES THE VIEWS AND SAYS THE SIZE: the arithmetic and `measure` are both handed a
    /// `LayoutContext`, the room offered and the views. Measured, a side is nil where nothing is offered; placed, the
    /// room the layout stands in is offered whole, both sides known.
    func testOnePlanPlacesTheViewsAndSaysTheLayoutsSize() throws {
        let asked = Asked()
        let handed = Handed()
        _ = bench.laid(Renders(), {
            PlacementLayout(["a", "b"]) { Text($0) } placements: { context in
                Self.row(context, noting: handed).placements
            }
            .measure { context in
                Self.row(context, noting: handed).size
            }
            .node
        })
        let measure = try XCTUnwrap(bench.program?.measure)
        bench.program?.measuredBy(self.measure(noting: asked))
        handed.proposals = []

        XCTAssertEqual(measure(nil, nil), Size(width: 30, height: 20), "the row's own width")
        XCTAssertEqual(measure(90, nil), Size(width: 90, height: 20), "the width offered")
        XCTAssertEqual(handed.proposals, [LayoutProposal(), LayoutProposal(width: 90)], "measured: what was offered")

        handed.proposals = []
        bench.room(30, 20)
        bench.cycle()

        XCTAssertEqual(bench.placed.map(\.bounds), [Rect(x: 0, y: 0, width: 10, height: 20), Rect(x: 10, y: 0, width: 20, height: 20)])
        XCTAssertFalse(handed.proposals.isEmpty)
        XCTAssertEqual(Set(handed.proposals.map { [$0.width, $0.height] }), [[30, 20]], "placed: the room, both sides")
    }

    /// A SIZE MEASURED BEFORE ITS VIEWS COULD BE IS MEASURED ANEW ONCE THE HOST ASKS THE PLACES, WHATEVER THE
    /// ROOM: a layout as tall as its views stands in a room of no height while they measure nought, and nothing
    /// it measured then outlives that asking.
    func testASizeMeasuredTooEarlyIsMeasuredAnewInARoomOfNoHeight() throws {
        final class Sized { var height = 0.0 }
        let (renders, sized) = (Renders(), Sized())
        let program = try XCTUnwrap(bench.takes(renders.render(
            PlacementLayout([1], parameters: State(wrappedValue: 0.0).projectedValue) { Text("\($0)") } placements: { _, _ in
                [Placement(.zero)]
            }
            .measure { context, _ in context.subviews[0].sizeThatFits() }
            .node)))
        let measure = try XCTUnwrap(program.measure)
        program.measuredBy { _, _, _ in
            HostChildSize(size: Size(width: 40, height: sized.height), firstBaseline: nil)
        }
        bench.cycle()
        XCTAssertEqual(measure(nil, nil).height, 0, "its view measures nought yet")

        // The toolkit lays the view out, and the layout in the room its size gave it: one of no height.
        sized.height = 30
        program.layOut(300, 0)
        bench.cycle()

        XCTAssertEqual(measure(nil, nil), Size(width: 40, height: 30), "measured anew, by the size that stands")
    }

    /// A SIZE THAT IS NONE IS NOUGHT ALONG THAT SIDE, and said.
    func testAMeasuredSizeThatIsNoneIsNought() throws {
        _ = bench.laid(Renders(), {
            PlacementLayout([1], parameters: State(wrappedValue: 0.0).projectedValue) { Text("\($0)") } placements: { _, _ in [] }
                .measure { _, _ in Size(width: -3, height: .infinity) }
                .node
        })

        XCTAssertEqual(try XCTUnwrap(bench.program?.measure)(nil, nil), Size(width: 0, height: 0))
        XCTAssertTrue(hasComplained("A PlacementLayout's measure answered a size that is none"))
    }
}
