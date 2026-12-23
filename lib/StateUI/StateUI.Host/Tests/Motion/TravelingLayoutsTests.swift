// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A layout's children traveling to their places: what a patch said travels, what the room gave arrives, and a
/// child on its way bends, keeps its way, or stops as it leaves.
@MainActor
final class TravelingLayoutsTests: XCTestCase {
    func testDirectAdjustmentTakesTheSeatEvenWhenItHasTheSameMovingDestination() {
        let layout = HandWoundLayout()
        let view = Placed()
        layout.arrange([(view, 2, Self.row(0))])
        layout.arrange([(view, 2, Self.row(1))], bodies: [2: .followsLayout()])
        layout.frame(at: 50)
        XCTAssertNotEqual(view.placedFrame, Self.row(1))
        layout.arrange([(view, 2, Self.row(1))], bodies: [2: .followsLayout()], underHand: true)
        XCTAssertEqual(view.placedFrame, Self.row(1))
        XCTAssertNil(layout.animator.animation(for: .placed(2)))
        layout.arrange([(view, 2, Self.row(2))], bodies: [2: .followsLayout()], underHand: true)
        XCTAssertEqual(view.placedFrame, Self.row(2))
        layout.arrange([(view, 2, Self.row(0))])
        XCTAssertNotNil(layout.animator.animation(for: .placed(2)), "a later structural change uses its law again")
    }
    /// An inset along the top of `content`, as `.safeAreaInset(edge: .top)` makes one: the content first, its layer after.
    private static func panel(under: Bool) -> HostPatch {
        var content = HostPatch(id: .named("content"), type: .grid)
        if under { content.properties = [.ignoresSafeArea: SafeAreaEdges.top.memberValue] }
        content.children = .arranged([HostPatch(id: .named("row"), type: .text)])
        var layer = HostPatch(id: .named("layer"), type: .zStack)
        layer.children = .arranged([HostPatch(id: .named("bar"), type: .text)])
        var panel = HostPatch(id: .named("panel"), type: .safeAreaInset)
        panel.wrapsContent = true
        panel.properties = [SafeAreaInsetContract.edge.token: SafeAreaEdge.top.memberValue]
        panel.children = .arranged([content, layer])
        return panel
    }

    /// The panel's arrangement of its content and the content's of its row, under a header `top` deep.
    @MainActor
    private final class Arranged {
        let outer = TravelingPlaces(), inner = TravelingPlaces()
        let contentView = Placed(), rowView = Placed()
        let content: UInt64, row: UInt64, inset: MountedElement

        init(_ runtime: HostRuntime) throws {
            (outer.travelingLayouts, inner.travelingLayouts) = (runtime.travelingLayouts, runtime.travelingLayouts)
            let root = try XCTUnwrap(runtime.tree.root)
            inset = root
            content = try XCTUnwrap(root.first(id: .named("content"))).mount
            row = try XCTUnwrap(root.first(id: .named("row"))).mount
        }

        func arrange(top: Double) {
            if let chain = inset.insetChainPlaces(
                in: Rect(x: 0, y: 0, width: 240, height: 160), space: nil,
                measure: { _, width, height in Size(width: width ?? 240, height: height ?? 35) }) {
                inset.placesChildren(by: chain)
            }
            let room = Rect(x: 0, y: top, width: 240, height: 160 - top)
            outer.begin(width: 240, height: 160)
            outer.place(contentView, mount: content, at: room, values: LayoutValues(), natural: { _ in .zero }, enter: nil)
            inner.begin(width: 240, height: room.height)
            inner.place(rowView, mount: row, at: Rect(x: 0, y: 0, width: 240, height: room.height),
                        values: LayoutValues(), natural: { _ in .zero }, enter: nil)
        }

        func patched() {
            outer.patchArrived()
            inner.patchArrived()
        }
    }

    private static func runtime() -> HostRuntime {
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.travelingLayouts.applicationLaw = .eased(.milliseconds(200), curve: .linear)
        return runtime
    }

    /// A view an inset stands over, turning where it stands against the safe area, takes its place, and its
    /// children theirs, at once - as the depth its scroller keeps clear of the inset turns at once - though another
    /// patch comes before its toolkit lays out; once laid out, a later patch travels again.
    func testAPlaceTheSafeAreaTurnedArrives() throws {
        let runtime = Self.runtime()
        runtime.tree.apply(Self.panel(under: false), complete: true)
        let arranged = try Arranged(runtime)
        arranged.arrange(top: 35)

        runtime.tree.apply(Self.panel(under: true), complete: true)
        runtime.tree.apply(Self.panel(under: true), complete: true)
        arranged.patched()
        arranged.arrange(top: 0)
        XCTAssertEqual(arranged.contentView.placedFrame, Rect(x: 0, y: 0, width: 240, height: 160), "its place at once")
        XCTAssertEqual(arranged.rowView.placedFrame, Rect(x: 0, y: 0, width: 240, height: 160), "its child's at once")

        runtime.frames.reportLaidOut()
        arranged.patched()
        arranged.arrange(top: 35)
        XCTAssertEqual(arranged.contentView.placedFrame.y, 0, "a later patch travels from where it stands")
    }

    /// A turn waits for the arrangement that places its view, though the toolkit reports a pass that placed it not -
    /// an iPad's split lays its panes out a pass after the page reports.
    func testATurnWaitsForTheArrangementThatPlacesIt() throws {
        let runtime = Self.runtime()
        runtime.tree.apply(Self.panel(under: false), complete: true)
        let arranged = try Arranged(runtime)
        arranged.arrange(top: 35)
        runtime.tree.apply(Self.panel(under: true), complete: true)
        runtime.frames.reportLaidOut()

        arranged.patched()
        arranged.arrange(top: 0)
        XCTAssertEqual(arranged.contentView.placedFrame.y, 0, "its place at once")
        XCTAssertEqual(arranged.rowView.placedFrame.height, 160, "its child's at once")
    }

