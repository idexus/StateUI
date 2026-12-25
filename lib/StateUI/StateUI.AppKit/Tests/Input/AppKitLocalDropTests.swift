// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit

@MainActor
final class AppKitLocalDropTests: XCTestCase {
    func testOnePrivateFormatAndOneReleaseAtTheSurfacePoint() throws {
        let area = LocalDrag<Int>()
        var phases: [GesturePhase] = [], locations: [Point] = []
        let host = AppKitRuntime.running {
            ZStack {
                Surface().dragValue(17, in: area).id("source")
                    .area(.absolute(Rect(x: 10, y: 10, width: 40, height: 40)))
            }
            .onLocalDropUpdated(in: area) { drop in
                XCTAssertEqual(drop.value, 17)
                phases.append(drop.phase)
                locations.append(drop.at)
            }
            .width(160).height(90).id("area")
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let surface = try XCTUnwrap(host.viewForTesting(id: .named("area")) as? AppKitZStackView)
        surface.frame.size = NSSize(width: 160, height: 90)
        surface.layoutSubtreeIfNeeded()
        XCTAssertTrue(surface.registeredDraggedTypes.contains(.localValue))
        XCTAssertEqual(AppKitDragSource.carriedPart().types, [.localValue])
        let source = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("source"))?.native as? AppKitElement)
        let native = try XCTUnwrap(source.dragSource), view = try XCTUnwrap(source.view)
        XCTAssertTrue(native.carriesPart)
        let start = view.convert(NSPoint(x: 5, y: 5), to: nil)
        let destination = surface.convert(NSPoint(x: 90, y: 30), to: nil)
        native.partBegan(at: start)
        native.partMoved(to: destination)
        native.partEnded(at: destination, phase: .ended)
        XCTAssertEqual(phases, [.began, .changed, .ended])
        XCTAssertEqual(locations.last, Point(x: 90, y: 30))
    }

    /// The surface taken away during AppKit's drag clears its preview, and the part let go after performs nothing.
    func testASurfaceTakenAwayDuringTheDragClearsItsPreview() throws {
        let area = LocalDrag<Int>()
        let preview = State<Int?>(wrappedValue: nil)
        let showing = State(wrappedValue: true)
        var performed = 0
        let host = AppKitRuntime.running {
            VStack {
                if showing.wrappedValue {
                    ZStack {
                        Surface().dragValue(17, in: area).id("source")
                            .area(.absolute(Rect(x: 10, y: 10, width: 40, height: 40)))
                    }
                    .onLocalDrop(in: area, proposing: { _ in 2 }, preview: preview.projectedValue) { _ in performed += 1 }
                    .width(160).height(90).id("area")
                }
            }
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let surface = try XCTUnwrap(host.viewForTesting(id: .named("area")) as? AppKitZStackView)
        surface.frame.size = NSSize(width: 160, height: 90)
        surface.layoutSubtreeIfNeeded()
        // The test holds what AppKit's drag session holds - the drag source - and not the element it came from.
        let (native, start) = try { () throws -> (AppKitDragSource, NSPoint) in
            let source = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("source"))?.native as? AppKitElement)
            let view = try XCTUnwrap(source.view)
            return (try XCTUnwrap(source.dragSource), view.convert(NSPoint(x: 5, y: 5), to: nil))
        }()
        let destination = surface.convert(NSPoint(x: 90, y: 30), to: nil)
        native.partBegan(at: start)
        native.partMoved(to: destination)
        host.runtime.pump.turn()
        XCTAssertEqual(preview.wrappedValue, 2, "the surface proposes")

        showing.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertNil(host.runtime.tree.root?.first(id: .named("area")), "the surface is taken away")
        XCTAssertNil(preview.wrappedValue, "a surface taken away proposes nothing")

        native.partEnded(at: destination, phase: .ended)
        host.runtime.pump.turn()
        XCTAssertEqual(performed, 0, "nothing is performed")
    }

    /// A part let go counts as let go only over its own surface: with its window in front there and the surface the
    /// nearest under the point - not over another window covering it, nor beside the surface.
    func testAPartIsLetGoOnlyOverItsOwnSurface() throws {
        let area = LocalDrag<Int>()
        let host = AppKitRuntime.running {
            VStack {
                ZStack {
                    Surface().dragValue(17, in: area).id("source")
                        .area(.absolute(Rect(x: 10, y: 10, width: 40, height: 40)))
                }
                .onLocalDropUpdated(in: area) { _ in }
                .width(160).height(90).id("area")
                Text("Beside").height(40)
            }
        }
        defer {
            host.finish()
            AppKitDragSource.windowInFront = { NSWindow.windowNumber(at: $0, belowWindowWithWindowNumber: 0) }
        }
        host.runtime.pump.turn()
        let surface = try XCTUnwrap(host.viewForTesting(id: .named("area")) as? AppKitZStackView)
        let window = try XCTUnwrap(surface.window)
        window.contentView?.layoutSubtreeIfNeeded()
        let source = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("source"))?.native as? AppKitElement)
        let native = try XCTUnwrap(source.dragSource)
        let over = window.convertPoint(toScreen: surface.convert(NSPoint(x: 120, y: 60), to: nil))
        let beside = window.convertPoint(toScreen: surface.convert(NSPoint(x: 80, y: 120), to: nil))

        AppKitDragSource.windowInFront = { _ in window.windowNumber }
        XCTAssertTrue(native.isOverItsSurface(over, in: window), "over its surface")
        XCTAssertFalse(native.isOverItsSurface(beside, in: window), "beside the surface")
        AppKitDragSource.windowInFront = { _ in window.windowNumber + 1 }
        XCTAssertFalse(native.isOverItsSurface(over, in: window), "another window in front there")
    }

    /// A DRAG TURNED ON OR GIVEN OTHER WORDS BY A STATE IS THE ONE THE USER DRAGS.
    func testBoundDragOffersReachTheNativeSources() throws {
        let area = LocalDrag<Int>()
        let enabled = State(wrappedValue: false)
        let words = State(wrappedValue: "Before")

        let host = AppKitRuntime.running(reducesMotion: true) {
            ZStack {
                Rectangle().width(40).height(40)
                    .dragValue(7, in: area)
                    .isDraggable(enabled.projectedValue)
                    .id("card")
                Text("Copy")
                    .dragText(words.projectedValue)
                    .id("copy")
            }
            .onLocalDropUpdated(in: area) { _ in }
        }
        defer { host.finish() }
        host.runtime.pump.turn()

        let root = try XCTUnwrap(host.runtime.tree.root)
        let card = try XCTUnwrap(
            root.first(id: .named("card"))?.native as? AppKitElement)
        let copy = try XCTUnwrap(
            root.first(id: .named("copy"))?.native as? AppKitElement)

        XCTAssertNil(card.dragSource)
        XCTAssertEqual(copy.dragSource?.words, "Before")

        enabled.wrappedValue = true
        words.wrappedValue = "After"
        host.runtime.displayCycle.frame(now: host.runtime.clock.now())

        XCTAssertTrue(card.element.carriesLocalValue)
        XCTAssertEqual(copy.element.dragAndDropOffer.words, "After")
        XCTAssertEqual(card.dragSource?.carriesPart, true,
                       "Reorder installed no native drag")
        XCTAssertEqual(copy.dragSource?.words, "After",
                       "the drag still offers the old words")

        enabled.wrappedValue = false
        host.runtime.displayCycle.frame(now: host.runtime.clock.now())
        XCTAssertNil(card.dragSource)
    }

    /// A CARD CAN BE DRAGGED WHILE A SURFACE AROUND IT TAKES IT, though nothing is said of the card.
    func testChangingTheReceiverRefreshesAnUnchangedSource() throws {
        let area = LocalDrag<Int>()
        let other = LocalDrag<Int>()
        let accepts = State(wrappedValue: false)

        let host = AppKitRuntime.running(reducesMotion: true) {
            ZStack {
                VStack {
                    Rectangle().width(40).height(40)
                        .dragValue(7, in: area).id("card")
                }
            }
            .onLocalDropUpdated(
                in: accepts.wrappedValue ? area : other
            ) { _ in }
        }
        defer { host.finish() }
        host.runtime.pump.turn()

        let card = try XCTUnwrap(
            host.runtime.tree.root?.first(id: .named("card")))
        let native = try XCTUnwrap(card.native as? AppKitElement)
        XCTAssertNil(native.dragSource)

        for taking in [true, false, true] {
            accepts.wrappedValue = taking
            host.runtime.pump.turn()
            XCTAssertIdentical(
                host.runtime.tree.root?.first(id: .named("card")), card)
            XCTAssertEqual(card.carriesLocalValue, taking)
            XCTAssertEqual(native.dragSource?.carriesPart == true, taking,
                           "the receiver changed without its source")
        }
    }

    /// A KEPT CARD CAN BE DRAGGED WHERE A SURFACE TAKES IT and nowhere else, as it goes from one parent to another.
    func testAKeptCardGoingIntoASurfaceCanBeDragged() throws {
        let area = LocalDrag<Int>()
        let taken = State(wrappedValue: false)
        func card() -> some View {
            VStack { Rectangle().width(40).height(40).dragValue(7, in: area).id("face") }.id("card")
        }
        let host = AppKitRuntime.running(reducesMotion: true) {
            VStack {
                VStack { if !taken.wrappedValue { card() } }
                ZStack { if taken.wrappedValue { card() } }.onLocalDropUpdated(in: area) { _ in }
            }
            .identityScope(keeping: ["card"])
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let face = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("face")))
        let native = try XCTUnwrap(face.native as? AppKitElement)
        for next in [true, false, true] {
            taken.wrappedValue = next
            host.runtime.pump.turn()
            XCTAssertIdentical(host.runtime.tree.root?.first(id: .named("face")), face)
            XCTAssertEqual(native.dragSource?.carriesPart == true, next, "a surface around it: \(next)")
        }
    }

    /// A CARD DRAWN ASIDE FROM WHERE IT IS LAID OUT IS LIFTED UNDER THE POINTER, moved by itself or by what holds it.
    func testACardDrawnAsideIsLiftedUnderThePointer() throws {
        for byItsHolder in [false, true] {
            let area = LocalDrag<Int>()
            var heard: [Point] = []
            let host = AppKitRuntime.running(reducesMotion: true) {
                ZStack {
                    VStack { Rectangle().width(40).height(40).translationX(byItsHolder ? 0 : 80).dragValue(7, in: area).id("card") }
                        .translationX(byItsHolder ? 80 : 0)
                        .area(.absolute(Rect(x: 0, y: 0, width: 40, height: 40)))
                }
                .width(200).height(80).layoutDirection(.leftToRight)
                .onLocalDropUpdated(in: area) { heard.append($0.at) }
                .id("board")
            }
            defer { host.finish() }
            host.runtime.pump.turn()
            let board = try XCTUnwrap(host.viewForTesting(id: .named("board")))
            board.window?.contentView?.layoutSubtreeIfNeeded()
            let card = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("card"))?.native as? AppKitElement)
            let drag = try XCTUnwrap(card.dragSource)
            let inWindow = { (x: Double) in board.convert(NSPoint(x: x, y: board.isFlipped ? 10 : board.bounds.height - 10), to: nil) }
            drag.partBegan(at: inWindow(90))
            drag.partMoved(to: inWindow(150))
            XCTAssertEqual(heard.map(\.x), [90, 150], "moved by its holder: \(byItsHolder)")
        }
    }

    /// A SURFACE DRAWN ASIDE SAYS WHERE THE POINTER IS OVER IT AS IT IS DRAWN, moved by itself or by what holds it.
    func testASurfaceDrawnAsideIsReadWhereItIsDrawn() throws {
        for byItsHolder in [false, true] {
            let area = LocalDrag<Int>()
            var heard: [Point] = []
            let host = AppKitRuntime.running(reducesMotion: true) {
                VStack {
                    ZStack {
                        Rectangle().width(40).height(40).area(.absolute(Rect(x: 0, y: 0, width: 40, height: 40)))
                            .dragValue(7, in: area).id("card")
                    }
                    .width(200).height(80).layoutDirection(.leftToRight)
                    .onLocalDropUpdated(in: area) { heard.append($0.at) }
                    .translationX(byItsHolder ? 0 : 80)
                    .id("board")
                }
                .translationX(byItsHolder ? 80 : 0)
            }
            defer { host.finish() }
            host.runtime.pump.turn()
            let board = try XCTUnwrap(host.viewForTesting(id: .named("board")))
            board.window?.contentView?.layoutSubtreeIfNeeded()
            let card = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("card"))?.native as? AppKitElement)
            let drag = try XCTUnwrap(card.dragSource)
            // By the frames, the board as drawn stands 80 further.
            let inWindow = { (x: Double) in board.convert(NSPoint(x: x + 80, y: board.isFlipped ? 10 : board.bounds.height - 10), to: nil) }
            drag.partBegan(at: inWindow(10))
            drag.partMoved(to: inWindow(70))
            XCTAssertEqual(heard.map(\.x), [10, 70], "moved by its holder: \(byItsHolder)")
        }
    }

    /// A CARD WHOSE PAGE IS COVERED AS IT IS DRAGGED ENDS ITS DRAG, let go anywhere: its surface keeps no preview.
    func testACoveredCardEndsItsDrag() throws {
        let area = LocalDrag<Int>()
        let path = State<[Int]>(wrappedValue: [])
        var (phases, ends): ([GesturePhase], Int) = ([], 0)
        let host = AppKitRuntime.running(reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                ZStack { Rectangle().width(40).height(40).dragValue(7, in: area).onDragEnded { ends += 1 }.id("card") }
                    .onLocalDropUpdated(in: area) { phases.append($0.phase) }
            } destination: { _ in
                Text("Folder")
            }
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let card = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("card"))?.native as? AppKitElement)
        let (drag, view) = (try XCTUnwrap(card.dragSource), try XCTUnwrap(card.view))
        view.window?.contentView?.layoutSubtreeIfNeeded()
        drag.partBegan(at: view.convert(NSPoint(x: 5, y: 5), to: nil))
        XCTAssertEqual(phases, [.began])
        path.wrappedValue = [1]
        host.runtime.pump.turn()
        XCTAssertNil(view.window, "the covered page stands in the window still")
        drag.sessionEnded(at: .zero, operation: [])
        XCTAssertEqual(phases, [.began, .cancelled], "the surface keeps a preview nobody ends")
        XCTAssertEqual(ends, 1)
    }
}
#endif
