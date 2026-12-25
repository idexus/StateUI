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


    /// A SOURCE ITS DESCRIPTION TURNS OFF ENDS ITS DRAG, as one a state turns off does.
    func testDescribingTheSourceOffEndsItsDrag() throws {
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

        XCTAssertNil(runtime.tree.localDrag)
        XCTAssertEqual(heard.map { $0.1 }, [.began, .cancelled], "the surface keeps a preview nobody ends")
        XCTAssertEqual(ended, 1)
    }
}
