// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// `.onChanged` runs when the value is not what the element carried last render
// - and only then. Design: docs/design/core/identity-and-diffing.md#watching-values

import XCTest
@_spi(Host) @testable import StateUI

/// A view watching its own state, the way an application writes it.
private struct Watcher: View {
    @State var count = 0
    let log: Log

    var body: some View {
        VStack {
            Button("Bump").onClicked { count += 1 }
        }
        .onChanged(count) { log.lines.append("moved") }
    }
}

/// The lines a handler wrote, shared with the test the way a `@State` box is:
/// a class, so the closure and the assert read one storage.
private final class Log: @unchecked Sendable {
    var lines: [String] = []
}

@MainActor
final class ChangesTests: XCTestCase {
    // MARK: - When it fires

    func testAChangedValueRunsTheHandler() {
        let renders = Renders()
        let log = Log()

        func tree(_ value: Int) -> Node {
            VStack { Text("\(value)") }
                .onChanged(value) { log.lines.append("fired") }
                .node
        }

        renders.render(tree(1))
        renders.render(tree(2))

        XCTAssertEqual(log.lines, ["fired"])
    }

    func testAnUnchangedValueDoesNotRun() {
        let renders = Renders()
        let log = Log()

        func tree(_ value: Int) -> Node {
            VStack { Text("\(value)") }
                .onChanged(value) { log.lines.append("fired") }
                .node
        }

        renders.render(tree(1))
        renders.render(tree(1))
        renders.render(tree(1))

        XCTAssertTrue(log.lines.isEmpty, "the value never moved and the handler ran anyway")
    }

    func testTheFirstRenderNeverFires() {
        let renders = Renders()
        let log = Log()

        renders.render(
            VStack { Text("x") }
                .onChanged(7) { log.lines.append("fired") }
                .node)

        XCTAssertTrue(log.lines.isEmpty,
            "a view arriving is not a value changing - that is .onCreated's job")
    }

    func testTheHandlerGetsTheOldAndTheNewValue() {
        let renders = Renders()
        let log = Log()

        func tree(_ value: Int) -> Node {
            VStack { Text("\(value)") }
                .onChanged(value) { old, new in log.lines.append("\(old) -> \(new)") }
                .node
        }

        renders.render(tree(3))
        renders.render(tree(8))

        XCTAssertEqual(log.lines, ["3 -> 8"])
    }

    func testEachWatchAnswersForItsOwnValue() {
        let renders = Renders()
        let log = Log()

        func tree(a: Int, b: String) -> Node {
            VStack { Text(b) }
                .onChanged(a) { log.lines.append("a") }
                .onChanged(b) { log.lines.append("b") }
                .node
        }

        renders.render(tree(a: 1, b: "x"))
        renders.render(tree(a: 1, b: "y"))
        renders.render(tree(a: 2, b: "y"))

        XCTAssertEqual(log.lines, ["b", "a"],
            "two watches on one view answered for each other's values")
    }

    // MARK: - When it starts over instead

    func testAReplacedElementStartsOver() {
        let renders = Renders()
        let log = Log()

        renders.render(
            VStack { Text("x") }.onChanged(1) { log.lines.append("fired") }.node)

        // A different node type at the same position replaces the control -
        // and a replaced element has nothing to have changed FROM.
        renders.render(
            Grid { Text("x") }.onChanged(2) { log.lines.append("fired") }.node)

        XCTAssertTrue(log.lines.isEmpty, "a replaced element fired as though it continued")
    }

    func testADifferentCountOfWatchesStartsOver() {
        let renders = Renders()
        let log = Log()

        renders.render(
            VStack { Text("x") }
                .onChanged(1) { log.lines.append("first") }
                .node)

        // An `.onChanged` written under an `if` appears and moves every slot
        // after it: the safe reading is "different watches", not "all changed".
        renders.render(
            VStack { Text("x") }
                .onChanged("extra") { log.lines.append("extra") }
                .onChanged(2) { log.lines.append("first") }
                .node)

        XCTAssertTrue(log.lines.isEmpty,
            "a changed number of watches was read as the values changing")
    }