    /// A view turning an edge its header does not stand on - the bottom under a header at the top - stands as it stood,
    /// marked for nothing: a later patch moving it travels.
    func testATurnOfAnotherEdgeMarksNothing() throws {
        let runtime = Self.runtime()
        func panel(bottom: Bool) -> HostPatch {
            var patch = Self.panel(under: false)
            if bottom, case .arranged(var children) = patch.children {
                children[0].properties = [.ignoresSafeArea: SafeAreaEdges.bottom.memberValue]
                patch.children = .arranged(children)
            }
            return patch
        }
        runtime.tree.apply(panel(bottom: false), complete: true)
        let arranged = try Arranged(runtime)
        arranged.arrange(top: 35)
        runtime.tree.apply(panel(bottom: true), complete: true)
        runtime.tree.apply(panel(bottom: false), complete: true)
        arranged.patched()
        arranged.arrange(top: 0)
        XCTAssertEqual(arranged.contentView.placedFrame.y, 35, "a move after it travels: the bottom marked nothing")
    }

    /// A view no local header stands over turns where it stands against the safe area as any change moves it: its
    /// place travels.
    func testAPlaceTurnedWithNoHeaderTravels() throws {
        let runtime = Self.runtime()
        func page(under: Bool) -> HostPatch {
            var content = HostPatch(id: .named("content"), type: .grid)
            if under { content.properties = [.ignoresSafeArea: SafeAreaEdges.top.memberValue] }
            content.children = .arranged([HostPatch(id: .named("row"), type: .text)])
            var holder = HostPatch(id: .named("holder"), type: .grid)
            holder.children = .arranged([content])
            return holder
        }
        runtime.tree.apply(page(under: false), complete: true)
        let arranged = try Arranged(runtime)
        arranged.arrange(top: 35)
        runtime.tree.apply(page(under: true), complete: true)
        arranged.patched()
        arranged.arrange(top: 0)
        XCTAssertEqual(arranged.contentView.placedFrame.y, 35, "no header's depth turns with it")
    }

    /// A child a patch moves starts from where it stood, travels on the layout's law, and lands exactly on its new
    /// place; the first arrangement is an arrival.
    func testAChildAPatchMovesTravelsToItsNewPlace() {
        let layout = HandWoundLayout()
        let moved = Placed()
        layout.arrange([(moved, 2, Self.row(1))])
        XCTAssertEqual(moved.placedFrame, Self.row(1), "the first arrangement is an arrival")

        layout.arrange([(moved, 2, Self.row(0))])
        XCTAssertEqual(moved.placedFrame, Self.row(1), "a child starts from where it stood")

        layout.frame(at: 100)
        XCTAssertEqual(moved.placedFrame.y, 20, accuracy: 1e-9, "halfway through a linear 200 ms animation")

        layout.frame(at: 200)
        XCTAssertEqual(moved.placedFrame, Self.row(0), "and it lands exactly")
        XCTAssertFalse(layout.animator.isMoving)
    }

    /// A child whose place travels is told where it is bound as it sets out - a layout lays its children out at that
    /// size, never at the widths it passes through - and bound nowhere once it lands or merely arrives.
    func testATravelingChildIsToldWhereItIsBound() {
        let layout = HandWoundLayout()
        let words = Placed()
        let narrow = Rect(x: 0, y: 0, width: 94, height: 21)
        let wide = Rect(x: 0, y: 0, width: 100, height: 21)
        layout.arrange([(words, 2, narrow)], measured: [2])
        XCTAssertNil(words.bound, "an arrival is bound nowhere")

        layout.arrange([(words, 2, wide)], measured: [2])
        XCTAssertEqual(words.placedFrame.width, 94, "its width travels")
        XCTAssertEqual(words.bound, wide)

        layout.frame(at: 100)
        XCTAssertEqual(words.bound, wide, "the whole way")

        layout.frame(at: 200)
        XCTAssertEqual(words.placedFrame, wide)
        XCTAssertNil(words.bound, "and nowhere once it stands")
    }

    /// A child its layout hides stops where it stood and takes the place it is shown at next at once - no flight from
    /// where it was last seen - and travels again once it is seen.
    func testAHiddenChildTakesItsNextPlaceAtOnce() {
        let layout = HandWoundLayout()
        let view = Placed()
        layout.arrange([(view, 2, Self.row(0))])
        layout.arrange([(view, 2, Self.row(2))])
        layout.frame(at: 100)
        XCTAssertNotNil(layout.animator.animation(for: .placed(2)))

        layout.places.hide(mount: 2)
        XCTAssertNil(layout.animator.animation(for: .placed(2)), "nothing travels out of sight")
        layout.arrange([(view, 2, Self.row(1))])
        XCTAssertEqual(view.placedFrame, Self.row(1), "shown again, it stands at its new place")
        XCTAssertNil(layout.animator.animation(for: .placed(2)))
        XCTAssertEqual(layout.entries[2], [.appearing], "a child shown again enters no more")

        layout.arrange([(view, 2, Self.row(0))])
        XCTAssertNotNil(layout.animator.animation(for: .placed(2)), "seen, it travels again")
    }

    /// A child laying out words it cannot stand in a frame - a button's beside its picture - travels as one laying
    /// out none: its box its own size the whole way, never widened for its words, measured not and told no frame.
    func testWordsAChildCannotFrameTravelAsNone() {
        let layout = HandWoundLayout()
        let button = Placed()
        let words: [UInt64: Size] = [1: Size(width: 300, height: 28)]
        layout.arrange([(button, 1, Rect(x: 0, y: 0, width: 100, height: 28))], measured: [1], words: words, boxed: [1])
        layout.arrange([(button, 1, Rect(x: 0, y: 0, width: 200, height: 28))], measured: [1], words: words, boxed: [1])

        layout.frame(at: 100)
        XCTAssertEqual(button.placedFrame.width, 150, accuracy: 1e-9, "its box halfway, never as wide as its words")
        XCTAssertNil(button.wordsFrame, "told no frame")
        XCTAssertEqual(layout.measuredAt[1]?.count ?? 0, 0, "its words measured not")

        layout.frame(at: 200)
        XCTAssertEqual(button.placedFrame, Rect(x: 0, y: 0, width: 200, height: 28), "and lands exactly")
    }

