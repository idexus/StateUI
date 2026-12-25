// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

@MainActor
final class LocalDropTests: XCTestCase {
    private struct Note: Equatable { let number: Int }
    private let area = LocalDrag<Note>()
    private let other = LocalDrag<Note>()
    private var heard: [(Note, GesturePhase, Point, LayoutDirection)] = []
    private var runtime: HostRuntime!
    private let present = State(wrappedValue: true)
    private var ended = 0

    override func setUp() async throws {
        Renderer.shared.setApplication(OneWindowApplication { [self] in
            ZStack {
                if self.present.wrappedValue {
                    Text("note").id("source").dragValue(Note(number: 7), in: self.area)
                        .onDragEnded { self.ended += 1 }
                }
                Text("other").id("unrelated").dragValue(Note(number: 8), in: self.other)
            }
            .onLocalDropUpdated(in: self.area) { [self] in heard.append(($0.value, $0.phase, $0.at, $0.layoutDirection)) }
            .id("area").layoutDirection(.rightToLeft)
        })
        runtime = .still()
        runtime.connectWindow()
        runtime.pump.turn()
        for (id, x, y, width, height) in [("source", 145.0, 250.0, 20.0, 20.0), ("area", 100, 200, 320, 180)] {
            let element = try XCTUnwrap(runtime.tree.root?.first(id: .named(id)))
            (element.native as? NoView)?.frame = [0, 0, width, height, x, y, x, y]
        }
    }

    func testNativeCarryUsesItsSurfaceAndCommitsOnlyOnce() throws {
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        let unrelated = try XCTUnwrap(runtime.tree.root?.first(id: .named("unrelated")))
        XCTAssertTrue(source.carriesLocalValue)
        XCTAssertFalse(unrelated.carriesLocalValue)
        for phase in [GesturePhase.began, .changed, .ended, .ended] {
            source.hear(.drag(phase, x: phase == .began ? 0 : 35, y: 0, from: Point(x: 2, y: 3)), in: runtime)
        }
        XCTAssertEqual(heard.map { $0.0 }, Array(repeating: Note(number: 7), count: 3))
        XCTAssertEqual(heard.map { $0.1 }, [.began, .changed, .ended])
        XCTAssertEqual(heard.map { $0.2 }, [Point(x: 47, y: 53), Point(x: 82, y: 53), Point(x: 82, y: 53)])
        XCTAssertTrue(heard.allSatisfy { $0.3 == .rightToLeft })
        XCTAssertEqual(ended, 1)
    }

