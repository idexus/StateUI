// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
@testable import StateUITesting
import XCTest

/// A view carrying a value to its surface, pressed in a test's window: let go where it went down it is the view's
/// click; dragged, the window says it cannot begin the drag, and the press is over - no click follows.
@MainActor
final class LocalDragPressTests: XCTestCase {
    private let down = Point(x: 10, y: 10)

    func testAChangedProposalRefusesTheLiftAndClearsThePreview() async throws {
        let area = LocalDrag<Int>()
        let preview = State<Int?>(wrappedValue: nil)
        let allowed = State(wrappedValue: true)
        let heard = Heard()
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 200, height: 100)))) {
            ZStack {
                Button("Token") { heard.clicks += 10 }.dragValue(1, in: area).accessibilityIdentifier("token")
            }.onLocalDrop(in: area, proposing: { _ in allowed.wrappedValue ? 2 : nil },
                          preview: preview.projectedValue) { _ in
                XCTAssertNil(preview.wrappedValue)
                heard.clicks += 1
            }
        }
        let token = try window.element("token")
        for accept in [false, true] {
            allowed.wrappedValue = true
            try token.send(.pressDown(at: down))
            try token.send(.drag(to: Point(x: 80, y: 30)))
            try await window.flush()
            XCTAssertEqual(preview.wrappedValue, 2)
            allowed.wrappedValue = accept
            try token.send(.lift)
            try await window.flush()
            XCTAssertNil(preview.wrappedValue)
            XCTAssertEqual(heard.clicks, accept ? 1 : 0)
        }
        try await window.close()
    }

    /// A CARD DRAWN ASIDE IS DRAGGED FROM WHERE IT IS DRAWN TO WHERE ITS TARGET IS DRAWN, as a user drags it.
    func testACardDrawnAsideIsDraggedToItsTarget() async throws {
        let area = LocalDrag<Int>()
        var heard: [Point] = []
        let layout = TestLayout(size: Size(width: 400, height: 100))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            ZStack {
                Text("Card").width(40).height(40).alignment(horizontal: .start, vertical: .top)
                    .translationX(80).dragValue(1, in: area).accessibilityIdentifier("card")
                Text("Well").width(40).height(40).alignment(horizontal: .start, vertical: .top)
                    .margin(start: 300, top: 0, end: 0, bottom: 0).translationX(20).accessibilityIdentifier("well")
            }
            .onLocalDropUpdated(in: area) { heard.append($0.at) }
        }
        let result = try await window.element("card").drag(to: window.element("well"))
        XCTAssertEqual(result, .delivered)
        XCTAssertEqual(heard, [Point(x: 100, y: 20), Point(x: 340, y: 20), Point(x: 340, y: 20)])
        try await window.close()
    }

    /// A DRAG THE APPLICATION ENDED ON THE WAY IS CANCELLED: its source disabled, or its area another meanwhile.
    func testADragEndedOnTheWayIsCancelled() async throws {
        for disable in [false, true] {
            let original = LocalDrag<Int>()
            let replacement = LocalDrag<Int>()
            let changed = State(wrappedValue: false)
            var performed = 0
            var ends = 0

            let window = try await TestWindow(
                configuration: .init(
                    layout: TestLayout(size: Size(width: 200, height: 100))),
                motionLaw: .none
            ) {
                let area = !disable && changed.wrappedValue
                    ? replacement : original
                ZStack {
                    Text("Card")
                        .width(40).height(40)
                        .alignment(horizontal: .start, vertical: .top)
                        .dragValue(1, in: area)
                        .isEnabled(!disable || !changed.wrappedValue)
                        .onDragEnded { ends += 1 }
                        .accessibilityIdentifier("card")
                    Text("Well")
                        .width(40).height(40)
                        .alignment(horizontal: .start, vertical: .top)
                        .margin(start: 100, top: 0, end: 0, bottom: 0)
                        .accessibilityIdentifier("well")
                }
                .onLocalDropUpdated(in: area) { update in
                    if update.phase == .changed { changed.wrappedValue = true }
                    if update.phase == .ended { performed += 1 }
                }
            }

            do {
                let result = try await window.element("card")
                    .drag(to: window.element("well"))
                XCTAssertEqual(result, .cancelled, "disable \(disable)")
            } catch {
                XCTFail("the helper lifted a cancelled press: \(error)")
            }
            XCTAssertEqual(performed, 0)
            XCTAssertEqual(ends, 1)
            try await window.close()
        }
    }

    /// A CARD MOVED BETWEEN ITS PRESS AND ITS DRAG IS HELD WHERE IT WAS PRESSED.
    func testAValuePressKeepsTheCornerItWentDownAt() async throws {
        let area = LocalDrag<Int>()
        let across = State(wrappedValue: 0.0)
        var heard: [LocalDropUpdate<Int>] = []

        let window = try await TestWindow(
            configuration: .init(
                layout: TestLayout(size: Size(width: 100, height: 80))),
            motionLaw: .none
        ) {
            ZStack {
                Rectangle().fill(.red)
                    .area(.absolute(Rect(x: 0, y: 0, width: 40, height: 40)))
                    .translationX(across.wrappedValue)
                    .dragValue(1, in: area)
                    .accessibilityIdentifier("card")
            }
            .layoutDirection(.leftToRight)
            .onLocalDropUpdated(in: area) { heard.append($0) }
        }

        let card = try window.element("card")
        try card.send(.pressDown(at: Point(x: 10, y: 10)))
        across.wrappedValue = 30
        try await window.flush()
        XCTAssertEqual(try card.presentation().translation.x, 30)
        XCTAssertTrue(heard.isEmpty)

        try card.send(.drag(to: Point(x: 90, y: 10)))
        try card.send(.lift)
        try await window.flush()

        XCTAssertEqual(heard.map { $0.at.x }, [10, 90, 90])
        XCTAssertEqual(heard.last?.phase, .ended)
        try await window.close()
    }

    /// A DRAG GIVEN UP LETS GO OF THE CARD IT BEGAN ON, whatever that one is called since.
    func testTheHelperCancelsTheMountWhoseNameChanged() async throws {
        let area = LocalDrag<Int>()
        let renamed = State(wrappedValue: false)
        var phases: [GesturePhase] = []

        let window = try await TestWindow(
            configuration: .init(
                layout: TestLayout(size: Size(width: 200, height: 100))),
            motionLaw: .none
        ) {
            ZStack {
                Rectangle().fill(.red)
                    .area(.absolute(Rect(x: 0, y: 0, width: 40, height: 40)))
                    .dragValue(1, in: area)
                    .accessibilityIdentifier(
                        renamed.wrappedValue ? "held" : "card")
                    .id("same-card")
                Rectangle().fill(.blue)
                    .area(.absolute(Rect(x: 100, y: 0, width: 40, height: 40)))
                    .accessibilityIdentifier("well")
            }
            .onLocalDropUpdated(in: area) {
                phases.append($0.phase)
                if $0.phase == .changed { renamed.wrappedValue = true }
            }
        }

        let card = try window.element("card")
        let generation = try card.presentation().generation
        let before = window.steps
        let result = try await card.drag(to: window.element("well"))
        XCTAssertEqual(result, .cancelled)
        XCTAssertEqual(window.steps - before, 3, "down, move and cancellation")

        let held = try window.element("held")
        XCTAssertEqual(try held.presentation().generation, generation)
        XCTAssertEqual(phases, [.began, .changed, .cancelled])
        try held.send(.pressDown(at: Point(x: 10, y: 10)))
        try held.send(.cancelPress)
        try await window.close()
    }

    /// The decision follows the targets as they stand at the lift: one taken away while the drag moves, or two
    /// changing places, gives at the same point a decision other than the one previewed - the lift is refused and
    /// nothing runs; the targets left alone, the one previewed is performed once.
    func testATargetMovedOrTakenAwayDuringTheDragRefusesTheLift() async throws {
        for change in ["none", "removed", "reordered"] {
            let area = LocalDrag<Int>()
            let preview = State<String?>(wrappedValue: nil)
            let targets = State(wrappedValue: ["A", "B"])
            var frames: FrameSet<String>?
            var performed: [String] = []
            // With no motion law a changed margin moves its target at once.
            let layout = TestLayout(size: Size(width: 200, height: 100))
            let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
                ZStack {
                    Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("token")
                    ForEach(Array(targets.wrappedValue.enumerated()), id: \.element) { place in
                        Text(place.element).frameKey(place.element).accessibilityIdentifier("target.\(place.element)")
                            .width(80).height(40).alignment(horizontal: .start, vertical: .top)
                            .margin(start: Double(place.offset) * 100, top: 40, end: 0, bottom: 0)
                    }
                }
                .onFramesChanged(for: String.self) { frames = $0 }
                .onLocalDrop(in: area, proposing: { update in
                    targets.wrappedValue.first { frames?.contains(update.at, in: $0) == true }
                }, preview: preview.projectedValue) { performed.append($0) }
            }
            let token = try window.element("token")
            try token.send(.pressDown(at: down))
            try token.send(.drag(to: Point(x: 130, y: 60)))
            try await window.flush()
            XCTAssertEqual(preview.wrappedValue, "B", "over the second target")
            if change == "removed" { targets.wrappedValue = ["A"] }
            if change == "reordered" { targets.wrappedValue = ["B", "A"] }
            try await window.flush()
            try token.send(.lift)
            try await window.flush()
            XCTAssertNil(preview.wrappedValue, change)
            XCTAssertEqual(performed, change == "none" ? ["B"] : [], change)
            try await window.close()
        }
    }

    /// The surface taken away during the drag clears its preview: the proposal it showed is nobody's, and nothing is
    /// performed.
    func testASurfaceTakenAwayDuringTheDragClearsItsPreview() async throws {
        let area = LocalDrag<Int>()
        let preview = State<Int?>(wrappedValue: nil)
        let showing = State(wrappedValue: true)
        let layout = TestLayout(size: Size(width: 200, height: 100))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            ZStack {
                if showing.wrappedValue {
                    ZStack {
                        Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("token")
                    }.onLocalDrop(in: area, proposing: { _ in 2 }, preview: preview.projectedValue) { _ in
                        XCTFail("a surface taken away performs nothing")
                    }
                }
            }
        }
        let token = try window.element("token")
        try token.send(.pressDown(at: down))
        try token.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
        XCTAssertEqual(preview.wrappedValue, 2, "the surface proposes")

        showing.wrappedValue = false
        try await window.flush()

        XCTAssertEqual(try window.count("token"), 0)
        XCTAssertNil(preview.wrappedValue, "a surface taken away proposes nothing")
        try await window.close()
    }

    /// A drag let go beyond its surface, over a view that stands past the surface's edge, is cancelled by the host:
    /// the helper says so, as the surface hears it.
    func testADragLetGoBeyondItsSurfaceIsCancelled() async throws {
        let area = LocalDrag<Int>()
        var phases: [GesturePhase] = []
        let window = try await TestWindow(
            configuration: .init(layout: TestLayout(size: Size(width: 240, height: 100))), motionLaw: .none
        ) {
            ZStack {
                Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("source")
                    .area(.absolute(Rect(x: 0, y: 0, width: 20, height: 20)))
                Text("Outside").accessibilityIdentifier("target")
                    .area(.absolute(Rect(x: 90, y: 0, width: 60, height: 40)))
            }
            .width(100).height(80).accessibilityIdentifier("surface")
            .onLocalDropUpdated(in: area) { phases.append($0.phase) }
        }
        let target = try window.element("target")
        let (frame, surface) = (try target.frame(), try window.element("surface").frame())
        XCTAssertGreaterThan(frame.x + frame.width / 2, surface.x + surface.width, "the target's middle is past the edge")

        let result = try await window.element("source").drag(to: target)

        XCTAssertEqual(result, .cancelled)
        XCTAssertEqual(phases.last, .cancelled, "as the surface heard it")
        try await window.close()
    }

    /// A perform that throws ran once, after the preview was cleared: its error is said, nothing runs it again, and
    /// the next drag is decided afresh.
    func testAPerformThatThrowsRunsOnceAndTheNextDragIsDecidedAfresh() async throws {
        struct Refused: Error {}
        let area = LocalDrag<Int>()
        let preview = State<Int?>(wrappedValue: nil)
        let heard = Heard()
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 200, height: 100)))) {
            ZStack {
                Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("token")
            }.onLocalDrop(in: area, proposing: { _ in 2 }, preview: preview.projectedValue) { _ in
                XCTAssertNil(preview.wrappedValue)
                heard.clicks += 1
                if heard.clicks == 1 { throw Refused() }
            }
        }
        let token = try window.element("token")
        for drag in 1...2 {
            try token.send(.pressDown(at: down))
            try token.send(.drag(to: Point(x: 80, y: 30)))
            try await window.flush()
            XCTAssertEqual(preview.wrappedValue, 2)
            try token.send(.lift)
            if drag == 1 {
                do {
                    try await window.flush()
                    XCTFail("the perform's error is said")
                } catch let failure as TestFailure {
                    XCTAssertEqual(failure.code, .handlerFailed)
                }
            } else {
                try await window.flush()
            }
            XCTAssertNil(preview.wrappedValue)
            XCTAssertEqual(heard.clicks, drag)
        }
        try await window.close()
    }

    /// One surface has one owner of its decision: of two drops declared on it, the later owns it - its area, its
    /// preview, its perform - the earlier hears nothing and leaves no preview standing, and the surface says so.
    func testOneSurfaceHasOneOwnerOfItsDecisionTheLaterDeclared() async throws {
        let layout = TestLayout(size: Size(width: 200, height: 100))
        for shape in ["two drops", "watched then decided", "decided then watched", "two areas"] {
            for end in ["lift", "cancel"] {
                let area = LocalDrag<Int>()
                let other = LocalDrag<Int>()
                let first = State<Int?>(wrappedValue: nil)
                let second = State<Int?>(wrappedValue: nil)
                var heard: [String] = []
                let window = try await TestWindow(configuration: .init(layout: layout)) {
                    let surface = ZStack {
                        Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("token")
                        Button("Other") {}.dragValue(2, in: other).accessibilityIdentifier("other")
                            .margin(start: 0, top: 50, end: 0, bottom: 0)
                    }
                    switch shape {
                    case "two drops":
                        surface
                            .onLocalDrop(in: area, proposing: { _ in 2 }, preview: first.projectedValue) { _ in heard.append("first") }
                            .onLocalDrop(in: area, proposing: { _ in 3 }, preview: second.projectedValue) { _ in heard.append("second") }
                    case "watched then decided":
                        surface
                            .onLocalDropUpdated(in: area) { heard.append("watched \($0.phase)") }
                            .onLocalDrop(in: area, proposing: { _ in 3 }, preview: second.projectedValue) { _ in heard.append("second") }
                    case "decided then watched":
                        surface
                            .onLocalDrop(in: area, proposing: { _ in 2 }, preview: first.projectedValue) { _ in heard.append("first") }
                            .onLocalDropUpdated(in: area) { heard.append("watched \($0.phase)") }
                    default:
                        surface
                            .onLocalDropUpdated(in: area) { heard.append("area \($0.phase)") }
                            .onLocalDropUpdated(in: other) { heard.append("other \($0.phase)") }
                    }
                }
                let owner = shape == "two areas" ? "other" : "token"
                let token = try window.element(owner)
                try token.send(.pressDown(at: Point(x: 5, y: 5)))
                try token.send(.drag(to: Point(x: 150, y: 30)))
                try await window.flush()
                XCTAssertNil(first.wrappedValue, "\(shape): the earlier owns nothing")
                try token.send(end == "lift" ? .lift : .cancelPress)
                try await window.flush()
                let last = end == "lift" ? "ended" : "cancelled"
                let expected: [String] = switch shape {
                case "two drops", "watched then decided": end == "lift" ? ["second"] : []
                case "decided then watched": ["watched began", "watched changed", "watched \(last)"]
                default: ["other began", "other changed", "other \(last)"]
                }
                XCTAssertEqual(heard, expected, "\(shape), \(end)")
                XCTAssertNil(first.wrappedValue, "\(shape), \(end)")
                XCTAssertNil(second.wrappedValue, "\(shape), \(end)")
                XCTAssertTrue(window.complaints.contains { $0.code == .unsupportedContext }, "\(shape): the surface says so")
                try window.expectComplaint(.unsupportedContext)
                try await window.close()
            }
        }
    }

    /// Two areas side by side, each with a ZStack of its own around its sources: each surface takes its own drop and
    /// says nothing of the other.
    func testEachAreaTakesItsOwnSurfaceSideBySide() async throws {
        let cards = LocalDrag<Int>()
        let tags = LocalDrag<String>()
        var heard: [String] = []
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 200, height: 100)))) {
            HStack {
                ZStack { Button("Card") {}.dragValue(1, in: cards).accessibilityIdentifier("card").width(40).height(20) }
                    .width(100).height(100)
                    .onLocalDropUpdated(in: cards) { if $0.phase == .ended { heard.append("card \($0.value)") } }
                ZStack { Button("Tag") {}.dragValue("red", in: tags).accessibilityIdentifier("tag").width(40).height(20) }
                    .width(100).height(100)
                    .onLocalDropUpdated(in: tags) { if $0.phase == .ended { heard.append("tag \($0.value)") } }
            }
        }
        for id in ["card", "tag"] {
            let source = try window.element(id)
            try source.send(.pressDown(at: Point(x: 2, y: 2)))
            try source.send(.drag(to: Point(x: 30, y: 30)))
            try source.send(.lift)
            try await window.flush()
        }
        XCTAssertEqual(heard, ["card 1", "tag red"])
        XCTAssertFalse(window.complaints.contains { $0.code == .unsupportedContext })
        try await window.close()
    }

    func testTheTargetOwnsTheEdgeAndARefusedOrCancelledDragCannotClick() async throws {
        let area = LocalDrag<Int>()
        var positions: [Point] = []
        var cancelled = 0
        var clicks = 0
        let config = TestConfiguration(layout: TestLayout(size: Size(width: 200, height: 100)))
        let window = try await TestWindow(configuration: config) {
            ZStack {
                Button("Token") { clicks += 1 }.dragValue(1, in: area).accessibilityIdentifier("source")
                Text("Here").layoutDirection(.rightToLeft).accessibilityIdentifier("target")
                Text("Locked").isEnabled(false).accessibilityIdentifier("locked")
            }
            .onLocalDropUpdated(in: area) { event in
                if event.phase == .ended { positions.append(event.at) }
                if event.phase == .cancelled { cancelled += 1 }
            }
        }
        let source = try window.element("source")
        let target = try window.element("target")
        let frame = try target.frame()
        for edge in [TestDropPoint.start, .end, .top, .bottom, .point(Point(x: 2, y: 3))] {
            let result = try await source.drag(to: target, at: edge)
            XCTAssertEqual(result, .delivered)
        }
        XCTAssertEqual(positions.count, 5)
        XCTAssertEqual(positions.first?.x, frame.x + frame.width * 0.9)
        XCTAssertEqual(positions.last, Point(x: frame.x + 2, y: frame.y + 3))
        let refused = try await source.drag(to: window.element("locked"))
        XCTAssertEqual(refused, .refused)
        try source.send(.pressDown(at: down))
        try source.send(.drag(to: Point(x: 30, y: 30)))
        try source.send(.cancelPress)
        try await window.flush()
        XCTAssertEqual(cancelled, 1)
        XCTAssertEqual(clicks, 0)
        do {
            _ = try await source.drag(to: target, at: .point(Point(x: -1, y: 2)))
            XCTFail("Out-of-range point accepted")
        } catch { XCTAssertTrue(error is TestFailure) }
        try await window.close()
    }

    func testADragUsesTheMeasuredSurfaceAndNeverClicks() async throws {
        let heard = Heard()
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 240, height: 80)))) {
            BoardPage(heard: heard)
        }
        let result = try await window.element("token").drag(to: window.element("words"), at: .end)
        XCTAssertEqual(result, .delivered)
        XCTAssertEqual(heard.phases, [.began, .changed, .ended])
        XCTAssertEqual(heard.clicks, 0)
        try await window.close()
    }

    func testAPressLetGoWhereItWentDownClicksTheViewCarryingAValue() async throws {
        let heard = Heard()
        let window = try await TestWindow(clock: TestClock()) { BoardPage(heard: heard) }
        let token = try window.element("token")

        try token.send(.pressDown(at: down))
        try token.send(.lift)
        try await window.flush()

        XCTAssertEqual(heard.clicks, 1)
        XCTAssertEqual(heard.phases, [])
        try await window.close()
    }

    /// A move that ends where the press went down is no drag: the press is still a click.
    func testADragBackToWhereThePressWentDownStaysAClick() async throws {
        let heard = Heard()
        let window = try await TestWindow(clock: TestClock()) { BoardPage(heard: heard) }
        let token = try window.element("token")

        try token.send(.pressDown(at: down))
        try token.send(.drag(to: down))
        try token.send(.lift)
        try await window.flush()

        XCTAssertEqual(heard.clicks, 1)
        try await window.close()
    }

    /// The drag is refused naming the view, its surface and what is missing; the press ends there, so the lift
    /// after it reaches no button, and the next press is a click again.
    func testADragOfACarriedValueIsRefusedAndClicksNothing() async throws {
        let heard = Heard()
        let window = try await TestWindow(clock: TestClock()) { BoardPage(heard: heard) }
        let token = try window.element("token")

        try token.send(.pressDown(at: down))
        XCTAssertThrowsError(try token.send(.drag(to: Point(x: 40, y: 10)))) { error in
            let said = "\(error)"
            XCTAssertTrue(error is TestFailure, said)
            XCTAssertTrue(said.contains("\"token\""), said)
            XCTAssertTrue(said.contains("\"board\""), said)
            XCTAssertTrue(said.contains("frame"), said)
        }
        try await window.flush()
        XCTAssertNil(window.pressedAt, "the press ended with the refusal")
        XCTAssertThrowsError(try token.send(.lift), "no press is left to let go")
        try await window.flush()
        XCTAssertEqual(heard.clicks, 0, "a drag refused is no click")
        XCTAssertEqual(heard.phases, [])

        try token.send(.pressDown(at: down))
        try token.send(.lift)
        try await window.flush()
        XCTAssertEqual(heard.clicks, 1, "the next press is the view's click")
        try await window.close()
    }

    /// Words that carry a value hear no press of their own, and still go down: the drag is what is refused.
    func testWordsCarryingAValueGoDownAndRefuseAtTheDrag() async throws {
        let window = try await TestWindow(clock: TestClock()) { BoardPage(heard: Heard()) }
        let words = try window.element("words")

        try words.send(.pressDown(at: down))
        XCTAssertThrowsError(try words.send(.drag(to: Point(x: 40, y: 10)))) { error in
            XCTAssertTrue("\(error)".contains("frame"), "\(error)")
        }
        try await window.close()
    }

    /// A PREVIEW IS ITS DRAG'S: a surface described again with another binding while its drag runs leaves none of
    /// what the drag wrote once it is removed.
    func testASurfaceDescribedWithAnotherBindingLeavesNoPreviewOnRemoval() async throws {
        let area = LocalDrag<Int>()
        let original = State<Int?>(wrappedValue: nil)
        let replacement = State<Int?>(wrappedValue: nil)
        let show = State(wrappedValue: true)
        let swap = State(wrappedValue: false)
        let layout = TestLayout(size: Size(width: 200, height: 100))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            ZStack {
                if show.wrappedValue {
                    ZStack {
                        Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("token")
                    }.onLocalDrop(in: area, proposing: { _ in 2 },
                                  preview: swap.wrappedValue ? replacement.projectedValue : original.projectedValue) { _ in }
                }
            }
        }
        let token = try window.element("token")
        try token.send(.pressDown(at: Point(x: 10, y: 10)))
        try token.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
        XCTAssertEqual(original.wrappedValue, 2)
        swap.wrappedValue = true
        try await window.flush()
        show.wrappedValue = false
        try await window.flush()
        XCTAssertEqual(try window.count("token"), 0)
        XCTAssertNil(original.wrappedValue, "the preview actually written by this drag survived removal")
        try await window.close()
    }

    /// A PREVIEW MOVES WITH ITS BINDING: described again with another binding, the drag's next move writes there and
    /// clears what it wrote before; the lift clears the new one.
    func testAPreviewMovesToTheBindingTheSurfaceNowGives() async throws {
        let area = LocalDrag<Int>()
        let original = State<Int?>(wrappedValue: nil)
        let replacement = State<Int?>(wrappedValue: nil)
        let swap = State(wrappedValue: false)
        let window = try await TestWindow(
            configuration: .init(layout: TestLayout(size: Size(width: 200, height: 100))), motionLaw: .none) {
            ZStack {
                Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("token")
            }.onLocalDrop(in: area, proposing: { _ in 2 },
                          preview: swap.wrappedValue ? replacement.projectedValue : original.projectedValue) { _ in }
        }
        let token = try window.element("token")
        try token.send(.pressDown(at: Point(x: 10, y: 10)))
        try token.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
        XCTAssertEqual(original.wrappedValue, 2)
        swap.wrappedValue = true
        try await window.flush()
        try token.send(.drag(to: Point(x: 90, y: 40)))
        try await window.flush()
        XCTAssertNil(original.wrappedValue, "the old binding's preview cleared")
        XCTAssertEqual(replacement.wrappedValue, 2)
        try token.send(.lift)
        try await window.flush()
        XCTAssertNil(replacement.wrappedValue, "the lift clears the new one")
        try await window.close()
    }

    /// A LIFT IS HELD TO WHAT ITS DRAG PROPOSED: a binding described in mid-drag that holds another value lends the
    /// lift nothing - the drag proposed 2, the lift's proposal is 3, and nothing runs.
    func testALiftIsHeldToWhatItsDragProposed() async throws {
        let area = LocalDrag<Int>()
        let original = State<Int?>(wrappedValue: nil), replacement = State<Int?>(wrappedValue: 3)
        let swap = State(wrappedValue: false)
        var performed: [Int] = []
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 200, height: 100))), motionLaw: .none) {
            ZStack {
                Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("token")
            }.onLocalDrop(in: area, proposing: { _ in swap.wrappedValue ? 3 : 2 },
                          preview: swap.wrappedValue ? replacement.projectedValue : original.projectedValue) { performed.append($0) }
        }
        let token = try window.element("token")
        try token.send(.pressDown(at: Point(x: 10, y: 10)))
        try token.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
        XCTAssertEqual(original.wrappedValue, 2)
        swap.wrappedValue = true
        try await window.flush()
        try token.send(.lift)
        try await window.flush()
        XCTAssertNil(original.wrappedValue)
        XCTAssertEqual(performed, [], "the drag proposed only 2 before release")
        try await window.close()
    }

    /// Changing the surface's owner ends the drag. A late host cancellation is harmless, and removing
    /// the idle surface leaves the next drag's preview intact.
    func testACancelledDragLeavesTheNextDragsPreview() async throws {
        let first = LocalDrag<Int>(), temporary = LocalDrag<Int>(), second = LocalDrag<Int>()
        let swap = State(wrappedValue: false), show = State(wrappedValue: true)
        let shared = State<Int?>(wrappedValue: nil)
        var performed: [Int] = []
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 200, height: 100))), motionLaw: .none) {
            ZStack {
                if show.wrappedValue {
                    let area = swap.wrappedValue ? temporary : first
                    ZStack {
                        Button("First") {}.dragValue(1, in: area).accessibilityIdentifier("first")
                    }.onLocalDrop(in: area, proposing: { $0.value }, preview: shared.projectedValue) { _ in }
                }
                ZStack {
                    Button("Second") {}.dragValue(2, in: second).accessibilityIdentifier("second")
                }.onLocalDrop(in: second, proposing: { $0.value }, preview: shared.projectedValue) { performed.append($0) }
            }
        }
        let a = try window.element("first")
        try a.send(.pressDown(at: Point(x: 10, y: 10)))
        try a.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
        XCTAssertEqual(shared.wrappedValue, 1)
        swap.wrappedValue = true
        try await window.flush()
        XCTAssertNil(shared.wrappedValue, "the owner change ends the drag before cancellation")
        try a.send(.cancelPress)
        try await window.flush()
        XCTAssertNil(shared.wrappedValue, "the late cancellation leaves the preview clear")
        swap.wrappedValue = false
        try await window.flush()
        let b = try window.element("second")
        try b.send(.pressDown(at: Point(x: 10, y: 10)))
        try b.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
        XCTAssertEqual(shared.wrappedValue, 2)
        show.wrappedValue = false
        try await window.flush()
        XCTAssertEqual(shared.wrappedValue, 2, "the cancelled drag cleared the next drag's preview")
        try b.send(.lift)
        try await window.flush()
        XCTAssertEqual(performed, [2], "the second drag must still commit")
        try await window.close()
    }

    /// AN IDLE SURFACE LEAVING CLEARS NOTHING: two areas sharing one preview binding, the one that proposed nothing
    /// leaves, and the other's drag keeps its proposal and performs it on the lift.
    func testAnIdleSurfaceLeavingKeepsAnotherSurfacesPreview() async throws {
        let first = LocalDrag<Int>()
        let second = LocalDrag<Int>()
        let preview = State<Int?>(wrappedValue: nil)
        let shown = State(wrappedValue: true)
        var performed: [Int] = []
        let layout = TestLayout(size: Size(width: 200, height: 100))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            ZStack {
                if shown.wrappedValue {
                    ZStack { Text("Idle").dragValue(1, in: first) }
                        .onLocalDrop(in: first, proposing: { $0.value }, preview: preview.projectedValue) { _ in }
                }
                ZStack {
                    Button("Token") {}.dragValue(2, in: second).accessibilityIdentifier("token")
                }.onLocalDrop(in: second, proposing: { $0.value }, preview: preview.projectedValue) { performed.append($0) }
            }
        }
        let token = try window.element("token")
        try token.send(.pressDown(at: Point(x: 10, y: 10)))
        try token.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
        XCTAssertEqual(preview.wrappedValue, 2)
        shown.wrappedValue = false
        try await window.flush()
        XCTAssertEqual(preview.wrappedValue, 2, "the removed surface never proposed this operation")
        try token.send(.lift)
        try await window.flush()
        XCTAssertEqual(performed, [2], "the surviving surface still accepts the same operation")
        try await window.close()
    }

    /// A surviving surface releases its previous preview as soon as the area changes.
    func testAReplacedAreaClearsItsPreviewBeforeRemoval() async throws {
        let old = LocalDrag<Int>(), new = LocalDrag<Int>()
        let original = State<Int?>(wrappedValue: nil), replacement = State<Int?>(wrappedValue: nil)
        let swap = State(wrappedValue: false), show = State(wrappedValue: true)
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            ZStack {
                if show.wrappedValue {
                    let area = swap.wrappedValue ? new : old
                    ZStack {
                        Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("token")
                    }.onLocalDrop(in: area, proposing: { _ in 2 },
                                  preview: swap.wrappedValue ? replacement.projectedValue : original.projectedValue) { _ in }
                }
            }
        }
        let token = try window.element("token")
        try token.send(.pressDown(at: Point(x: 10, y: 10)))
        try token.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
        XCTAssertEqual(original.wrappedValue, 2)
        swap.wrappedValue = true
        try await window.flush()
        XCTAssertNil(original.wrappedValue)
        show.wrappedValue = false
        try await window.flush()
        XCTAssertEqual(try window.count("token"), 0)
        XCTAssertNil(original.wrappedValue, "the previous area still owns a removed surface's preview")
        try await window.close()
    }

    private let layout = TestLayout(size: Size(width: 200, height: 100))

    private func start(_ window: TestWindow) async throws {
        let token = try window.element("token")
        try token.send(.pressDown(at: Point(x: 10, y: 10)))
        try token.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
    }

    /// A subsequent drag needs no reference to the old area to start with a clean preview.
    func testAReleasedAreaLeavesNoPreviewForTheNextDrag() async throws {
        let area = State(wrappedValue: LocalDrag<Int>())
        weak let previous = area.wrappedValue
        let one = State<Int?>(wrappedValue: nil), two = State<Int?>(wrappedValue: nil)
        let swap = State(wrappedValue: false)
        let first = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            let current = area.wrappedValue
            ZStack {
                Button("First") {}.dragValue(1, in: current).accessibilityIdentifier("token")
            }.onLocalDrop(in: current, proposing: { $0.value },
                          preview: swap.wrappedValue ? two.projectedValue : one.projectedValue) { _ in }
        }
        try await start(first)
        XCTAssertEqual(one.wrappedValue, 1)
        area.wrappedValue = LocalDrag<Int>()
        swap.wrappedValue = true
        try await first.flush()
        try await first.close()
        XCTAssertNil(previous, "the old area was released")
        let b = LocalDrag<Int>()
        let next = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            ZStack {
                Button("Next") {}.dragValue(2, in: b).accessibilityIdentifier("token")
            }.onLocalDrop(in: b, proposing: { $0.value }, preview: two.projectedValue) { _ in }
        }
        try await start(next)
        XCTAssertEqual(two.wrappedValue, 2)
        XCTAssertNil(one.wrappedValue, "the old claim survived even the next drag")
        try next.element("token").send(.cancelPress)
        try await next.flush()
        try await next.close()
    }

    /// An idle area no longer refuses a drop after cancellation through its replacement.
    func testACancelledAreaReturnsWithoutRefusal() async throws {
        let first = LocalDrag<Int>(), replacement = LocalDrag<Int>()
        let preview = State<Int?>(wrappedValue: nil), swap = State(wrappedValue: false)
        let layout = TestLayout(size: Size(width: 200, height: 100))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            let area = swap.wrappedValue ? replacement : first
            ZStack {
                Button("Token") {}.dragValue(1, in: area).accessibilityIdentifier("token")
            }.onLocalDrop(in: area, proposing: { _ in nil as Int? }, preview: preview.projectedValue) { _ in }
                .accessibilityIdentifier("surface")
        }
        let token = try window.element("token")
        let surface = try window.element("surface")
        try token.send(.pressDown(at: Point(x: 10, y: 10)))
        try token.send(.drag(to: Point(x: 80, y: 30)))
        try await window.flush()
        XCTAssertEqual(try surface.value(ZStackContract.localDropRefused), true, "refusal while dragging")
        swap.wrappedValue = true
        try await window.flush()
        try token.send(.cancelPress)
        try await window.flush()
        XCTAssertNotEqual(try surface.value(ZStackContract.localDropRefused), true, "the replacement is idle")
        swap.wrappedValue = false
        try await window.flush()
        XCTAssertNotEqual(try surface.value(ZStackContract.localDropRefused), true, "the old area is idle after cancellation")
        try await window.close()
    }

    private weak var preview: State<Int?>?
    private weak var oldArea: LocalDrag<Int>?

    private func closeAfterRebinding(drag: Bool) async throws {
        let area = State(wrappedValue: LocalDrag<Int>())
        oldArea = area.wrappedValue
        let first = State<Int?>(wrappedValue: nil), second = State<Int?>(wrappedValue: nil)
        preview = first
        let swap = State(wrappedValue: false)
        let layout = TestLayout(size: Size(width: 200, height: 100))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
            let current = area.wrappedValue
            ZStack {
                Button("Token") {}.dragValue(1, in: current).accessibilityIdentifier("token")
            }.onLocalDrop(in: current, proposing: { $0.value },
                          preview: swap.wrappedValue ? second.projectedValue : first.projectedValue) { _ in }
        }
        if drag {
            let token = try window.element("token")
            try token.send(.pressDown(at: Point(x: 10, y: 10)))
            try token.send(.drag(to: Point(x: 80, y: 30)))
            try await window.flush()
            XCTAssertEqual(first.wrappedValue, 1)
        }
        area.wrappedValue = LocalDrag<Int>()
        swap.wrappedValue = true
        try await window.flush()
        try await window.close()
    }

    /// A claim retains neither the area nor its preview state after teardown.
    func testADragReleasesItsPreviewStateWithItsWindow() async throws {
        try await closeAfterRebinding(drag: false)
        XCTAssertNil(oldArea)
        XCTAssertNil(preview, "control without a drag")
        try await closeAfterRebinding(drag: true)
        XCTAssertNil(oldArea)
        XCTAssertTrue(preview == nil, "the preview state is retained after its area and window died")
    }
}

@MainActor
private final class Heard {
    var clicks = 0
    var phases: [GesturePhase] = []
}

private struct BoardPage: View {
    let heard: Heard
    private let area = LocalDrag<Int>()

    var body: some View {
        ZStack {
            Button("Token") { heard.clicks += 1 }
                .accessibilityIdentifier("token")
                .dragValue(7, in: area)
            Text("Words")
                .accessibilityIdentifier("words")
                .dragValue(8, in: area)
        }
        .accessibilityIdentifier("board")
        .onLocalDropUpdated(in: area) { drop in heard.phases.append(drop.phase) }
    }
}
