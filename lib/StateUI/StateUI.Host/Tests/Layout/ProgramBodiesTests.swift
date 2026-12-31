// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A change of a custom layout where its parameters stand, seen whole: the layout answers where each view goes, and
/// the host brings each from where it was shown - a view leaving and the others closing up, one joining, a new
/// order, a value read in the body, a change on its way changed again - while the parameters keep their own move.
/// Design: docs/design/views/layout.md#a-change-where-the-parameters-stand
@MainActor
final class ProgramBodiesTests: XCTestCase {
    private let quick = Duration.milliseconds(160)

    /// A VIEW LEAVING GOES AT ONCE, AND THE OTHERS CLOSE UP from where they stood, on the layout's bodies' spring.
    func testTheOthersCloseUpFromWhereTheyStood() throws {
        let scene = RowScene()
        let bench = try scene.bench(bodies: .onChange(response: quick))

        scene.items.wrappedValue = [1, 2]
        bench.frames(1)
        XCTAssertEqual(bench.shown.count, 2, "the view left at once")
        XCTAssertEqual(bench.shown[0], 100, accuracy: 12, "a frame of its spring from where it stood")

        bench.frames(5)
        XCTAssertLessThan(bench.shown[0], 100, "on its way")
        XCTAssertGreaterThan(bench.shown[0], 0)

        bench.frames(60)
        XCTAssertEqual(bench.shown[0], 0, accuracy: 0.001, "where its arithmetic puts it")
        XCTAssertFalse(bench.runtime.tree.layoutBodiesMove)
    }

    /// A VIEW JOINING FADES IN where its arithmetic puts it, the others as they were.
    func testAViewJoiningFadesIn() throws {
        let scene = RowScene()
        scene.items.wrappedValue = [0, 1]
        let bench = try scene.bench(bodies: .onChange(response: quick))

        scene.items.wrappedValue = [0, 1, 2]
        bench.frames(1)
        XCTAssertEqual(bench.shown[2], 200, accuracy: 0.001, "where it goes")
        XCTAssertLessThan(bench.placements[2].opacity, 0.2, "little of it yet")
        XCTAssertEqual(bench.placements[0].opacity, 1, "the others as they were")

        bench.frames(5)
        XCTAssertGreaterThan(bench.placements[2].opacity, 0.2, "fading in")
        bench.frames(60)
        XCTAssertEqual(bench.placements[2].opacity, 1, accuracy: 0.001)
    }

    /// A NEW ORDER SLIDES: each view from where it stood to its new place.
    func testANewOrderSlides() throws {
        let scene = RowScene()
        let bench = try scene.bench(bodies: .onChange(response: quick))

        scene.items.wrappedValue = [2, 1, 0]
        bench.frames(1)
        XCTAssertEqual(bench.shown[0], 200, accuracy: 20, "each a frame of its spring from where it stood")
        XCTAssertEqual(bench.shown[2], 0, accuracy: 20)

        bench.frames(60)
        XCTAssertEqual(bench.shown.map { ($0 * 1_000).rounded() / 1_000 }, [0, 100, 200])
    }

    /// A VALUE READ IN THE BODY IS A CHANGE OF THE DESCRIPTION, and the new places are traveled to.
    func testAValueReadInTheBodyTravels() throws {
        let scene = RowScene()
        let bench = try scene.bench(bodies: .onChange(response: quick))

        scene.gap.wrappedValue = 50
        bench.frames(1)
        XCTAssertEqual(bench.shown[2], 200, accuracy: 12, "a frame of its spring from where it stood")
        XCTAssertGreaterThan(bench.shown[2], 150)
        bench.frames(60)
        XCTAssertEqual(bench.shown[2], 100, accuracy: 0.001)
    }

    /// A BODY TAKES ONE STEP FOR THE DISPLAY'S INSTANT even when a render takes time and asks for another drain.
    func testALateRenderOfAFrameLeavesItsBodiesWhereTheFrameShowsThem() throws {
        let scene = RowScene()
        let visible = State(wrappedValue: false)
        let runs = RestCount()
        let row = RowLayout(
            items: scene.items.projectedValue, gap: scene.gap.projectedValue, phase: scene.phase.projectedValue,
            bodies: .onChange(response: quick))
        let bench = try RowBench(reducesMotion: false) {
            VStack {
                row
                if visible.wrappedValue {
                    Text("late").engine(following: scene.phase.projectedValue) { _ in runs.count += 1 }
                }
            }
        }
        scene.gap.wrappedValue = 50
        bench.frames(2)
        var presented: [Double] = []
        let toolkit = OnPresentation {
            presented = bench.shown
            bench.clock.time += 8
            visible.wrappedValue = true
        }
        bench.runtime.toolkit = toolkit
        bench.frames(1)

        let place = try XCTUnwrap(presented.last)
        XCTAssertGreaterThan(place, 100)
        XCTAssertLessThan(place, 200)
        XCTAssertEqual(runs.count, 1, "the late render asked for a drain")
        XCTAssertEqual(bench.shown.last, place)
        bench.frames(1)
        XCTAssertLessThan(try XCTUnwrap(bench.shown.last), place)
    }