    /// WORDS ON THE WAY: a child laying out words whose box travels has them laid out once, at the size they take
    /// where the box is bound, standing in the box as it stands by their anchor - the box travels its own size, never
    /// widened for them - and stands with no words' frame once it lands.
    func testWordsAreLaidOutOnceWhereTheirBoxIsBound() {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let centered = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 100, height: 21), 2: Size(width: 100, height: 21)]
        let anchors: [UInt64: WordsOnTheWay.Anchor] = [2: .middle]
        func arrange(_ width: Double) {
            layout.arrange([
                (caption, 1, Rect(x: 0, y: 0, width: width, height: 21)),
                (centered, 2, Rect(x: 0, y: 40, width: width, height: 21)),
            ], measured: [1, 2], words: words, anchors: anchors)
        }
        arrange(60)
        XCTAssertNil(caption.wordsFrame, "an arrival stands its words as it stands")

        arrange(100)
        XCTAssertEqual(caption.placedFrame.width, 60, "the box starts where it stood, not widened for its words")
        XCTAssertEqual(caption.wordsFrame, Rect(x: 0, y: 0, width: 100, height: 21), "laid out where it is bound, at its start")
        XCTAssertEqual(centered.wordsFrame, Rect(x: -20, y: 0, width: 100, height: 21), "centered past both edges")
        XCTAssertEqual(layout.measuredAt[1]?.last, 100, "measured at the width it is bound for")

        layout.frame(at: 100)
        XCTAssertEqual(caption.placedFrame.width, 80, accuracy: 1e-9, "the box travels its own size")
        XCTAssertEqual(caption.wordsFrame.map { Size(width: $0.width, height: $0.height) }, Size(width: 100, height: 21), "the words keep the size they were laid out at")
        XCTAssertEqual(centered.wordsFrame?.x ?? .nan, -10, accuracy: 1e-9, "and follow the box's middle")

        layout.frame(at: 200)
        XCTAssertEqual(caption.placedFrame.width, 100)
        XCTAssertNil(caption.wordsFrame, "landed, it stands its words itself")
        XCTAssertNil(centered.wordsFrame)
    }

    /// A child laying out words never stands them itself in a box narrower than they need where it is bound - one
    /// digit for another moving its box less than half a point, or a spring overshooting a narrower one: a toolkit
    /// would break them onto a line the box cuts.
    func testWordsNeverStandUnframedInABoxNarrowerThanTheyNeed() {
        for (from, to) in [(100.0, 100.3), (100.3, 100.0), (100.0, 100.6), (100.6, 100.0), (100.0, 160.0)] {
            let layout = HandWoundLayout(layoutMotion: HostLayoutMotion(
                law: .spring(response: .milliseconds(300), damping: 0.5), lanes: .all))
            let caption = Placed(takingWordsFrame: true)
            for width in [from, to] {
                layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: width, height: 21))],
                               measured: [1], words: [1: Size(width: width, height: 21)])
            }
            for time in stride(from: 0.0, through: 1500, by: 16) {
                if time > 0 { layout.frame(at: time) }
                guard caption.wordsFrame != nil || caption.placedFrame.width >= to - 1e-9 else {
                    XCTFail("\(from) -> \(to) at \(time) ms: words \(to) wide stand alone in a box \(caption.placedFrame.width) wide")
                    break
                }
            }
            XCTAssertEqual(caption.placedFrame.width, to, accuracy: 1e-9, "\(from) -> \(to) lands")
        }
    }

    /// A TEXT DRAWING NO BOX STANDS ITS WORDS WHOLE ON THE WAY: its box travels as any, and the view stands at the
    /// frame its words are laid out in - by their anchor in the box - so nothing cuts them; a box that is drawn - a
    /// button's, a text's ground - still cuts its words.
    func testATextDrawingNoBoxStandsItsWordsWholeOnTheWay() {
        let layout = HandWoundLayout()
        let (start, middle, cut) = (Placed(takingWordsFrame: true), Placed(takingWordsFrame: true), Placed(takingWordsFrame: true))
        let anchors: [UInt64: WordsOnTheWay.Anchor] = [2: .middle]
        func arrange(_ width: Double) {
            layout.arrange([
                (start, 1, Rect(x: 10, y: 0, width: width, height: 21)),
                (middle, 2, Rect(x: 10, y: 40, width: width, height: 21)),
                (cut, 3, Rect(x: 10, y: 80, width: width, height: 21)),
            ], measured: [1, 2, 3], words: [1: Size(width: width, height: 21), 2: Size(width: width, height: 21),
                                             3: Size(width: width, height: 21)], uncut: [1, 2], anchors: anchors)
        }
        arrange(60)
        arrange(100)
        XCTAssertEqual(start.placedFrame, Rect(x: 10, y: 0, width: 100, height: 21), "at its words' frame, from the start")
        XCTAssertEqual(middle.placedFrame, Rect(x: -10, y: 40, width: 100, height: 21), "centered on its box")
        XCTAssertNil(start.wordsFrame, "nothing to cut")
        XCTAssertEqual(cut.placedFrame.width, 60, "a drawn box travels its own size")
        XCTAssertEqual(cut.wordsFrame, Rect(x: 0, y: 0, width: 100, height: 21), "and cuts its words")
        XCTAssertEqual(layout.travelingLayouts.travel(of: 1)?.standing.width, 60, "its box is still on its way")

        layout.frame(at: 100)
        XCTAssertEqual(middle.placedFrame.x, 0, accuracy: 1e-9, "following its box's middle")
        XCTAssertEqual(middle.placedFrame.width, 100, "whole")
        XCTAssertEqual(cut.placedFrame.width, 80, accuracy: 1e-9)

        layout.frame(at: 200)
        XCTAssertEqual(start.placedFrame, Rect(x: 10, y: 0, width: 100, height: 21), "landed")
        XCTAssertEqual(middle.placedFrame, Rect(x: 10, y: 40, width: 100, height: 21))
        XCTAssertNil(middle.wordsFrame)

        arrange(60)
        XCTAssertEqual(middle.placedFrame, Rect(x: 30, y: 40, width: 60, height: 21), "shrinking, its new words whole")
    }

    /// A child laying out words whose box only moves - its size and its words' anchor standing - stands them itself
    /// the whole way: they are measured not, and it is told of no frame.
    func testWordsOfABoxThatOnlyMovesStandAsTheyStand() {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 60, height: 21)]
        layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: 60, height: 21))], measured: [1], words: words)
        let measures = layout.measuredAt[1]?.count ?? 0

        layout.arrange([(caption, 1, Rect(x: 0, y: 40, width: 60, height: 21))], measured: [1], words: words)
        XCTAssertNil(caption.wordsFrame, "told of no frame as it sets out")
        layout.frame(at: 100)
        XCTAssertEqual(caption.placedFrame.y, 20, accuracy: 1e-9, "on its way")
        XCTAssertNil(caption.wordsFrame, "nor on the way")
        XCTAssertEqual(layout.measuredAt[1]?.count ?? 0, measures, "its words measured not")
    }

    /// Under a room traveling by itself - a page beside a sliding sidebar - every box follows the room live, and only a
    /// text's box is bound: measured between the box it stood in and the one it will rest in at the room's progress,
    /// never at the widths between, its words laid out in the resting box from the start and let go at rest.
    func testATextsBoxGrowsWithItsRoomItsWordsAtRest() {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 200, height: 21)]
        func arrange(_ width: Double, height: Double, room: Double) {
            layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: width, height: height))], width: room, patched: false,
                           measured: [1], words: words)
        }
        arrange(200, height: 21, room: 300)
        layout.travelingLayouts.bindWords([1: (from: Size(width: 200, height: 21), to: Size(width: 100, height: 42))])
        layout.travelingLayouts.roomProgress = 0.5

        let measured = layout.travelingLayouts.boundSize(of: 1, offered: 160)
        XCTAssertEqual(measured, Size(width: 150, height: 31.5), "its box between the two, at the room's progress")
        XCTAssertEqual(layout.travelingLayouts.boundSize(of: 1, offered: 140)?.width, 140, "no wider than offered")
        XCTAssertNil(layout.travelingLayouts.boundSize(of: 2, offered: 160), "any other box measured as it is")
        arrange(150, height: 31.5, room: 250)
        XCTAssertEqual(caption.placedFrame.width, 150, "its box where the room puts it")
        XCTAssertEqual(caption.wordsFrame, Rect(x: 0, y: 0, width: 100, height: 42), "its words in the box they rest in")

        layout.travelingLayouts.letWordsGo()
        XCTAssertNil(caption.wordsFrame, "let go, it stands its words itself at once")
        XCTAssertNil(layout.travelingLayouts.boundSize(of: 1, offered: 160))
    }

    /// A room turning back amid its travel turns its bound boxes back from where they stand: each grows again toward
    /// the box it stood in, its words laid out there - no box jumping as the room turns.
    func testABoundBoxTurnsBackFromWhereItStands() {
        let layout = HandWoundLayout()
        let layouts: TravelingLayouts = layout.travelingLayouts
        layouts.bindWords([1: (from: Size(width: 200, height: 21), to: Size(width: 100, height: 42))])
        layouts.roomProgress = 0.3
        let standing = layouts.boundSize(of: 1, offered: nil)

        layouts.turnBoundWords()

        XCTAssertEqual(layouts.roomProgress, 0.7, accuracy: 1e-9, "the progress the room has left")
        let turned = layouts.boundSize(of: 1, offered: nil)
        XCTAssertEqual(turned?.width ?? .nan, standing?.width ?? 0, accuracy: 1e-9, "its box where it stood")
        XCTAssertEqual(turned?.height ?? .nan, standing?.height ?? 0, accuracy: 1e-9)
        XCTAssertEqual(
            layouts.boundWordsFrame(of: 1, box: Size(width: 170, height: 27.3), anchor: .init(across: 0, down: 0)),
            Rect(x: 0, y: 0, width: 200, height: 21), "its words laid out in the box it set out from")
        layouts.roomProgress = 1
        XCTAssertEqual(layouts.boundSize(of: 1, offered: nil), Size(width: 200, height: 21), "back where it set out")
        XCTAssertNil(layouts.boundWordsFrame(of: 2, box: Size(width: 1, height: 1), anchor: .init(across: 0, down: 0)))
    }

    /// A bound text's box follows its room's progress, which nothing measured above it knows: each step of the
    /// progress, and the words let go, tell it and the layouts above it to measure again - a size made at one
    /// progress answers for no other.
    func testABoundTextMeasuresAgainAsItsRoomComesAndAsItsWordsGo() throws {
        OneTextApplication.register()
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false },
            makeNative: { $0.type == .text ? WordsNative() as any NativeElement : NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let root = try XCTUnwrap(runtime.tree.root)
        let text = try XCTUnwrap(root.first(id: .named("words")))
        let native = try XCTUnwrap(text.native as? WordsNative)
        let layouts = runtime.travelingLayouts
        layouts.bindWords(under: root) { native.placedFrame = Rect(x: 0, y: 0, width: 400, height: 13) }
        XCTAssertNotNil(layouts.boundSize(of: text.mount, offered: nil), "the text is bound")

        let bound = native.measuredAgain
        layouts.roomProgress = 0.5
        XCTAssertGreaterThan(native.measuredAgain, bound, "a step of the progress")
        let stepped = native.measuredAgain
        layouts.roomProgress = 0.5
        XCTAssertEqual(native.measuredAgain, stepped, "no step, nothing measured again")
        layouts.letWordsGo()
        XCTAssertGreaterThan(native.measuredAgain, stepped, "the words let go")
        let released = native.measuredAgain
        layouts.roomProgress = 1
        XCTAssertEqual(native.measuredAgain, released, "nothing bound, nothing measured again")
    }

    /// A box widening while its words' alignment changes keeps them in their frame the whole way: their anchor travels
    /// from the old to the new as the box grows, and nothing stands framed once they land.
    func testABoxWideningWhileItsWordsTurnToTheMiddleKeepsThemFramed() {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 60, height: 21)]
        layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: 100, height: 21))], measured: [1], words: words)
        layout.arrange(
            [(caption, 1, Rect(x: 0, y: 0, width: 200, height: 21))], measured: [1], words: words, anchors: [1: .middle])

        layout.frame(at: 50)
        XCTAssertEqual(caption.placedFrame.width, 125, accuracy: 1e-9, "the box a quarter of the way")
        let frame = caption.wordsFrame
        XCTAssertEqual(frame?.width ?? 0, 60, accuracy: 1e-9, "its words still framed")
        XCTAssertEqual(frame?.x ?? .nan, (125 - 60) * 0.125, accuracy: 1e-9, "their anchor an eighth of the way")

        layout.frame(at: 200)
        XCTAssertNil(caption.wordsFrame, "landed, it stands its words itself")
    }

    /// Words turning to the middle in a room that then moves by itself - a grid's columns, a padding, each traveling
    /// on its own - go on turning at their own pace while the box follows the room at once: placed again frame by
    /// frame with no law, the box takes each place, the words keep their frame, measured for each new box.
    func testWordsTurningGoOnAsTheRoomMovesByItself() {
        wordsTurnOn(patched: false)
    }

    /// And so they do beside a size moving by itself both ways, though a patch comes with each of its moves.
    func testWordsTurningGoOnBesideASizeMovingByItself() {
        wordsTurnOn(patched: true)
    }

    private func wordsTurnOn(patched: Bool) {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 60, height: 21)]
        func arrange(_ width: Double, patched: Bool) {
            layout.arrange(
                [(caption, 1, Rect(x: 0, y: 0, width: width, height: 21))], patched: patched, measured: [1],
                words: words, anchors: [1: .middle])
        }
        layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: 100, height: 21))], measured: [1], words: words)
        arrange(100, patched: true)
        for (time, width) in [(20.0, 110.0), (40, 120), (60, 130), (80, 140)] {
            layout.frame(at: time)
            if patched { layout.places.carry(Size(width: 10, height: 0), by: 9, in: 1) }
            arrange(width, patched: patched)
        }
        layout.frame(at: 100)

        XCTAssertEqual(caption.placedFrame.width, 140, "the box where the room puts it, at once")
        XCTAssertEqual(caption.wordsFrame?.width ?? 0, 60, accuracy: 1e-9, "its words still framed")
        XCTAssertEqual(caption.wordsFrame?.x ?? .nan, (140 - 60) * 0.25, accuracy: 1e-9, "their anchor at its own pace")
        XCTAssertEqual(layout.measuredAt[1], [100, 110, 120, 130, 140], "measured for each new box")
        XCTAssertEqual(layout.measuredFramed[1], [false, false, false, false, false], "out of their frame each time")

        layout.frame(at: 200)
        XCTAssertNil(caption.wordsFrame, "landed, it stands its words itself")
        XCTAssertEqual(caption.placedFrame.width, 140)
    }

    /// A box whose words' anchor stands still, met on its way by a room moving by itself, arrives whole - the box at
    /// its place, the words its own - as any child of a room that resizes.
    func testAFramedBoxMetByARoomMovingByItselfArrives() {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 60, height: 21)]
        layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: 100, height: 21))], measured: [1], words: words)
        layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: 200, height: 21))], measured: [1], words: words)
        layout.frame(at: 50)
        XCTAssertNotNil(caption.wordsFrame, "on its way, framed")

        layout.arrange(
            [(caption, 1, Rect(x: 0, y: 0, width: 220, height: 21))], patched: false, measured: [1], words: words)

        XCTAssertEqual(caption.placedFrame.width, 220, "at its place at once")
        XCTAssertNil(caption.wordsFrame, "its words its own")
    }

    /// A patch saying no motion amid the words' turn ends it: the box and the words stand where it says at once.
    func testAPatchSayingNoMotionEndsTheTurn() {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 60, height: 21)]
        layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: 100, height: 21))], measured: [1], words: words)
        layout.arrange(
            [(caption, 1, Rect(x: 0, y: 0, width: 100, height: 21))], measured: [1], words: words, anchors: [1: .middle])
        layout.frame(at: 50)
        XCTAssertNotNil(caption.wordsFrame, "turning, framed")

        layout.places.layoutMotion = HostLayoutMotion(law: .none, lanes: .all)
        layout.places.carry(Size(width: 40, height: 0), by: 9, in: 1)
        layout.arrange(
            [(caption, 1, Rect(x: 0, y: 0, width: 140, height: 21))], measured: [1], words: words, anchors: [1: .middle])

        XCTAssertEqual(caption.placedFrame.width, 140, "at its place at once")
        XCTAssertNil(caption.wordsFrame, "its words its own")
    }

    /// An alignment changed under the layout's law moves the words from their old anchor to the new one - the box
    /// standing still - and nothing stands framed once they arrive.
    func testAnAlignmentChangedMovesTheWordsWithTheBoxStill() {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 60, height: 21)]
        let box = Rect(x: 0, y: 0, width: 100, height: 21)
        layout.arrange([(caption, 1, box)], measured: [1], words: words)
        layout.arrange([(caption, 1, box)], measured: [1], words: words, anchors: [1: .middle])
        XCTAssertEqual(caption.wordsFrame, Rect(x: 0, y: 0, width: 60, height: 21), "from their start")

        layout.frame(at: 100)
        XCTAssertEqual(caption.wordsFrame?.x ?? .nan, 10, accuracy: 1e-9, "halfway to the middle")
        XCTAssertEqual(caption.placedFrame, box, "the box still")

        layout.frame(at: 200)
        XCTAssertNil(caption.wordsFrame, "arrived in the middle, it stands its words itself")
    }

    /// A box sent elsewhere on its way has its words measured once for each place it is bound for; and every end -
    /// an arrival, a hide, a leave - takes the words' frame away.
    func testEachDestinationMeasuresTheWordsOnceAndEveryEndLetsThemGo() {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 100, height: 21)]
        func arrange(_ width: Double, patched: Bool = true) {
            layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: width, height: 21))], patched: patched, measured: [1], words: words)
        }
        arrange(60)
        arrange(100)
        layout.frame(at: 50)
        arrange(100)
        XCTAssertEqual(layout.measuredAt[1], [100], "bound the same way, measured once")
        arrange(140)
        XCTAssertEqual(layout.measuredAt[1], [100, 140], "bound anew, measured anew")
        XCTAssertEqual(layout.measuredFramed[1], [false, false], "bent on its way, its words measured out of their frame")

        arrange(90, patched: false)
        XCTAssertNil(caption.wordsFrame, "what the room gives arrives - unframed")
        arrange(140)
        XCTAssertNotNil(caption.wordsFrame)
        layout.places.hide(mount: 1)
        XCTAssertNil(caption.wordsFrame, "hidden, unframed")
        arrange(60)
        arrange(100)
        XCTAssertNotNil(caption.wordsFrame)
        layout.travelingLayouts.remove(mount: 1)
        XCTAssertNil(caption.wordsFrame, "left, unframed")
    }

    /// A child is handed its words' frame with each place of its box on the way - the frame's reach follows the box -
    /// and nil only over a frame: one standing still, entering, arriving or placed again is told nothing.
    func testAChildStandingStillIsToldOfNoWordsFrame() {
        let layout = HandWoundLayout()
        let caption = Placed(takingWordsFrame: true)
        let words: [UInt64: Size] = [1: Size(width: 100, height: 21)]
        func arrange(_ width: Double, patched: Bool = true) {
            layout.arrange([(caption, 1, Rect(x: 0, y: 0, width: width, height: 21))], patched: patched, measured: [1], words: words)
        }
        arrange(60)
        arrange(60)
        arrange(90, patched: false)
        arrange(100)
        XCTAssertNotNil(caption.wordsFrame, "on its way")
        layout.frame(at: 100)
        layout.frame(at: 200)
        XCTAssertNil(caption.wordsFrame, "landed")
        arrange(100)
        layout.places.hide(mount: 1)
        layout.travelingLayouts.remove(mount: 1)
        XCTAssertEqual(caption.idleFramings, 0)
    }

    /// A child that joins a standing layout is at its place at once and enters under the layout's law; the
    /// children of a first arrangement appear with it. A child enters once: placed again, it is told nothing.
    func testAChildThatJoinsAStandingLayoutEntersUnderItsLaw() {
        let layout = HandWoundLayout()
        let first = Placed()
        layout.arrange([(first, 1, Self.row(0))])
        XCTAssertEqual(layout.entries, [1: [.appearing]], "a first arrangement joins nothing")

        let joined = Placed()
        layout.arrange([(first, 1, Self.row(0)), (joined, 2, Self.row(1))])

        XCTAssertEqual(joined.placedFrame, Self.row(1))
        XCTAssertEqual(layout.entries[2], [.joining(under: .eased(.milliseconds(200), curve: .linear))])
        XCTAssertFalse(layout.animator.isMoving, "nothing travels to where it already is")

        layout.arrange([(first, 1, Self.row(0)), (joined, 2, Self.row(1))])
        XCTAssertEqual(layout.entries, [1: [.appearing], 2: [.joining(under: .eased(.milliseconds(200), curve: .linear))]])
    }

    /// A room that moves with no patch joins nothing: a child given its first place then appears with it.
    func testAChildPlacedFirstWithNoPatchAppears() {
        let layout = HandWoundLayout()
        layout.arrange([(Placed(), 1, Self.row(0))])

        layout.arrange([(Placed(), 1, Self.row(0)), (Placed(), 2, Self.row(1))], patched: false)

        XCTAssertEqual(layout.entries[2], [.appearing])
    }

    /// Where the user asks for less movement, every child arrives, and one that joins joins under no law.
    func testWithLessMotionEveryChildArrives() {
        let layout = HandWoundLayout()
        layout.reducesMotion = true
        let moved = Placed()
        layout.arrange([(moved, 1, Self.row(1))])

        layout.arrange([(moved, 1, Self.row(0)), (Placed(), 2, Self.row(1))])

        XCTAssertEqual(moved.placedFrame, Self.row(0))
        XCTAssertEqual(layout.entries[2], [.joining(under: .none)])
        XCTAssertFalse(layout.animator.isMoving)
    }

    /// A room that resizes holds nothing different: its children follow it exactly, with or without a patch,
    /// because a child that glides after the user's own hand is late on every frame.
    func testARoomThatResizesPlacesItsChildrenAtOnce() {
        let layout = HandWoundLayout()
        let moved = Placed()
        layout.arrange([(moved, 1, Self.row(0, x: 150))], width: 200)

        layout.arrange([(moved, 1, Self.row(0, x: 350))], width: 400, patched: false)
        XCTAssertEqual(moved.placedFrame, Self.row(0, x: 350), "the child follows the room exactly")

        layout.arrange([(moved, 1, Self.row(0, x: 150))], width: 200)
        XCTAssertEqual(moved.placedFrame, Self.row(0, x: 150), "its width is its parent's to say, patch or not")
        XCTAssertFalse(layout.animator.isMoving, "a resize starts no animation")
    }

    /// A size a child states for itself arrives at once - it is either still or moving on its own - while the
    /// place it changes still travels.
    func testAStatedSizeArrivesWhileThePlaceItMovesTravels() {
        let layout = HandWoundLayout()
        let grown = Placed()
        let below = Placed()
        layout.arrange([(grown, 1, Self.row(0)), (below, 2, Self.row(1))])

        layout.arrange([
            (grown, 1, Self.row(0, height: 80)),
            (below, 2, Rect(x: 0, y: 80, width: 100, height: 60)),
        ], heights: [1: 80, 2: 60])

        XCTAssertEqual(grown.placedFrame, Self.row(0, height: 80), "the stated height arrives")
        XCTAssertEqual(below.placedFrame, Rect(x: 0, y: 40, width: 100, height: 60), "the child below sets out")

        layout.frame(at: 100)
        XCTAssertEqual(below.placedFrame.y, 60, accuracy: 1e-9, "and travels to its new place")
        XCTAssertEqual(below.placedFrame.height, 60, "at the height it states")
    }

    /// A layout told to move nothing places its children at once, and a child that joins it joins under no law.
    func testALayoutToldToMoveNothingPlacesAtOnce() {
        let layout = HandWoundLayout(layoutMotion: HostLayoutMotion(law: .none, lanes: .all))
        let moved = Placed()
        layout.arrange([(moved, 1, Self.row(1))])

        layout.arrange([(moved, 1, Self.row(0)), (Placed(), 2, Self.row(1))])

        XCTAssertEqual(moved.placedFrame, Self.row(0))
        XCTAssertEqual(layout.entries[2], [.joining(under: .none)])
        XCTAssertFalse(layout.animator.isMoving)
    }

    /// A layout that says nothing of its own, or that inherits, travels the way the application says.
    func testALayoutThatSaysNothingTravelsTheApplicationsWay() {
        for said in [nil, HostLayoutMotion(law: .inherited, lanes: .all)] {
            let layout = HandWoundLayout(layoutMotion: said)
            layout.travelingLayouts.applicationLaw = .eased(.milliseconds(200), curve: .linear)
            let moved = Placed()
            layout.arrange([(moved, 1, Self.row(1))])

            layout.arrange([(moved, 1, Self.row(0))])
            layout.frame(at: 100)

            XCTAssertEqual(moved.placedFrame.y, 20, accuracy: 1e-9, "on the application's law: \(String(describing: said))")
        }
    }

    /// The same place asked for again - an arrangement with nothing new - keeps the animation under way rather
    /// than starting it over.
    func testTheSamePlaceAskedForAgainKeepsItsAnimation() {
        let layout = HandWoundLayout()
        let moved = Placed()
        layout.arrange([(moved, 1, Self.row(1))])
        layout.arrange([(moved, 1, Self.row(0))])
        layout.frame(at: 100)

        layout.arrange([(moved, 1, Self.row(0))], patched: false)
        XCTAssertEqual(moved.placedFrame.y, 20, accuracy: 1e-9, "it stays where it has reached")

        layout.frame(at: 150)
        XCTAssertEqual(moved.placedFrame.y, 10, accuracy: 1e-9, "on the same way, at the same time")
    }

    /// A place that changes mid-animation bends the animation from where the child stands, at the speed it has,
    /// rather than starting it again from where it was going.
    func testAPlaceChangedMidAnimationBendsFromWhereTheChildStands() throws {
        let layout = HandWoundLayout()
        let moved = Placed()
        layout.arrange([(moved, 1, Self.row(0))])
        layout.arrange([(moved, 1, Self.row(0, y: 100))])
        layout.frame(at: 100)
        XCTAssertEqual(moved.placedFrame.y, 50, accuracy: 1e-9)

        layout.arrange([(moved, 1, Self.row(0, y: 200))])
        XCTAssertEqual(moved.placedFrame.y, 50, accuracy: 1e-9, "it bends from where it stands")
        let bent = try XCTUnwrap(layout.animator.animation(for: .placed(1)))
        XCTAssertEqual(bent.velocity[1], 500, accuracy: 1e-9, "at the speed it has, per second")

        layout.frame(at: 150)
        XCTAssertGreaterThan(moved.placedFrame.y, 50, "and goes on, never back")
        XCTAssertLessThan(moved.placedFrame.y, 200)

        layout.frame(at: 300)
        XCTAssertEqual(moved.placedFrame, Self.row(0, y: 200))
        XCTAssertFalse(layout.animator.isMoving)
    }

    // MARK: - A child that is a body

    /// A CHILD OF NO BODY ARRIVES while its layout's other children travel under the layout's law.
    func testAChildOfNoBodyArrivesWhileTheOthersTravel() {
        let layout = HandWoundLayout()
        let (landing, traveling) = (Placed(), Placed())
        layout.arrange([(landing, 2, Self.row(1)), (traveling, 3, Self.row(2))])

        layout.arrange([(landing, 2, Self.row(0)), (traveling, 3, Self.row(1))], bodies: [2: .none])

        XCTAssertEqual(landing.placedFrame, Self.row(0), "no body: at its place at once")
        XCTAssertEqual(traveling.placedFrame, Self.row(2), "the layout's law: from where it stood")
    }

    /// A CHILD ANSWERING A CHANGE TRAVELS ON ITS OWN SPRING where a patch moved it - in a layout that moves nothing
    /// too - passing its place where its spring is damped below one, and arrives where its place moved otherwise.
    func testAChildAnsweringAChangeTravelsOnItsSpring() {
        let layout = HandWoundLayout(layoutMotion: HostLayoutMotion(law: .none, lanes: .all))
        let body = LayoutBody.onChange(response: .milliseconds(300), damping: 0.4)
        let child = Placed()
        layout.arrange([(child, 2, Self.row(1))], bodies: [2: body])

        layout.arrange([(child, 2, Self.row(0))], bodies: [2: body])
        XCTAssertEqual(child.placedFrame, Self.row(1), "from where it stood, though its layout moves nothing")

        var highest = child.placedFrame.y
        for frame in 1...200 {
            layout.frame(at: Double(frame) * 16)
            highest = min(highest, child.placedFrame.y)
        }
        XCTAssertLessThan(highest, -1, "past its place, on its spring")
        XCTAssertEqual(child.placedFrame, Self.row(0), "and onto it")

        // Its place moved by no patch - a neighbor's size on a frame - it arrives.
        layout.arrange([(child, 2, Self.row(1))], patched: false, bodies: [2: body])
        XCTAssertEqual(child.placedFrame, Self.row(1))
    }

    /// A CHILD FOLLOWING ITS PLACE TRAVELS WHENEVER ITS PLACE MOVES: by no patch too, and as its layout's width
    /// changes, where one answering a change alone arrives.
    func testAChildFollowingItsPlaceTravelsWheneverItMoves() {
        let layout = HandWoundLayout()
        let body = LayoutBody.followsLayout(response: .milliseconds(300))
        let (follower, answering) = (Placed(), Placed())
        layout.arrange([(follower, 2, Self.row(1)), (answering, 3, Self.row(2))])

        layout.arrange(
            [(follower, 2, Self.row(0)), (answering, 3, Self.row(1))], width: 320, patched: false,
            bodies: [2: body, 3: .onChange()])

        XCTAssertEqual(follower.placedFrame, Self.row(1), "behind its place, which moved under it")
        XCTAssertEqual(answering.placedFrame, Self.row(1), "no change of the layout: at its place")
        for frame in 1...200 { layout.frame(at: Double(frame) * 16) }
        XCTAssertEqual(follower.placedFrame, Self.row(0), "onto it")
    }

    /// UNDER LESS MOTION A BODY ARRIVES, whichever it is.
    func testWithLessMotionABodyArrives() {
        let layout = HandWoundLayout()
        layout.reducesMotion = true
        let (follower, answering) = (Placed(), Placed())
        layout.arrange([(follower, 2, Self.row(1)), (answering, 3, Self.row(2))])

        layout.arrange(
            [(follower, 2, Self.row(0)), (answering, 3, Self.row(1))], bodies: [2: .followsLayout(), 3: .onChange()])

        XCTAssertEqual(follower.placedFrame, Self.row(0))
        XCTAssertEqual(answering.placedFrame, Self.row(1))
    }

    /// A child that leaves takes its animation with it: nothing moves a place for an element the tree no longer
    /// holds.
    func testAChildThatLeavesEndsItsAnimation() {
        let layout = HandWoundLayout()
        let moved = Placed()
        layout.arrange([(moved, 1, Self.row(0))])
        layout.arrange([(moved, 1, Self.row(0, y: 100))])
        layout.frame(at: 100)

        layout.travelingLayouts.remove(mount: 1)
        layout.frame(at: 150)

        XCTAssertFalse(layout.animator.isMoving)
        XCTAssertEqual(moved.placedFrame.y, 50, accuracy: 1e-9, "it is moved no more")
    }

    /// The place of a 100 x 40 row: the `index`th down a stack unless `y` says where.
    private static func row(_ index: Int, x: Double = 0, y: Double? = nil, height: Double = 40) -> Rect {
        Rect(x: x, y: y ?? Double(index) * 40, width: 100, height: height)
    }

    /// A window that goes takes the count of its passes with it.
    func testAWindowTakesItsLayoutPassWithIt() {
        let layouts = TravelingLayouts(
            animator: Animator(), now: { 0 }, reducesMotion: { false })
        for mount in UInt64(1)...100 {
            layouts.passEnded(in: mount)
            layouts.remove(mount: mount)
        }
        XCTAssertTrue(layouts.passes.isEmpty, "the windows are gone")
    }
}