    /// The surface owning a source is the nearest around it - one of another scope between owns it not, nor does the
    /// surface of its own scope around that: nobody owns it, and it carries no private value.
    func testASurfaceOfAnotherScopeBetweenLeavesTheSourceUnowned() throws {
        Renderer.shared.setApplication(OneWindowApplication { [self] in
            ZStack {
                ZStack {
                    Text("note").id("source").dragValue(Note(number: 7), in: self.area)
                }
                .onLocalDropUpdated(in: self.other) { _ in }.id("inner")
            }
            .onLocalDropUpdated(in: self.area) { _ in }.id("outer")
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        let outer = try XCTUnwrap(runtime.tree.root?.first(id: .named("outer")))

        XCTAssertNil(source.localDropTarget, "the nearest surface is of another scope")
        XCTAssertFalse(source.carriesLocalValue)
        XCTAssertFalse(source.localDropTarget === outer, "the surface of its scope around that owns it not")
    }

    /// A surface hearing the drag alone, with no proposal, takes every value: no refusal is shown.
    func testASurfaceWithNoProposalTakesEveryValue() throws {
        let area = try XCTUnwrap(runtime.tree.root?.first(id: .named("area")))
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        source.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        source.hear(.drag(.changed, x: 35, y: 0, from: .zero), in: runtime)
        runtime.pump.turn()
        XCTAssertNil(area.value(ZStackContract.localDropRefused.token))
        XCTAssertFalse(LocalDropAnswer.refuses(area.bool(ZStackContract.localDropRefused.token)))
    }

    func testCancelAndLiftOutsideNeverCommit() throws {
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        for end in [GesturePhase.ended, .cancelled] {
            source.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
            source.hear(.drag(end, x: 500, y: 0, from: .zero), in: runtime)
        }
        XCTAssertEqual(heard.map { $0.1 }, [.began, .cancelled, .began, .cancelled])
        XCTAssertEqual(ended, 2)
    }

    func testRemovingTheSourceClearsTheSurvivingTarget() throws {
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        source.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        present.wrappedValue = false
        runtime.pump.turn()
        source.hear(.drag(.ended, x: 0, y: 0, from: .zero), in: runtime)
        XCTAssertEqual(heard.map { $0.1 }, [.began, .cancelled])
        XCTAssertEqual(ended, 0, "an element that left has no callable application handler")
    }

    func testALateLiftFromTheRemovedSourceCannotCommitANewDragWithTheSameKey() throws {
        let old = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        old.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        present.wrappedValue = false
        runtime.pump.turn()
        present.wrappedValue = true
        runtime.pump.turn()
        let replacement = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        XCTAssertFalse(old === replacement)
        (replacement.native as? NoView)?.frame = [0, 0, 20, 20, 145, 250, 145, 250]
        replacement.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        old.hear(.drag(.ended, x: 0, y: 0, from: .zero), in: runtime)
        XCTAssertEqual(heard.map { $0.1 }, [.began, .cancelled, .began])
        replacement.hear(.drag(.ended, x: 0, y: 0, from: .zero), in: runtime)
        XCTAssertEqual(heard.map { $0.1 }, [.began, .cancelled, .began, .ended])
        XCTAssertEqual(ended, 1)
    }

    /// A SOURCE TURNED OFF AS IT IS DRAGGED IS DRAGGED ON, and is none once that drag ends: one drag at a time turns it off itself.
    func testASourceTurnedOffIsDraggedToItsEnd() throws {
        let draggable = State(wrappedValue: true)
        Renderer.shared.setApplication(OneWindowApplication { [self] in
            ZStack {
                Text("note").id("source").dragValue(Note(number: 7), in: self.area)
                    .onDragEnded { self.ended += 1 }
                    .isDraggable(draggable.wrappedValue)
            }
            .onLocalDropUpdated(in: self.area) { [self] in heard.append(($0.value, $0.phase, $0.at, $0.layoutDirection)) }
            .id("area")
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        for (id, x, y, width, height) in [("source", 145.0, 250.0, 20.0, 20.0), ("area", 100, 200, 320, 180)] {
            let element = try XCTUnwrap(runtime.tree.root?.first(id: .named(id)))
            (element.native as? NoView)?.frame = [0, 0, width, height, x, y, x, y]
        }
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        source.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)

        draggable.wrappedValue = false
        runtime.pump.turn()

        XCTAssertTrue(source.carriesLocalValue, "its host would take the native source away, and the end with it")
        source.hear(.drag(.changed, x: 5, y: 0, from: .zero), in: runtime)
        source.hear(.drag(.ended, x: 5, y: 0, from: .zero), in: runtime)
        XCTAssertEqual(heard.map { $0.1 }, [.began, .changed, .ended])
        XCTAssertEqual(ended, 1)
        XCTAssertFalse(source.carriesLocalValue, "turned off, it is dragged still")
    }

    /// A CARD TAKEN OUT OF ITS SURFACE, OR DISABLED WITH IT, IS DRAGGED NO MORE: its surface and it hear so at once, and once.
    func testAChangeAboveTheSourceEndsAnUnownedDrag() throws {
        for move in [true, false] {
            let area = LocalDrag<Int>()
            let changed = State(wrappedValue: false)
            var phases: [GesturePhase] = []
            var endings = 0

            func card() -> some View {
                VStack {
                    Text("Card")
                        .dragValue(7, in: area)
                        .onDragEnded { endings += 1 }
                        .id("face")
                }
                .id("card")
            }

            Renderer.shared.setApplication(OneWindowApplication {
                VStack {
                    ZStack {
                        if !move || !changed.wrappedValue { card() }
                    }
                    .onLocalDropUpdated(in: area) {
                        phases.append($0.phase)
                    }
                    .isEnabled(move || !changed.wrappedValue)
                    .id("board")
                }
                .identityScope(keeping: ["card"])
            })

            let runtime = HostRuntime.still()
            runtime.connectWindow()
            runtime.pump.turn()

            let source = try XCTUnwrap(
                runtime.tree.root?.first(id: .named("face")))
            let board = try XCTUnwrap(
                runtime.tree.root?.first(id: .named("board")))

            (source.native as? NoView)?.frame =
                [0, 0, 40, 40, 10, 10, 10, 10]
            (board.native as? NoView)?.frame =
                [0, 0, 200, 100, 0, 0, 0, 0]

            source.hear(.drag(.began, x: 0, y: 0, from: .zero),
                        in: runtime)
            XCTAssertEqual(phases, [.began])

            changed.wrappedValue = true
            runtime.pump.turn()

            XCTAssertIdentical(
                runtime.tree.root?.first(id: .named("face")), source)
            XCTAssertNil(runtime.tree.localDrag,
                         "the old drag survived, moved \(move)")
            XCTAssertEqual(phases, [.began, .cancelled])
            XCTAssertEqual(endings, 1)

            source.hear(.drag(.ended, x: 20, y: 0, from: .zero),
                        in: runtime)
            XCTAssertEqual(endings, 1, "the late lift ended it twice")
        }
    }

    /// WHAT A DRAG WAS OFFERED WITH STANDS UNTIL IT ENDS; what was said meanwhile is offered then. Its end is heard once, a view
    /// disabled meanwhile hearing it at once.
    func testADragsOfferStandsUntilItEnds() throws {
        for disables in [false, true] {
            let words = State(wrappedValue: "Before"), enabled = State(wrappedValue: true)
            var ends = 0
            Renderer.shared.setApplication(OneWindowApplication {
                VStack { Text("note").dragText(words.wrappedValue).onDragEnded { ends += 1 }.id("source") }
                    .isEnabled(enabled.wrappedValue)
            })
            let runtime = HostRuntime.still()
            runtime.connectWindow()
            runtime.pump.turn()
            let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
            source.hear(.dragStarted, in: runtime)
            words.wrappedValue = "After"
            runtime.pump.turn()
            XCTAssertEqual(source.dragAndDropOffer.words, "Before", "the drag under way lost its source")
            if disables {
                enabled.wrappedValue = false
                runtime.pump.turn()
                XCTAssertEqual(ends, 1, "a disabled view is told no more by its toolkit")
            }
            source.hear(.dragEnded, in: runtime)
            runtime.pump.turn()
            XCTAssertEqual(ends, 1)
            XCTAssertEqual(source.dragAndDropOffer.words, "After")
        }
    }

    /// A CARD MOVED WITHIN ITS OWN SURFACE AS IT IS DRAGGED IS DRAGGED ON.
    func testACardMovedInItsSurfaceIsDraggedOn() throws {
        let area = LocalDrag<Int>()
        let moved = State(wrappedValue: false)
        var phases: [GesturePhase] = []
        func card() -> some View { VStack { Text("Card").dragValue(7, in: area).id("face") }.id("card") }
        Renderer.shared.setApplication(OneWindowApplication {
            ZStack {
                VStack { if !moved.wrappedValue { card() } }
                VStack { if moved.wrappedValue { card() } }
            }
            .onLocalDropUpdated(in: area) { phases.append($0.phase) }
            .id("board")
            .identityScope(keeping: ["card"])
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        for (id, width) in [("face", 40.0), ("board", 200)] {
            (runtime.tree.root?.first(id: .named(id))?.native as? NoView)?.frame = [0, 0, width, 100, 0, 0, 0, 0]
        }
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("face")))
        source.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        moved.wrappedValue = true
        runtime.pump.turn()
        source.hear(.drag(.changed, x: 20, y: 0, from: .zero), in: runtime)
        source.hear(.drag(.ended, x: 20, y: 0, from: .zero), in: runtime)
        XCTAssertEqual(phases, [.began, .changed, .ended])
    }

    /// A DRAG WHOSE END NEVER CAME GIVES WAY TO THE NEXT, and what is said now is offered as that one ends.
    func testTheNextDragEndsOneWhoseEndNeverCame() throws {
        let words = State(wrappedValue: "Before")
        Renderer.shared.setApplication(OneWindowApplication {
            VStack { Text("note").dragText(words.wrappedValue).id("source") }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        let native = try XCTUnwrap(source.native as? NoView)
        source.hear(.dragStarted, in: runtime)
        words.wrappedValue = "After"
        runtime.pump.turn()

        // No end came. The next drag carries what the host offers still.
        source.hear(.dragStarted, in: runtime)
        XCTAssertEqual(source.dragAndDropOffer.words, "Before", "its source would be taken away as it is dragged")
        native.appliedChanges = []
        source.hear(.dragEnded, in: runtime)
        XCTAssertEqual(source.dragAndDropOffer.words, "After")
        XCTAssertEqual(native.appliedChanges.count, 1, "the host goes on offering the old words")
    }

    /// A PRESS IS READ WHERE THE CARD AND ITS SURFACE ARE DRAWN: a frame counts no move of theirs, nor of what holds them.
    func testAPressIsReadWhereTheCardAndItsSurfaceAreDrawn() throws {
        for byFrame in [false, true] {
            let area = LocalDrag<Int>()
            var heard: [Point] = []
            Renderer.shared.setApplication(OneWindowApplication {
                VStack {
                    ZStack {
                        VStack { Text("Card").translationX(10).dragValue(7, in: area).id("card") }.translationX(80)
                    }
                    .onLocalDropUpdated(in: area) { heard.append($0.at) }
                    .translationX(200)
                    .id("board")
                }
                .translationY(30)
            })
            let runtime = HostRuntime.still()
            runtime.connectWindow()
            runtime.pump.turn()
            for id in ["card", "board"] {
                let native = try XCTUnwrap(runtime.tree.root?.first(id: .named(id))?.native as? NoView)
                native.frame = [0, 0, 400, 100, 0, 0, 0, 0]
                native.pressStandsOverItsFrame = byFrame
            }
            let card = try XCTUnwrap(runtime.tree.root?.first(id: .named("card")))
            // The same place of the window, 95 across the board and 5 down it: told from the card as drawn, or from its frame.
            card.hear(.drag(.began, x: 0, y: 0, from: byFrame ? Point(x: 295, y: 35) : Point(x: 5, y: 5)), in: runtime)
            card.hear(.drag(.changed, x: 20, y: 1, from: .zero), in: runtime)
            XCTAssertEqual(heard, [Point(x: 95, y: 5), Point(x: 115, y: 6)], "told from its frame: \(byFrame)")
        }
    }

    /// AN OVERLAY STANDS OVER THE PAGE, unmoved by the view declaring it.
    func testAnOverlaysSurfaceIsNotMovedByTheViewDeclaringIt() throws {
        let area = LocalDrag<Int>()
        var heard: [Point] = []
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Text("Page")
                    .overlays {
                        ZStack { Text("Card").dragValue(7, in: area).id("card") }
                            .onLocalDropUpdated(in: area) { heard.append($0.at) }
                            .id("board")
                    }
                    .translationX(80)
            }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        for id in ["card", "board"] {
            let native = try XCTUnwrap(runtime.tree.root?.first(id: .named(id))?.native as? NoView)
            native.frame = [0, 0, 400, 100, 0, 0, 0, 0]
            native.pressStandsOverItsFrame = true
        }
        let card = try XCTUnwrap(runtime.tree.root?.first(id: .named("card")))
        card.hear(.drag(.began, x: 0, y: 0, from: Point(x: 5, y: 5)), in: runtime)
        XCTAssertEqual(heard, [Point(x: 5, y: 5)])
    }
}