    private final class OnPresentation: RuntimeToolkit {
        var shown: (() -> Void)?
        init(_ shown: @escaping () -> Void) { self.shown = shown }
        func presentFrame(movedChrome: Bool) {
            let action = shown
            shown = nil
            action?()
        }
        func presentRendered(touchedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    /// A CHANGE WHILE THE PARAMETERS MOVE LEAVES THE PARAMETERS THEIR OWN MOVE: the change is measured where the
    /// last frame stood, so each frame shows the parameters where they are, the change on its way.
    func testAChangeLeavesTheParametersTheirMove() throws {
        let scene = RowScene()
        let bench = try scene.bench(bodies: .onChange(response: quick))
        scene.phase.wrappedValue = 0.5
        bench.frames(2)
        XCTAssertEqual(bench.shown[2], 150, accuracy: 0.001, "(2 - 0.5) × 100")

        scene.gap.wrappedValue = 50
        bench.frames(1)
        XCTAssertEqual(bench.shown[2], 150, accuracy: 10, "a frame of its spring from where it stood")

        scene.phase.wrappedValue = 1
        bench.frames(60)
        XCTAssertEqual(bench.shown[2], 50, accuracy: 0.001, "(2 - 1) × 50: the parameters', the change's")
    }

    /// A CHANGE ON ITS WAY, CHANGED AGAIN, sets out from where each view is shown: no jump.
    func testAChangeChangedAgainSetsOutFromWhereItIsShown() throws {
        let scene = RowScene()
        let bench = try scene.bench(bodies: .onChange(response: quick))
        scene.gap.wrappedValue = 50
        bench.frames(6)
        let halfway = bench.shown[2]
        XCTAssertGreaterThan(halfway, 100)
        XCTAssertLessThan(halfway, 200)

        scene.gap.wrappedValue = 100
        bench.frames(1)
        XCTAssertEqual(bench.shown[2], halfway, accuracy: 20, "a frame of its spring on from there")
        bench.frames(60)
        XCTAssertEqual(bench.shown[2], 200, accuracy: 0.001)
    }

    /// LESS MOTION SHOWS A CHANGE AT ONCE, and so does a layout whose views have no body.
    func testLessMotionAndNoBodyShowAChangeAtOnce() throws {
        let reduced = RowScene()
        let slow = try reduced.bench(bodies: .onChange(response: quick), reducesMotion: true)
        reduced.items.wrappedValue = [1, 2]
        slow.frames(1)
        XCTAssertEqual(slow.shown[0], 0, accuracy: 0.001)

        let bare = RowScene()
        let plain = try bare.bench(bodies: .none)
        bare.items.wrappedValue = [1, 2]
        plain.frames(1)
        XCTAssertEqual(plain.shown[0], 0, accuracy: 0.001)
    }

    /// A VIEW'S OWN BODY WINS OVER ITS LAYOUT'S, either way: one saying none lands while the others travel, and one
    /// saying a body travels in a layout whose views have none.
    func testAViewsOwnBodyWinsOverItsLayouts() throws {
        let landing = RowScene()
        let bodies = try landing.bench(bodies: .onChange(response: quick), own: LayoutBody.none)
        landing.items.wrappedValue = [1, 2]
        bodies.frames(1)
        XCTAssertEqual(bodies.shown[0], 0, accuracy: 0.001, "no body: at its place at once")
        XCTAssertEqual(bodies.shown[1], 200, accuracy: 12, "a body: from where it stood")

        let traveling = RowScene()
        let none = try traveling.bench(bodies: .none, own: .onChange(response: quick))
        traveling.items.wrappedValue = [1, 2]
        none.frames(1)
        XCTAssertEqual(none.shown[0], 100, accuracy: 12, "its own body: from where it stood")
        XCTAssertEqual(none.shown[1], 100, accuracy: 0.001, "the layout's none: at its place at once")
    }

    /// A CHANGE TELLS THE REST ONCE ITS VIEWS STAND AT THEIR PLACES: not while the host still brings them there.
    func testAChangeTellsTheRestOnceItsViewsStand() async throws {
        let scene = RowScene()
        let settled = RestCount()
        let bench = try scene.bench(bodies: .onChange(response: quick), settled: settled)
        for _ in 0..<50 { await Task.yield() }
        let before = settled.count

        scene.items.wrappedValue = [1, 2]
        bench.frames(4)
        for _ in 0..<50 { await Task.yield() }
        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove)
        XCTAssertEqual(settled.count, before, "on their way: no rest yet")

        bench.frames(80)
        XCTAssertFalse(bench.runtime.tree.layoutBodiesMove)
        // The rest is told through the handler's own run.
        for _ in 0..<200 {
            guard settled.count == before else { break }
            await Task.yield()
            bench.frames(1)
        }
        XCTAssertEqual(settled.count, before + 1, "told once they stand")
    }

    /// A LAYOUT OF NO PARAMETERS BRINGS ITS VIEWS TO THEIR PLACES AS ANY OTHER: a new order slides, a view joining fades in,
    /// and a room that changes places them at once.
    func testAChangeOfALayoutOfNoParametersTravels() throws {
        let items = State(wrappedValue: [0, 1, 2])
        let bench = try RowBench(reducesMotion: false) {
            Layout(items.wrappedValue) { Text("\($0)") } placements: { context in
                context.subviews.indices.map {
                    Placement(Rect(x: Double($0) * context.bounds.width / 3, y: 0, width: 10, height: 10))
                }
            }
        }
        XCTAssertEqual(bench.shown, [0, 100, 200])

        items.wrappedValue = [2, 1, 0, 3]
        bench.frames(2)
        let sliding = bench.shown
        XCTAssertGreaterThan(sliding[0], 100, "the last goes to the front from where it stood")
        XCTAssertLessThan(sliding[2], 100, "and the first to the third place")
        XCTAssertLessThan(bench.placements[3].opacity, 0.5, "the one joining fades in")
        bench.frames(60)
        XCTAssertEqual(bench.shown, [0, 100, 200, 300])

        bench.layout.reportFrame([0, 0, 330, 200, 0, 0, 0, 0], in: bench.runtime)
        bench.frames(2)
        XCTAssertEqual(bench.shown, [0, 110, 220, 330], "a room's change is none of the layout's")
    }
}