/// A view that stands where it is placed.
@MainActor
private final class Placed: PlacedView {
    var placedFrame = Rect(x: 0, y: 0, width: 0, height: 0)
    var takesWordsFrame = false

    var wordsFrame: Rect? {
        didSet { if oldValue == nil, wordsFrame == nil { idleFramings += 1 } }
    }

    /// How often it was told it has no words' frame while it had none.
    private(set) var idleFramings = 0

    init(takingWordsFrame takes: Bool = false) {
        takesWordsFrame = takes
    }

    /// Where its place travels, as it was last told.
    private(set) var bound: Rect?

    func travels(to destination: Rect?) {
        bound = destination
    }
}

/// One layout on a hand-wound clock: its arrangements, each after a patch unless it says otherwise, and its frames.
@MainActor
private final class HandWoundLayout {
    let animator = Animator()
    let places = TravelingPlaces()
    private(set) var travelingLayouts: TravelingLayouts!
    var reducesMotion = false

    /// How each child given its first place was told to enter, by mount.
    private(set) var entries: [UInt64: [LayoutEntry]] = [:]

    /// The widths each child's words were measured at, by mount, in order.
    private(set) var measuredAt: [UInt64: [Double]] = [:]

    /// Whether each measure of a child's words found them standing in a frame, by mount, in order.
    private(set) var measuredFramed: [UInt64: [Bool]] = [:]