    func testAChangedValueTypeStartsOver() {
        let renders = Renders()
        let log = Log()

        renders.render(
            VStack { Text("x") }.onChanged(1) { log.lines.append("fired") }.node)
        renders.render(
            VStack { Text("x") }.onChanged("1") { log.lines.append("fired") }.node)

        XCTAssertTrue(log.lines.isEmpty,
            "a slot that changed its value type fired instead of starting over")
    }

    // MARK: - Where it can be written

    func testAWatchOnAComposedViewSurvivesTheExpansion() {
        let renders = Renders()
        let log = Log()

        struct Panel: View {
            var body: some View { Text("panel") }
        }

        func tree(_ value: Int) -> Node {
            VStack {
                Panel().onChanged(value) { log.lines.append("fired") }
            }.node
        }

        renders.render(tree(1))
        renders.render(tree(2))

        XCTAssertEqual(log.lines, ["fired"],
            "a watch written on a composed view was lost when the placeholder expanded")
    }

    /// A watch written on a composed view keeps watching while the view stands - across the branches its body
    /// shows: it fires as the value moves with the branch, and not when the branch alone changes.
    func testAWatchOnAComposedViewKeepsWatchingAcrossItsBranches() {
        let renders = Renders()
        let log = Log()

        struct Signed: View {
            let signedIn: Bool
            var body: some View {
                if signedIn { HStack { Text("reader") } } else { VStack { Text("sign in") } }
            }
        }

        func tree(_ signedIn: Bool, _ user: Int?) -> Node {
            VStack { Signed(signedIn: signedIn).onChanged(user) { log.lines.append("user \(user ?? 0)") } }.node
        }

        renders.render(tree(false, nil))
        renders.render(tree(true, 7))
        renders.render(tree(true, 7))
        renders.render(tree(false, 7))
        renders.render(tree(false, nil))

        XCTAssertEqual(log.lines, ["user 7", "user 0"], "the value moved twice, once as the branch changed")
    }

    /// A watch written on a view scope stands on its anchor, holding whichever branch of the `if/else` it holds shows.
    func testAWatchOnAViewScopeKeepsWatchingAcrossItsBranches() {
        let renders = Renders()
        let log = Log()

        func tree(_ signedIn: Bool, _ user: Int?) -> Node {
            VStack {
                ViewScope {
                    if signedIn { HStack { Text("reader") } } else { VStack { Text("sign in") } }
                }
                .onChanged(user) { log.lines.append("user \(user ?? 0)") }
            }.node
        }

        let first = renders.render(tree(false, nil))
        renders.render(tree(true, 7))
        renders.render(tree(true, 7))
        renders.render(tree(false, nil))

        XCTAssertEqual(first.children.map(\.type), [.anchor], "the scope stands as its anchor")
        XCTAssertEqual(first.children.first?.children.map(\.type), [.stack], "holding the branch shown")
        XCTAssertEqual(log.lines, ["user 7", "user 0"], "the value moved twice, once as the branch changed")
    }

    /// A watch written in a branch is that branch's view's: the other branch's starts over.
    func testAWatchWrittenInABranchStartsOverWithItsBranch() {
        let renders = Renders()
        let log = Log()

        struct Branches: View {
            let first: Bool
            let value: Int
            let log: Log
            var body: some View {
                if first {
                    HStack { Text("a") }.onChanged(value) { log.lines.append("a") }
                } else {
                    VStack { Text("b") }.onChanged(value) { log.lines.append("b") }
                }
            }
        }

        renders.render(VStack { Branches(first: true, value: 1, log: log) }.node)
        renders.render(VStack { Branches(first: false, value: 2, log: log) }.node)

        XCTAssertTrue(log.lines.isEmpty, "a branch's watch fired with what the other branch watched")
    }