    private var now = 0.0

    /// A layout whose patches say `motion`: 200 ms on a linear law, every side of a place.
    init(layoutMotion said: HostLayoutMotion? = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)) {
        travelingLayouts = TravelingLayouts(
            animator: animator, now: { [unowned self] in self.now },
            reducesMotion: { [unowned self] in self.reducesMotion })
        places.travelingLayouts = travelingLayouts
        places.layoutMotion = said
    }

    /// An arrangement `width` wide, after a patch where `patched`; every child states its width of 100 but the
    /// `measured`, the heights `heights` gives by mount, and lays out words of the natural size `words` gives - in a
    /// box of its own where `boxed`.
    func arrange(
        _ children: [(view: Placed, mount: UInt64, place: Rect)],
        width: Double = 300,
        patched: Bool = true,
        heights: [UInt64: Double] = [:],
        measured: Set<UInt64> = [],
        words: [UInt64: Size] = [:],
        boxed: Set<UInt64> = [],
        uncut: Set<UInt64> = [],
        anchors: [UInt64: WordsOnTheWay.Anchor] = [:],
        bodies: [UInt64: LayoutBody] = [:],
        underHand: Bool = false
    ) {
        if patched { places.patchArrived() }
        places.begin(width: width, height: 200, underHand: underHand)
        for child in children {
            var values = LayoutValues()
            values.width = measured.contains(child.mount) ? nil : 100
            values.height = heights[child.mount]
            values.words = words[child.mount] == nil ? .none : boxed.contains(child.mount) ? .boxed : .bare
            values.wordsAnchor = anchors[child.mount] ?? WordsOnTheWay.Anchor(across: 0, down: 0)
            values.cutsWords = !uncut.contains(child.mount)
            values.body = bodies[child.mount]
            places.place(
                child.view, mount: child.mount, at: child.place, values: values,
                natural: { [unowned self] offered in
                    self.measuredAt[child.mount, default: []].append(offered)
                    self.measuredFramed[child.mount, default: []].append(child.view.wordsFrame != nil)
                    return words[child.mount] ?? .zero
                }
            ) { [unowned self] entry in
                self.entries[child.mount, default: []].append(entry)
            }
        }
    }

    /// A display frame at `time`.
    func frame(at time: Double) {
        now = time
        travelingLayouts.follow(animator.advance(to: time, reducesMotion: reducesMotion))
    }
}

/// An application whose window shows one text.
private struct OneTextApplication: Application {
    var body: some Scene {
        WindowGroup { VStack { Text("Words the room lays out").id("words") } }
    }
}

/// A text's native half whose view stands its words in the frame it is given, counting how often it and the layouts
/// above it were told to measure again.
@MainActor
private final class WordsNative: NativeElement, PlacedView {
    let presentsView = true
    var placedFrame = Rect(x: 0, y: 0, width: 200, height: 26)
    var wordsFrame: Rect?
    let takesWordsFrame = true
    private(set) var measuredAgain = 0

    func measured(width: Double?, height: Double?) -> HostChildSize { HostChildSize(size: .zero, firstBaseline: nil) }
    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { false }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {}
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() { measuredAgain += 1 }
    func deactivate() {}
    func travels(to destination: Rect?) {}
}