    func testAWatchInsideAContentGetterSeesItsOwnStateMove() {
        let renders = Renders()
        let log = Log()
        let view = Watcher(log: log)

        renders.render(Node(type: "Window", children: [view.node]))
        renders.render(Node(type: "Window", children: [view.node]))

        XCTAssertTrue(log.lines.isEmpty, "nothing moved yet")

        // The state the watch reads is on the view; a render after the write
        // carries the new value against the kept one.
        view.count = 5
        renders.render(Node(type: "Window", children: [view.node]), changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(log.lines, ["moved"])
    }

    // MARK: - What the handler may do

    func testAHandlerThatWritesStateAsksForTheNextRender() {
        let renders = Renders()
        let echo = State(0)
        let reader = reading { _ = echo.wrappedValue }
        defer { _ = reader }

        func tree(_ value: Int) -> Node {
            VStack { Text("\(value)") }
                .onChanged(value) { _, new in echo.wrappedValue = new }
                .node
        }

        renders.render(tree(1))
        Renderer.shared.clearInvalidation()

        renders.render(tree(9))

        XCTAssertEqual(echo.wrappedValue, 9)
        XCTAssertFalse(Renderer.shared.pendingChanges.isEmpty, """
            the handler's state write was swallowed by the render that fired it \
            - it must land AFTER the render's bookkeeping clears, so it asks for \
            the next one. See ModifiableElement+Changes.swift.
            """)

        Renderer.shared.clearInvalidation()
    }

    func testAChangeIsReportedOnce() {
        let renders = Renders()
        let log = Log()

        func tree(_ value: Int) -> Node {
            VStack { Text("\(value)") }
                .onChanged(value) { log.lines.append("fired") }
                .node
        }

        renders.render(tree(1))
        renders.render(tree(2))
        renders.render(tree(2))
        renders.render(tree(2))

        XCTAssertEqual(log.lines, ["fired"],
            "one change fired more than once - the taken list was not cleared")
    }

    // MARK: - Interplay with the walks

    func testAWatchWrittenOnACarriedViewFiresWhenItsValueMoves() {
        struct Row: View {
            let item: String
            var body: some View { Text(item) }
        }

        let renders = Renders()
        let log = Log()

        func tree(item: String, watched: Int) -> Node {
            VStack {
                Row(item: item)
                    .onChanged(watched) { log.lines.append("fired") }
            }.node
        }

        renders.render(tree(item: "a", watched: 1))

        // The row's inputs held and so did the watched value, so the row is
        // carried: no fresh value was computed, and nothing compares.
        renders.render(tree(item: "a", watched: 1))
        XCTAssertTrue(log.lines.isEmpty)

        // The watched value moved - a thing the parent WROTE on the row - so
        // the row is built again and the watch compares the fresh value
        // against the kept one.
        renders.render(tree(item: "a", watched: 2))
        XCTAssertEqual(log.lines, ["fired"])
    }

    func testACleanWalkLeavesWatchesAlone() {
        let renders = Renders()
        let log = Log()
        let view = Watcher(log: log)

        renders.render(Node(type: "Window", children: [view.node]))

        // A clean walk builds nothing, so no fresh values exist to compare -
        // and a watch must not fire from a walk that computed nothing.
        renders.revisit(changed: [])

        XCTAssertTrue(log.lines.isEmpty, "a clean walk fired a watch without a fresh value")
    }

    // MARK: - Animations

    /// The one road an animation has INTO `.onChanged`, pinned end to end.
    ///
    /// An animation writes the CONTROL, never the tree, so a watch cannot see
    /// it directly - but a property the host REPORTS (a scroller's
    /// `.scrollOffset($offset)`) comes back as it moves: the host writes the state,
    /// and the watch hears the state - report by report while the scroller
    /// glides, and the last report carries the value it ended on. This test
    /// stands in for the host exactly as a host behaves, with the write the
    /// host makes, so what it pins is everything on this side of that write.
    func testAReportedPropertyReachesAWatchThroughItsBinding() {
        let renders = Renders()
        let log = Log()
        let offset = State(Point.zero)

        func tree() -> Node {
            VStack {
                ScrollView { Text("long") }
                    .scrollOffset(offset.projectedValue)
            }
            .onChanged(offset.wrappedValue) { old, new in log.lines.append("\(old.y) -> \(new.y)") }
            .node
        }

        renders.render(tree())

        // What the host writes when a scroll - a gliding one included - moves
        // the offset. Nothing fires yet: no render has compared anything.
        slid(offset.number, to: Point(x: 0, y: 250))
        XCTAssertEqual(offset.wrappedValue.y, 250)
        XCTAssertTrue(log.lines.isEmpty, "the watch fired before any render compared")

        renders.render(tree())

        XCTAssertEqual(log.lines, ["0.0 -> 250.0"],
            "a reported property did not reach the watch through its binding")

        Renderer.shared.clearInvalidation()
    }

    /// A REPORT IS A WRITE: what the platform measured lands on the state, and
    /// whoever reads that state at build is asked for a render for it - a body
    /// printing the offset is built again once per report, and nobody else is.
    func testAReportedPropertyAsksItsReadersForARender() {
        let renders = Renders()
        let offset = State(Point.zero)
        let reader = reading { _ = offset.wrappedValue }

        renders.render(VStack { ScrollView { Text("long") }.scrollOffset(offset.projectedValue) }.node)

        Renderer.shared.clearInvalidation()
        slid(offset.number, to: Point(x: 0, y: 250))

        XCTAssertEqual(offset.wrappedValue.y, 250)
        XCTAssertTrue(Renderer.shared.needsRender, "the body that reads the offset is asked")

        _ = reader
        Renderer.shared.clearInvalidation()
    }

    /// An offset is ONE POINT, so a report carries both axes at once - the
    /// host's own write onto the image, said by the number the state was issued.
    func testAnOffsetReportCarriesBothAxes() {
        let renders = Renders()
        let offset = State(Point.zero)

        renders.render(VStack { ScrollView { Text("wide") }.scrollOffset(offset.projectedValue) }.node)
        slid(offset.number, to: Point(x: 120, y: 40))

        XCTAssertEqual(offset.wrappedValue.x, 120, "the horizontal half did not reach its state")
        XCTAssertEqual(offset.wrappedValue.y, 40, "the vertical half did not reach its state")

        Renderer.shared.clearInvalidation()
    }

    /// The road OUT: a change handler may call an act, and may await the answer.
    ///
    /// The message carrying the changed value is packed before the handler is
    /// queued - see docs/design/core/render.md - so the act is asked for against an
    /// interface already showing the change. The handler then resumes with the
    /// act's own answer, exactly as a button's handler would.
    @MainActor
    func testAChangeHandlerMayAwaitAnAct() async throws {
        let renders = Renders()
        let card = Control<TextField>()
        let finished = State(false)

        func tree(_ value: Int) -> Node {
            VStack { TextField("\(value)").id("card").control(card) }
                .onChanged(value, policy: .cancelPrevious) { finished.wrappedValue = try await card.focus() }
                .node
        }

        _ = drainedActs()
        renders.render(tree(1))
        renders.render(tree(2))

        // The handler ran up to its await and the act is on the queue, named
        // and addressed the way every act is.
        let acts = drainedActs()
        XCTAssertEqual(acts.first?.name, "FocusElement.focus")
        XCTAssertEqual(Array(acts.first?.arguments.prefix(1) ?? []), [.values([.number(1), .string("card")])])

        // The host reports the view took the focus; the handler resumes and
        // writes what it was told.
        let completion = try XCTUnwrap(acts.compactMap(\.completion).first)

        ReplyBuffer.current = .finished([.bool(true)])
        if Renderer.shared.dispatch(completion) { _ = await settle() }

        XCTAssertTrue(finished.wrappedValue,
            "the handler never resumed with the animation's answer")

        Renderer.shared.clearInvalidation()
    }

    func testAWatchFiresOnTheCleanWalkWhenItsStateMoved() {
        let renders = Renders()
        let log = Log()
        let view = Watcher(log: log)

        renders.render(Node(type: "Window", children: [view.node]))

        // The tracked path, which is what a slider or an entry actually takes:
        // the write names its storage, the walk rebuilds just that view from
        // its placeholder, and the fresh value is compared against the kept
        // one.
        Renderer.shared.clearInvalidation()
        view.count = 5

        renders.revisit(changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(log.lines, ["moved"],
            "the clean walk rebuilt the view and did not compare its watch")

        Renderer.shared.clearInvalidation()
    }
}
