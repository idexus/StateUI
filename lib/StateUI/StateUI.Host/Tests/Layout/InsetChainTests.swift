// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What an inset chain asks of its room and where its views stand, worked out once from its first inset and measured
/// as a toolkit measures: a rail 100 wide, bands as deep as their words say, words two lines - 40 - in less than 250.
@MainActor
final class InsetChainTests: XCTestCase {
    private let room = Rect(x: 0, y: 0, width: 300, height: 180)
    /// The proposals each view was measured in, by its words.
    private var asked: [String: [(Double?, Double?)]] = [:]

    /// The benches the tests mounted their trees on, the last the newest.
    private var benches: [LayoutBench] = []

    private func head(_ tree: @escaping () -> Node) throws -> MountedElement {
        let bench = LayoutBench()
        benches.append(bench)
        bench.mounted(tree)
        let head = try XCTUnwrap(bench.element(.page)?.arrangedChildren.first)
        XCTAssertTrue(head.beginsInsetChain)
        return head
    }

    private func measure(_ element: MountedElement, _ width: Double?, _ height: Double?) -> Size {
        let words = element.first(type: .text)?.value(.text)?.string ?? ""
        asked[words, default: []].append((width, height))
        if element.first(type: .text)?.bool(.isVisible) == false { return .zero }
        switch words {
        case "Rail": return Size(width: 100, height: height ?? 180)
        case "Heading": return Size(width: width ?? 300, height: 20)
        case "Thirty": return Size(width: width ?? 300, height: 30)
        case "Twenty": return Size(width: width ?? 300, height: 20)
        case "Wide": return Size(width: 500, height: height ?? 180)
        case "Tall": return Size(width: width ?? 300, height: 100)
        case "Long": return Size(width: width ?? 300, height: 600)
        case "Filling": return Size(width: width ?? 300, height: height ?? 180)
        default: return Size(width: width ?? 300, height: (width ?? 300) < 250 ? 40 : 20)
        }
    }

    private func places(_ head: MountedElement) throws -> InsetChainPlaces {
        try XCTUnwrap(head.insetChainPlaces(in: room, space: nil, measure: measure))
    }

    /// A RAIL NARROWS WHAT STANDS BESIDE IT: the words are measured in the width it leaves, and wrap.
    func testARailNarrowsTheWordsBesideIt() throws {
        let head = try head { Text("Body").safeAreaInset(edge: .start) { Text("Rail") }.node }
        XCTAssertEqual(head.insetChainSize(width: 300, height: 180, measure: measure),
                       Size(width: 300, height: 180))
        XCTAssertEqual(asked["Body"]?.last?.0, 200, "in what the rail leaves")
        let placed = try places(head)
        XCTAssertEqual(placed.frame(of: try XCTUnwrap(head.insetLayer)), Rect(x: 0, y: 0, width: 100, height: 180))
        XCTAssertEqual(placed.contentRoom, Rect(x: 100, y: 0, width: 200, height: 180))
    }

    /// AN INSET AT THE START STANDS WHERE ITS DIRECTION STARTS: the right, right to left.
    func testARailStandsWhereItsDirectionStarts() throws {
        let head = try head {
            Text("Body").safeAreaInset(edge: .start) { Text("Rail") }.layoutDirection(.rightToLeft).node
        }
        let placed = try places(head)
        XCTAssertEqual(placed.frame(of: try XCTUnwrap(head.insetLayer)), Rect(x: 200, y: 0, width: 100, height: 180))
        XCTAssertEqual(placed.contentRoom, Rect(x: 0, y: 0, width: 200, height: 180))
    }

    /// AN INSET DEEPER THAN ITS ROOM TAKES THE ROOM AND NO MORE: what it leaves is nothing, never less.
    func testAnInsetDeeperThanItsRoomTakesTheRoom() throws {
        let placed = try places(try head { Text("Body").safeAreaInset(edge: .start, spacing: 8) { Text("Wide") }.node })
        XCTAssertEqual(placed.places.first?.layer.width, 300)
        XCTAssertEqual(placed.contentRoom.width, 0)
        XCTAssertGreaterThanOrEqual(placed.contentRoom.x, 0)
    }

    /// AN INSET WHOSE VIEW IS HIDDEN TAKES NOTHING: its content stands in the whole room.
    func testAnInsetWhoseViewIsHiddenTakesNothing() throws {
        let placed = try places(try head {
            Text("Body").safeAreaInset(edge: .top, spacing: 8) { Text("Heading").isVisible(false) }.node
        })
        XCTAssertEqual(placed.places.first?.reserved, 0)
        XCTAssertEqual(placed.contentRoom, room)
    }

    /// AN ANCHOR STANDING FOR AN INSET'S CONTENT IS NEVER ITS LAYER: a hidden banner takes nothing and is not measured, a
    /// shown one its depth, whatever the content stands on.
    func testAnAnchorIsNeverTheInsetsLayer() throws {
        for shows in [false, true] {
            asked = [:]
            let other = false
            let head = try head {
                ViewScope { if other { Text("Other") } else { Text("Body") } }
                    .onCreated {}
                    .safeAreaInset(edge: .top, spacing: 8) { Text("Thirty").isVisible(shows) }
                    .node
            }
            XCTAssertEqual(head.children.first?.type, .anchor)
            let placed = try places(head)
            XCTAssertEqual(asked["Thirty"]?.count ?? 0, shows ? 1 : 0, "shown: \(shows)")
            XCTAssertEqual(placed.places.first?.reserved, shows ? 38 : 0, "shown: \(shows)")
            XCTAssertEqual(placed.contentRoom.y, shows ? 38 : 0, "shown: \(shows)")
        }
    }

    /// A CHAIN OF INSETS STANDS AS ONE ALLOCATION: the outer heading over the whole top, the rail under it, the words
    /// beside the rail, each inset on the path in the whole room.
    func testAChainOfInsetsStandsAsOneAllocation() throws {
        let head = try head {
            Text("Body").safeAreaInset(edge: .start) { Text("Rail") }
                .safeAreaInset(edge: .top) { Text("Heading") }
                .node
        }
        let placed = try places(head)
        let inner = try XCTUnwrap(head.insetContentChild)
        XCTAssertEqual(placed.frame(of: try XCTUnwrap(head.insetLayer)), Rect(x: 0, y: 0, width: 300, height: 20))
        XCTAssertEqual(placed.frame(of: inner), room, "the inner inset in the whole room")
        XCTAssertEqual(placed.frame(of: try XCTUnwrap(inner.insetLayer)), Rect(x: 0, y: 20, width: 100, height: 160))
        XCTAssertEqual(placed.contentRoom, Rect(x: 100, y: 20, width: 200, height: 160))
        XCTAssertEqual(asked["Rail"]?.last?.1, 160, "the rail measured in the height the heading left")
    }

    /// CONTENT RUNNING UNDER A CHAIN ASKS ITS OWN SIZE ALONE: under two top bands of 30 and 20, words 100 tall ask
    /// 100, not 130 - as one chain's arithmetic says.
    func testContentRunningUnderAChainAsksItsOwnSize() throws {
        let head = try head {
            VStack { Text("Tall") }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Twenty") }
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }
        XCTAssertEqual(head.insetChainSize(width: 300, height: nil, measure: measure)?.height, 100)
    }

    /// A CHAIN ASKS ITS CONTENT'S MARGINS WITH ITS SIZE, AND NOTHING OF A HIDDEN CONTENT: an 80 by 20 content with
    /// margins of 4 and 6 across, 3 and 5 down, under a heading 20 tall, asks 90 by 48.
    func testAChainAsksItsContentsMarginsAndNothingOfAHiddenOne() throws {
        let sized = try head {
            Text("Badge").width(80).height(20).margin(start: 4, top: 3, end: 6, bottom: 5)
                .safeAreaInset(edge: .top) { Text("Heading") }
                .node
        }
        let measured = { (view: MountedElement, width: Double?, height: Double?) -> Size in
            view.type == .text && view.value(.text)?.string == "Badge" ? Size(width: 80, height: 20) : self.measure(view, width, height)
        }
        XCTAssertEqual(sized.insetChainSize(width: nil, height: nil, measure: measured),
                       Size(width: 300, height: 48))
        let hidden = try head {
            Text("Badge").isVisible(false).safeAreaInset(edge: .top) { Text("Heading") }.node
        }
        XCTAssertEqual(hidden.insetChainSize(width: nil, height: nil, measure: measure)?.height, 20,
                       "the heading alone")
    }

    /// ONE PASS MEASURES A VIEW ONCE FOR EACH PROPOSAL, whether its size or its place asks it.
    func testOnePassMeasuresAViewOnceForEachProposal() throws {
        let head = try head { Text("Body").safeAreaInset(edge: .start) { Text("Rail") }.node }
        let pass = InsetMeasurements()
        let counted = { (view: MountedElement, width: Double?, height: Double?) -> Size in
            pass.size(of: view, width: width, height: height) { self.measure(view, width, height) }
        }
        _ = head.insetChainSize(width: 300, height: 180, measure: counted)
        _ = head.insetChainPlaces(in: room, space: nil, measure: counted)
        XCTAssertEqual(asked["Rail"]?.filter { $0.0 == nil && $0.1 == 180 }.count, 1)
    }

    /// CONTENT ALIGNS IN ITS ROOM AS ITS HOLDER LAYS OUT: an 80-wide body saying start, laid out right to left
    /// itself in a holder laid out left to right, stands at the left - as every single child stands in its holder.
    func testContentAlignsAsItsHolderLaysOut() throws {
        let head = try head {
            Text("Body").width(80).alignment(horizontal: .start).layoutDirection(.rightToLeft)
                .safeAreaInset(edge: .top) { Text("Heading") }.layoutDirection(.leftToRight)
                .node
        }
        let placed = try places(head)
        let content = try XCTUnwrap(placed.content)
        XCTAssertEqual(placed.frame(of: content), Rect(x: 0, y: 20, width: 80, height: 160))
    }

    /// A SCROLLER KEEPS CLEAR ONLY WHAT A BAND COVERS OF IT: content running under a band 30 tall keeps clear 10
    /// where its margin stands it 20 down, nothing at 40 down or aligned to the foot, and nothing of a rail beside
    /// it where it stands narrow in the middle.
    func testAScrollerKeepsClearOnlyWhatABandCoversOfIt() throws {
        func clearance<Content: View>(rail: Bool = false, _ content: @escaping () -> Content) throws -> Clearance {
            let head = try head {
                rail ? content().safeAreaInset(edge: .start) { Text("Rail") }.node
                    : content().safeAreaInset(edge: .top) { Text("Thirty") }.node
            }
            return try places(head).clearance
        }
        XCTAssertEqual(try clearance { VStack { Text("Body") }.ignoresSafeArea(.top) }.top, 30, "filling its room")
        XCTAssertEqual(try clearance { VStack { Text("Body") }.ignoresSafeArea(.top).margin(start: 0, top: 20, end: 0, bottom: 0) }.top, 10)
        XCTAssertEqual(try clearance { VStack { Text("Body") }.ignoresSafeArea(.top).margin(start: 0, top: 40, end: 0, bottom: 0) }.top, 0)
        XCTAssertEqual(try clearance {
            VStack { Text("Body") }.ignoresSafeArea(.top).height(100).alignment(vertical: .bottom)
        }.top, 0, "standing at the foot")
        XCTAssertEqual(try clearance(rail: true) {
            VStack { Text("Body") }.ignoresSafeArea(.start).width(80).alignment(horizontal: .center)
        }.left, 0, "narrow in the middle, beside the rail")
    }

    /// A SCROLLER DEEPER IN THE CONTENT KEEPS CLEAR WHAT COVERS IT WHERE IT STANDS: under a band 30 tall, content
    /// filling the room holds its scroller 20 down by its padding, or by the scroller's own margin, and the scroller
    /// keeps 10 clear; 40 down, nothing.
    func testAScrollerDeeperInTheContentKeepsClearWhatCoversIt() throws {
        func clearance<Content: View>(_ content: @escaping () -> Content) throws -> Double {
            let head = try head { content().safeAreaInset(edge: .top) { Text("Thirty") }.node }
            return try places(head).clearance.top
        }
        XCTAssertEqual(try clearance { VStack { ScrollView { Text("Long") } }.ignoresSafeArea(.top) }, 30, "filling")
        XCTAssertEqual(try clearance {
            VStack { ScrollView { Text("Long") } }.padding(Insets(start: 0, top: 20, end: 0, bottom: 0)).ignoresSafeArea(.top)
        }, 10, "20 down by the padding of what holds it")
        XCTAssertEqual(try clearance {
            VStack { ScrollView { Text("Long") }.margin(start: 0, top: 40, end: 0, bottom: 0) }.ignoresSafeArea(.top)
        }, 0, "40 down by its own margin")
    }

    /// AN OUTER CHAIN TAKES THE WINDOW AN INNER CHAIN LEAVES ITS SCROLLER: a heading 30 outside an inner one 20, a ZStack
    /// between them, stand a scroller the inner chain keeps clear of its heading - the outer heading covers its first
    /// 10, whichever places first; the inner content let under its heading, the scroller keeps 30.
    func testAnOuterChainTakesTheWindowAnInnerChainLeavesItsScroller() throws {
        let bench = LayoutBench()
        let under = State(wrappedValue: false)
        bench.mounted {
            ZStack {
                ZStack { ScrollView { Text("Filling") } }.ignoresSafeArea(under.wrappedValue ? .top : [])
                    .safeAreaInset(edge: .top) { Text("Twenty") }
            }
            .ignoresSafeArea(.top)
            .safeAreaInset(edge: .top) { Text("Thirty") }
            .node
        }
        func insets(_ element: MountedElement?) -> [MountedElement] {
            guard let element else { return [] }
            return (element.type == .safeAreaInset ? [element] : []) + element.children.flatMap(insets)
        }
        let all = insets(bench.runtime?.tree.root)
        let (outer, inner) = (try XCTUnwrap(all.first), try XCTUnwrap(all.last))
        let place = { (head: MountedElement) throws in
            head.placesChildren(by: try XCTUnwrap(
                head.insetChainPlaces(in: self.room, space: nil, measure: self.measure)))
        }
        let recording = ApplyingScroller()
        (try XCTUnwrap(bench.runtime?.tree.root?.first(type: .scrollView)).native as? NoView)?.scroller = recording
        for (letUnder, kept) in [(false, 10.0), (true, 30)] {
            under.wrappedValue = letUnder
            bench.render()
            for order in [[outer, inner], [inner, outer]] {
                for head in order { try place(head) }
                XCTAssertEqual(recording.applied.last?.top, kept, "let under: \(letUnder), the outer first: \(order[0] === outer)")
            }
        }
    }

    /// A SCOPE IN ORDINARY CONTENT STANDS ITS SCROLLER BY ITS AREA: under a heading 30 tall, an identity scope inside the
    /// chain's ZStack stands its scroller in an area 40 down, which nothing covers.
    func testAScopeInOrdinaryContentStandsItsScrollerByItsArea() throws {
        let head = try head {
            ZStack {
                ScrollView { Text("Filling") }.area(.absolute(Rect(x: 0, y: 40, width: 300, height: 140)))
                    .identityScope(keeping: [1])
            }
            .ignoresSafeArea(.top)
            .safeAreaInset(edge: .top) { Text("Thirty") }
            .node
        }
        XCTAssertEqual(try places(head).clearance.top, 0)
    }

    /// WHAT COVERS A SCROLLER IS NO MORE THAN THE SCROLLER: under a heading 30 tall, one standing 0 to 10 keeps its 10,
    /// one 10 to 20 its 10, one 20 to 40 the 10 covered, one from 30 nothing - at the foot the same.
    func testWhatCoversAScrollerIsNoMoreThanTheScroller() throws {
        for (top, height, kept) in [(0.0, 10.0, 10.0), (10, 10, 10), (20, 20, 10), (30, 10, 0)] {
            for edge in [SafeAreaEdge.top, .bottom] {
                let y = edge == .top ? top : 180 - top - height
                let head = try head {
                    ZStack { ScrollView { Text("Rows") }.area(.absolute(Rect(x: 0, y: y, width: 300, height: height))) }
                        .ignoresSafeArea(.vertical)
                        .safeAreaInset(edge: edge) { Text("Thirty") }
                        .node
                }
                let clearance = try places(head).clearance
                XCTAssertEqual(edge == .top ? clearance.top : clearance.bottom, kept, "\(edge) \(top) to \(top + height)")
            }
        }
    }

    /// A PROGRAM MOVING ITS SCROLLER LAYS ITS CHAIN OUT AGAIN: under a heading 30 tall, a layout program standing its
    /// scroller 15 down, then 40, by its parameters alone - its own room the same - has the chain lay out again, and
    /// the scroller keep 15 clear, then nothing.
    func testAProgramMovingItsScrollerLaysItsChainOutAgain() throws {
        let down = State(wrappedValue: 0.0)
        let bench = LayoutBench()
        bench.laid({
            Layout([0], parameters: down.projectedValue) { _ in ScrollView { Text("Filling") } } placements: { _, y in
                [Placement(Rect(x: 0, y: y, width: 300, height: 140))]
            }
            .ignoresSafeArea(.top)
            .safeAreaInset(edge: .top) { Text("Thirty") }
            .node
        }, room: room)
        let head = try XCTUnwrap(bench.element(.page)?.arrangedChildren.first)
        XCTAssertEqual(try places(head).clearance.top, 30)
        for (y, kept) in [(15.0, 15.0), (40, 0)] {
            let laid = (head.native as? NoView)?.laidOutAgain ?? 0
            down.wrappedValue = y
            bench.frames()
            XCTAssertGreaterThan((head.native as? NoView)?.laidOutAgain ?? 0, laid, "the chain laid out again, \(y) down")
            XCTAssertEqual(try places(head).clearance.top, kept, "\(y) down")
        }
    }

    /// A VIEW TURNING WHETHER IT CLIPS LAYS ITS CHAIN OUT AGAIN: the stack pulling a scroller 20 under a heading 30 tall
    /// starting to clip what it holds - nothing of its size turning - has the chain lay out again, keeping nothing
    /// clear.
    func testAViewTurningWhetherItClipsLaysItsChainOutAgain() throws {
        let clips = State(wrappedValue: false)
        let head = try head {
            VStack { ScrollView { Text("Rows") }.margin(start: 0, top: -20, end: 0, bottom: 0) }
                .clipsContent(clips.wrappedValue)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }
        let bench = try XCTUnwrap(benches.last)
        XCTAssertEqual(try places(head).clearance.top, 20)
        let laid = (head.native as? NoView)?.laidOutAgain ?? 0
        clips.wrappedValue = true
        bench.render()
        XCTAssertGreaterThan((head.native as? NoView)?.laidOutAgain ?? 0, laid, "the chain laid out again")
        XCTAssertEqual(try places(head).clearance.top, 0)
    }

    /// A SCROLLER STANDS WHERE ITS HOLDER STANDS IT: under a heading 30 tall, one in a grid's second row below a first
    /// row 40 tall keeps nothing clear; one 40 tall in a wrapping row over a foot 30 tall stands on the row's first
    /// line, its own alignment to the foot no matter, and keeps nothing clear there; one a layout program stands 40
    /// down keeps nothing clear under the heading.
    func testAScrollerStandsWhereItsHolderStandsIt() throws {
        let grid = try head {
            Grid { ScrollView { Text("Rows") }.gridRow(1) }.rows(.fixed(40), .fill).ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }
        XCTAssertEqual(try places(grid).clearance.top, 0, "in the grid's second row")

        let wrapped = try head {
            HStack { ScrollView { Text("Rows") }.width(100).height(40).alignment(vertical: .bottom) }.wraps(true)
                .ignoresSafeArea(.bottom)
                .safeAreaInset(edge: .bottom) { Text("Thirty") }
                .node
        }
        XCTAssertEqual(try places(wrapped).clearance.bottom, 0, "on the wrapped row's first line")

        let bench = LayoutBench()
        bench.laid({
            Layout([0]) { _ in ScrollView { Text("Rows") } } placements: { _ in
                [Placement(Rect(x: 0, y: 40, width: 300, height: 140))]
            }
            .ignoresSafeArea(.top)
            .safeAreaInset(edge: .top) { Text("Thirty") }
            .node
        }, room: room)
        let program = try XCTUnwrap(bench.element(.page)?.arrangedChildren.first)
        XCTAssertEqual(try places(program).clearance.top, 0, "where its program stands it")
    }

    /// A SCROLLER STANDING PAST ITS CONTENT KEEPS CLEAR WHAT COVERS IT THERE: under a heading 30 tall, a scroller its
    /// stack pulls 20 up by its margin keeps 20 clear, the stack clipping nothing; the stack clipping what it holds,
    /// nothing; a scroller in an area wholly below the room, or right of it, nothing on any side.
    func testAScrollerStandingPastItsContentKeepsClearWhatCoversItThere() throws {
        let pulled = { (clips: Bool) in
            VStack { ScrollView { Text("Rows") }.margin(start: 0, top: -20, end: 0, bottom: 0) }.clipsContent(clips)
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }
        XCTAssertEqual(try places(try head { pulled(false) }).clearance.top, 20, "pulled under the heading")
        XCTAssertEqual(try places(try head { pulled(true) }).clearance.top, 0, "clipped to its stack")
        for area in [Rect(x: 0, y: 300, width: 300, height: 100), Rect(x: 320, y: 0, width: 100, height: 180)] {
            let head = try head {
                ZStack { ScrollView { Text("Rows") }.area(.absolute(area)) }.ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) { Text("Thirty") }
                    .node
            }
            XCTAssertEqual(try places(head).clearance, .none, "a scroller at \(area)")
        }
    }

    /// A SCROLLER LONGER THAN ITS ROOM KEEPS CLEAR WHAT COVERS IT IN THE ROOM: a stack standing a scroller 600 tall in
    /// a room 180 tall, under a band 30 tall at its foot, keeps 30 clear - what of it stands past the room nothing
    /// covers, and its own clearance read back with its length grows nothing.
    func testAScrollerLongerThanItsRoomKeepsClearWhatCoversItInTheRoom() throws {
        let head = try head {
            VStack { ScrollView { Text("Long") } }.ignoresSafeArea(.bottom)
                .safeAreaInset(edge: .bottom) { Text("Thirty") }
                .node
        }
        XCTAssertEqual(try places(head).clearance.bottom, 30)
    }

    /// A SCROLLER IN AN AREA KEEPS CLEAR WHAT COVERS IT THERE: under a band 30 tall, a ZStack standing its scroller in
    /// an area 40 down keeps nothing clear, one 20 down keeps 10 - where the ZStack places it, by its own arithmetic.
    func testAScrollerInAnAreaKeepsClearWhatCoversItThere() throws {
        for (down, kept) in [(40.0, 0.0), (20, 10)] {
            let head = try head {
                ZStack { ScrollView { Text("Rows") }.area(.absolute(Rect(x: 0, y: down, width: 300, height: 140))) }
                    .ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) { Text("Thirty") }
                    .node
            }
            XCTAssertEqual(try places(head).clearance.top, kept, "an area \(down) down")
        }
    }

    /// A CHAIN'S SIZE IS WRITTEN ON ITS FIRST INSET ALONE: as wide as it asks by itself, as tall as it asks in the
    /// width its view was last laid out to - words wrapping to two lines in 200 - and nothing on an inset inside it.
    func testAChainsSizeIsWrittenOnItsFirstInsetAlone() throws {
        let head = try head {
            Text("Body").safeAreaInset(edge: .top) { Text("Heading") }
                .safeAreaInset(edge: .top) { Text("Twenty") }
                .node
        }
        XCTAssertEqual(head.writtenInsetChainSize(measure: measure), Size(width: 300, height: 60))
        head.laidOutRoom = (200, 180)
        XCTAssertEqual(head.writtenInsetChainSize(measure: measure), Size(width: 300, height: 80))
        XCTAssertNil(try XCTUnwrap(head.insetContentChild).writtenInsetChainSize(measure: measure))
    }

    /// A CHAIN STANDING OTHERWISE LAYS OUT EVERY HOLDER BELOW ITS PLACER: a heading grown leaves the frames of the
    /// views under it on the path as they stood, yet their children move - so each lays out again, once for each
    /// turn, and nothing above the holder that placed is asked.
    func testAChainStandingOtherwiseLaysOutEveryHolderBelow() throws {
        let head = try head {
            Text("Body").identityScope(keeping: [1])
                .safeAreaInset(edge: .start) { Text("Rail") }
                .safeAreaInset(edge: .top) { Text("Heading") }
                .node
        }
        let inner = try XCTUnwrap(head.insetContentChild)
        let scope = try XCTUnwrap(inner.insetContentChild)
        XCTAssertTrue(scope.wrapsContent && scope.insetChainHead === head)
        let laidOut = { (view: MountedElement) in (view.native as? NoView)?.laidOutAgain ?? -1 }
        let grown = { (view: MountedElement, width: Double?, height: Double?) -> Size in
            view.first(type: .text)?.value(.text)?.string == "Heading" ? Size(width: width ?? 300, height: 40)
                : self.measure(view, width, height)
        }
        let taller = try XCTUnwrap(head.insetChainPlaces(in: room, space: nil, measure: grown))

        head.placesChildren(by: try places(head))
        XCTAssertEqual([laidOut(head), laidOut(inner), laidOut(scope)], [0, 1, 1], "its first places")
        head.placesChildren(by: try places(head))
        XCTAssertEqual([laidOut(head), laidOut(inner), laidOut(scope)], [0, 1, 1], "nothing turned")
        head.placesChildren(by: taller)
        XCTAssertEqual([laidOut(head), laidOut(inner), laidOut(scope)], [0, 2, 2], "the heading grown")
        inner.placesChildren(by: taller)
        XCTAssertEqual([laidOut(head), laidOut(inner), laidOut(scope)], [0, 2, 3], "below the inner inset alone")
        inner.placesChildren(by: taller)
        XCTAssertEqual([laidOut(head), laidOut(inner), laidOut(scope)], [0, 2, 3], "as it placed last")
    }

    /// A toolkit that takes what a frame presents.
    private final class Presenting: RuntimeToolkit {
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    /// AN INSET'S VIEW COMING OR GOING TURNS ITS BAND, AND ITS CHAIN HEARS IT: the view fades where it stands, its own
    /// size as it was, so no toolkit would say anything turned - described or by a bound state alike.
    func testAnInsetsViewComingOrGoingLaysItsChainOutAgain() throws {
        let (described, bound) = (State(wrappedValue: true), State(wrappedValue: true))
        let bench = LayoutBench()
        benches.append(bench)
        bench.mounted {
            Text("Body")
                .safeAreaInset(edge: .start) { Text("Rail").isVisible(bound.projectedValue) }
                .safeAreaInset(edge: .top) { ViewScope { Text("Thirty").isVisible(described.wrappedValue) }.onCreated {} }
                .node
        }
        let head = try XCTUnwrap(bench.element(.page)?.arrangedChildren.first)
        XCTAssertTrue(head.beginsInsetChain)
        let asked = { (head.native as? NoView)?.laidOutAgain ?? 0 }
        let presenting = Presenting()
        bench.runtime?.toolkit = presenting
        for visible in [false, true] {
            var before = asked()
            described.wrappedValue = visible
            bench.runtime?.pump.turn()
            XCTAssertGreaterThan(asked(), before, "described \(visible)")

            before = asked()
            bound.wrappedValue = visible
            bench.runtime?.pump.turn()
            bench.frames(3)
            XCTAssertGreaterThan(asked(), before, "bound \(visible), further in")
        }
    }

    /// AN EDGE IS IGNORED AS THE VIEW SAYING IT LAYS ITS START OUT: content left to right ignoring its start runs
    /// under the left, whatever a scope around it says.
    func testAnEdgeIsIgnoredAsTheViewSayingItLaysItOut() throws {
        let head = try head {
            VStack { Text("Body") }.ignoresSafeArea(.start).layoutDirection(.leftToRight)
                .identityScope(keeping: [1]).layoutDirection(.rightToLeft)
                .safeAreaInset(edge: .start) { Text("Rail") }.layoutDirection(.leftToRight)
                .node
        }
        let placed = try places(head)
        XCTAssertEqual(placed.frame(of: try XCTUnwrap(head.insetLayer)), Rect(x: 0, y: 0, width: 100, height: 180))
        XCTAssertEqual(placed.contentRoom, room, "under the rail at the left")
    }

    /// A FIRST INSET TAKEN AWAY HANDS ITS CLEARANCE BACK IN ONE UPDATE: an inset kept by an identity scope stands
    /// alone, then inside a first inset 30 deep, then alone again - its scroller keeping 20, 50 and 20, never nothing
    /// on its way back.
    func testAFirstInsetTakenAwayHandsItsClearanceBackInOneUpdate() throws {
        let bench = LayoutBench()
        let outer = State(wrappedValue: false)
        @ViewBuilder func inner() -> some View {
            VStack { ScrollView { Text("Long") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Twenty") }.id("inner")
        }
        bench.mounted {
            ZStack {
                if outer.wrappedValue {
                    inner().safeAreaInset(edge: .top) { Text("Thirty") }
                } else {
                    inner()
                }
            }
            .identityScope(keeping: ["inner"])
            .node
        }
        // The inset whose layer says "Twenty", wherever the scope stands it.
        func inner(in element: MountedElement?) -> MountedElement? {
            guard let element else { return nil }
            if element.type == .safeAreaInset, element.insetLayer?.first(type: .text)?.value(.text)?.string == "Twenty" {
                return element
            }
            return element.children.lazy.compactMap { inner(in: $0) }.first
        }
        let kept = try XCTUnwrap(inner(in: bench.runtime?.tree.root))
        let placed = { (head: MountedElement) throws -> InsetChainPlaces in
            try XCTUnwrap(head.insetChainPlaces(in: self.room, space: nil, measure: self.measure))
        }
        let first = try placed(kept)
        let scroller = try XCTUnwrap(first.content?.pageScroller)
        let recording = ApplyingScroller()
        (scroller.native as? NoView)?.scroller = recording
        kept.placesChildren(by: first)

        outer.wrappedValue = true
        bench.render()
        let head = try XCTUnwrap(kept.insetChainHead)
        XCTAssertFalse(head === kept, "an inset outside it now")
        head.placesChildren(by: try placed(head))

        outer.wrappedValue = false
        bench.render()
        XCTAssertTrue(inner(in: bench.runtime?.tree.root) === kept, "the same inset kept")
        recording.keepClear(.none)
        kept.placesChildren(by: try placed(kept))
        XCTAssertEqual(Self.turns(recording.applied.map(\.top)), [20, 50, 20],
                       "never nothing on its way, the page's own update between")
    }

    /// TWO CHAINS REACHING ONE SCROLLER KEEP BOTH THEIR EDGES: an outer inset 30 at the top and an inner one 20 at the
    /// foot, a ZStack between them, stand one scroller under both - it keeps 30 at the top and 20 at the foot whichever
    /// holder places first and however often; the inner chain gone, it keeps the outer's 30 alone.
    func testTwoChainsReachingOneScrollerKeepBothTheirEdges() throws {
        let bench = LayoutBench()
        let inner = State(wrappedValue: true)
        @ViewBuilder func rows() -> some View {
            ZStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.bottom).id("rows")
        }
        bench.mounted {
            ZStack {
                if inner.wrappedValue { rows().safeAreaInset(edge: .bottom) { Text("Twenty") } } else { rows() }
            }
            .ignoresSafeArea(.top)
            .identityScope(keeping: ["rows"])
            .safeAreaInset(edge: .top) { Text("Thirty") }
            .node
        }
        func inset(saying words: String, in element: MountedElement?) -> MountedElement? {
            guard let element else { return nil }
            if element.type == .safeAreaInset, element.insetLayer?.first(type: .text)?.value(.text)?.string == words {
                return element
            }
            return element.children.lazy.compactMap { inset(saying: words, in: $0) }.first
        }
        let root = { bench.runtime?.tree.root }
        let outer = try XCTUnwrap(inset(saying: "Thirty", in: root()))
        let place = { (head: MountedElement) throws in
            head.placesChildren(by: try XCTUnwrap(
                head.insetChainPlaces(in: self.room, space: nil, measure: self.measure)))
        }
        let scroller = try XCTUnwrap(root()?.first(type: .scrollView))
        let recording = ApplyingScroller()
        (scroller.native as? NoView)?.scroller = recording
        let both = Clearance(top: 30, left: 0, bottom: 20, right: 0)
        for order in [true, false] {
            let innerHead = try XCTUnwrap(inset(saying: "Twenty", in: root()))
            for _ in 0..<2 {
                for head in order ? [outer, innerHead] : [innerHead, outer] { try place(head) }
                XCTAssertEqual(recording.applied.last, both, "both edges, the outer placing first: \(order)")
            }
        }

        inner.wrappedValue = false
        bench.render()
        XCTAssertTrue(root()?.first(type: .scrollView) === scroller, "the same scroller")
        try place(outer)
        XCTAssertEqual(recording.applied.last, Clearance(top: 30, left: 0, bottom: 0, right: 0), "the outer's alone")
    }

    /// A PARKED CHAIN LETS ITS SCROLLER GO: a whole inset with its scroller, kept by an identity scope while it is not
    /// shown, leaves nothing kept clear on the scroller as the patch parking it is applied, and keeps 30 again as it
    /// comes back and stands.
    func testAParkedChainLetsItsScrollerGo() throws {
        let bench = LayoutBench()
        let shown = State(wrappedValue: true)
        bench.mounted {
            ZStack {
                if shown.wrappedValue {
                    VStack { ScrollView { Text("Long") } }.ignoresSafeArea(.top)
                        .safeAreaInset(edge: .top) { Text("Thirty") }.id("chain")
                }
            }
            .identityScope(keeping: ["chain"])
            .node
        }
        func head(in element: MountedElement?) -> MountedElement? {
            guard let element else { return nil }
            if element.type == .safeAreaInset { return element }
            return element.children.lazy.compactMap { head(in: $0) }.first
        }
        let kept = try XCTUnwrap(head(in: bench.runtime?.tree.root))
        let placed = { try XCTUnwrap(kept.insetChainPlaces(in: self.room, space: nil, measure: self.measure)) }
        let scroller = try XCTUnwrap(try placed().content?.pageScroller)
        let recording = ApplyingScroller()
        (scroller.native as? NoView)?.scroller = recording
        kept.placesChildren(by: try placed())
        XCTAssertEqual(recording.applied.last?.top, 30)

        shown.wrappedValue = false
        bench.render()
        XCTAssertTrue(head(in: bench.runtime?.tree.root) === kept, "the same inset, parked")
        XCTAssertEqual(recording.applied.last?.top, 0, "nothing kept clear for a parked chain")
        kept.placesChildren(by: try placed())
        XCTAssertEqual(recording.applied.last?.top, 0, "nor as the parked chain places")

        shown.wrappedValue = true
        bench.render()
        kept.placesChildren(by: try placed())
        XCTAssertEqual(recording.applied.last?.top, 30, "30 again as it stands")
    }

    /// A CHAIN TAKEN AWAY FROM A SCROLLER KEPT LETS ITS PART GO AT ONCE: the scroller an identity scope keeps stands on
    /// with no inset around it, and keeps nothing clear as the patch that took the inset away is applied.
    func testAChainTakenAwayFromAScrollerKeptLetsItsPartGoAtOnce() throws {
        let bench = LayoutBench()
        let inset = State(wrappedValue: true)
        @ViewBuilder func rows() -> some View { VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).id("rows") }
        bench.mounted {
            ZStack {
                if inset.wrappedValue {
                    rows().safeAreaInset(edge: .top) { Text("Twenty") }
                } else {
                    rows()
                }
            }
            .identityScope(keeping: ["rows"])
            .node
        }
        let head = try XCTUnwrap(bench.runtime?.tree.root?.first(type: .safeAreaInset))
        let placed = try XCTUnwrap(head.insetChainPlaces(in: room, space: nil, measure: measure))
        let scroller = try XCTUnwrap(placed.content?.pageScroller)
        let recording = ApplyingScroller()
        (scroller.native as? NoView)?.scroller = recording
        head.placesChildren(by: placed)

        inset.wrappedValue = false
        bench.render()
        XCTAssertTrue(bench.runtime?.tree.root?.first(type: .scrollView) === scroller, "the same scroller kept")
        XCTAssertEqual(recording.applied.map(\.top), [20, 0], "nothing left clear once the patch is applied")
    }

    /// A SCROLLER LEAVING BY AN EFFECT KEEPS WHAT IT KEPT: a panel with its inset fades as it stood, its rows clear of
    /// the inset still, and nothing is written on its scroller until it is gone.
    func testAScrollerLeavingByAnEffectKeepsWhatItKept() throws {
        let bench = LayoutBench()
        let shown = State(wrappedValue: true)
        bench.mounted {
            VStack {
                if shown.wrappedValue {
                    VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                        .safeAreaInset(edge: .top) { Text("Twenty") }
                        .transition(Transition(enter: .identity, exit: .opacity))
                        .motionLaw(.eased(.milliseconds(600), curve: .linear))
                }
            }
            .node
        }
        let head = try XCTUnwrap(bench.runtime?.tree.root?.first(type: .safeAreaInset))
        (try XCTUnwrap(head.parent).native as? NoView)?.keepsExits = true
        let placed = try XCTUnwrap(head.insetChainPlaces(in: room, space: nil, measure: measure))
        let scroller = try XCTUnwrap(placed.content?.pageScroller)
        let recording = ApplyingScroller()
        (scroller.native as? NoView)?.scroller = recording
        head.placesChildren(by: placed)
        XCTAssertEqual(recording.applied.map(\.top), [20])
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        recording.scrollEdgesChanged()
        let layer = try XCTUnwrap(head.insetLayer)
        XCTAssertNotNil((layer.native as? NoView)?.shownGrounds.last ?? nil, "the rows under it")

        shown.wrappedValue = false
        bench.render()
        XCTAssertEqual(scroller.lifecycle, .exiting)
        XCTAssertEqual(recording.applied.map(\.top), [20], "as it stood, while it fades")
        XCTAssertEqual((layer.native as? NoView)?.shownGrounds.count, 1, "its header's ground with it")
    }

    /// A FIRST INSET'S CLEARANCE PASSES TO THE ONE NOW OUTSIDE IT IN ONE UPDATE: an inset that began the chain once and
    /// keeps 20 on its scroller, now inside a first inset 30 deep, has the scroller go from 20 to 50 at once - never
    /// 70 on its way, nor 0.
    func testAFirstInsetsClearancePassesOnInOneUpdate() throws {
        let head = try head {
            VStack { ScrollView { Text("Long") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Twenty") }
                .safeAreaInset(edge: .top) { Text("Thirty") }
                .node
        }
        let inner = try XCTUnwrap(head.insetContentChild)
        let placed = try places(head)
        let scroller = try XCTUnwrap(placed.content?.pageScroller)
        let recording = ApplyingScroller()
        (scroller.native as? NoView)?.scroller = recording
        inner.chainScroller = scroller.mount
        recording.keepClear(room: .none, chain: Clearance(top: 20, left: 0, bottom: 0, right: 0))
        XCTAssertEqual(recording.applied.map(\.top), [20], "the inner inset's part, as it began the chain")

        head.placesChildren(by: placed)
        XCTAssertEqual(recording.applied.map(\.top), [20, 50], "the whole chain's at once")
        XCTAssertNil(inner.chainScroller, "the inner inset keeps no part")
    }

    /// The values `applied` turned through, each repeated application counted once.
    private static func turns(_ applied: [Double]) -> [Double] {
        applied.reduce(into: []) { turns, value in if turns.last != value { turns.append(value) } }
    }

    /// A SUCCESSOR THAT NEVER PLACES KEEPS NO PART LEFT BEHIND: a first inset taken from around a kept inset that is
    /// never placed, then the kept inset taken away too, its scroller kept on - the scroller keeps nothing clear.
    func testAnUnplacedSuccessorKeepsNoPartLeftBehind() throws {
        let bench = LayoutBench()
        let insets = State(wrappedValue: 2)
        @ViewBuilder func rows() -> some View { VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top).id("rows") }
        @ViewBuilder func inner() -> some View { rows().safeAreaInset(edge: .top) { Text("Twenty") }.id("inner") }
        bench.mounted {
            ZStack {
                if insets.wrappedValue == 2 {
                    inner().safeAreaInset(edge: .top) { Text("Thirty") }
                } else if insets.wrappedValue == 1 {
                    inner()
                } else {
                    rows()
                }
            }
            .identityScope(keeping: ["inner", "rows"])
            .node
        }
        let outer = try XCTUnwrap(bench.runtime?.tree.root?.first(type: .safeAreaInset)?.insetChainHead)
        let placed = try XCTUnwrap(outer.insetChainPlaces(in: room, space: nil, measure: measure))
        let scroller = try XCTUnwrap(placed.content?.pageScroller)
        let recording = ApplyingScroller()
        (scroller.native as? NoView)?.scroller = recording
        outer.placesChildren(by: placed)
        insets.wrappedValue = 1
        bench.render()
        insets.wrappedValue = 0
        bench.render()
        XCTAssertTrue(bench.runtime?.tree.root?.first(type: .scrollView) === scroller, "the same scroller kept")
        XCTAssertEqual(recording.applied.last?.top, 0, "nothing clear: \(recording.applied.map(\.top))")
    }

    /// TWO CHAINS EXCHANGING THEIR SCROLLERS HAND EACH OVER IN ONE UPDATE: chains 20 and 30 deep around two kept
    /// scrollers trade them, and whichever places first, each scroller goes straight from one depth to the other.
    func testTwoChainsExchangingScrollersHandEachOverInOneUpdate() throws {
        for firstPlaced in [0, 1] {
            let bench = LayoutBench()
            let traded = State(wrappedValue: false)
            @ViewBuilder func rows(_ id: String) -> some View {
                VStack { ScrollView { Text("Long") } }.ignoresSafeArea(.top).id(id)
            }
            bench.mounted {
                VStack {
                    rows(traded.wrappedValue ? "y" : "x").safeAreaInset(edge: .top) { Text("Twenty") }
                    rows(traded.wrappedValue ? "x" : "y").safeAreaInset(edge: .top) { Text("Thirty") }
                }
                .identityScope(keeping: ["x", "y"])
                .node
            }
            func heads() -> [MountedElement] {
                func all(_ element: MountedElement) -> [MountedElement] {
                    (element.type == .safeAreaInset ? [element] : []) + element.children.flatMap(all)
                }
                return bench.runtime?.tree.root.map(all) ?? []
            }
            let place = { (head: MountedElement) throws -> InsetChainPlaces in
                try XCTUnwrap(head.insetChainPlaces(in: self.room, space: nil, measure: self.measure))
            }
            let (a, b) = try (XCTUnwrap(heads().first), XCTUnwrap(heads().last))
            let (x, y) = try (XCTUnwrap(place(a).content?.pageScroller), XCTUnwrap(place(b).content?.pageScroller))
            let (recordingX, recordingY) = (ApplyingScroller(), ApplyingScroller())
            (x.native as? NoView)?.scroller = recordingX
            (y.native as? NoView)?.scroller = recordingY
            a.placesChildren(by: try place(a))
            b.placesChildren(by: try place(b))

            traded.wrappedValue = true
            bench.render()
            for head in firstPlaced == 0 ? [a, b] : [b, a] { head.placesChildren(by: try place(head)) }
            XCTAssertEqual(Self.turns(recordingX.applied.map(\.top)), [20, 30], "x, \(firstPlaced) first")
            XCTAssertEqual(Self.turns(recordingY.applied.map(\.top)), [30, 20], "y, \(firstPlaced) first")
        }
    }

    /// TWO CHAINS EXCHANGING THEIR SCROLLERS NEVER KEEP A FORMER EDGE: a chain 20 at the top and one 30 at the foot
    /// around two kept scrollers trade them; whichever places first, each scroller goes straight from the one to the
    /// other, never keeping both.
    func testTwoChainsExchangingScrollersNeverKeepAFormerEdge() throws {
        let top = Clearance(top: 20, left: 0, bottom: 0, right: 0), foot = Clearance(top: 0, left: 0, bottom: 30, right: 0)
        for firstPlaced in [0, 1] {
            let bench = LayoutBench()
            let traded = State(wrappedValue: false)
            @ViewBuilder func rows(_ id: String) -> some View {
                VStack { ScrollView { Text("Long") } }.ignoresSafeArea(.vertical).id(id)
            }
            bench.mounted {
                VStack {
                    rows(traded.wrappedValue ? "y" : "x").safeAreaInset(edge: .top) { Text("Twenty") }
                    rows(traded.wrappedValue ? "x" : "y").safeAreaInset(edge: .bottom) { Text("Thirty") }
                }
                .identityScope(keeping: ["x", "y"])
                .node
            }
            func heads() -> [MountedElement] {
                func all(_ element: MountedElement) -> [MountedElement] {
                    (element.type == .safeAreaInset ? [element] : []) + element.children.flatMap(all)
                }
                return bench.runtime?.tree.root.map(all) ?? []
            }
            let place = { (head: MountedElement) throws -> InsetChainPlaces in
                try XCTUnwrap(head.insetChainPlaces(in: self.room, space: nil, measure: self.measure))
            }
            let (a, b) = try (XCTUnwrap(heads().first), XCTUnwrap(heads().last))
            let (x, y) = try (XCTUnwrap(place(a).content?.pageScroller), XCTUnwrap(place(b).content?.pageScroller))
            let (recordingX, recordingY) = (ApplyingScroller(), ApplyingScroller())
            (x.native as? NoView)?.scroller = recordingX
            (y.native as? NoView)?.scroller = recordingY
            a.placesChildren(by: try place(a))
            b.placesChildren(by: try place(b))

            traded.wrappedValue = true
            bench.render()
            for head in firstPlaced == 0 ? [a, b] : [b, a] { head.placesChildren(by: try place(head)) }
            let turns = { (applied: [Clearance]) in applied.reduce(into: [Clearance]()) { if $0.last != $1 { $0.append($1) } } }
            XCTAssertEqual(turns(recordingX.applied), [top, foot], "x, \(firstPlaced) first")
            XCTAssertEqual(turns(recordingY.applied), [foot, top], "y, \(firstPlaced) first")
        }
    }

    /// A CHAIN PLACED AGAIN AS IT LEAVES HOLDS ITS SCROLLER NO LONGER: a pass over the fading panel leaves nothing of it with
    /// the tree, which would keep it past its release.
    func testAChainPlacedAgainAsItLeavesHoldsItsScrollerNoLonger() throws {
        let bench = LayoutBench()
        let shown = State(wrappedValue: true)
        bench.mounted {
            VStack {
                if shown.wrappedValue {
                    VStack { ScrollView { Text("Rows") } }.ignoresSafeArea(.top)
                        .safeAreaInset(edge: .top) { Text("Twenty") }
                        .transition(Transition(enter: .identity, exit: .opacity))
                        .motionLaw(.eased(.milliseconds(600), curve: .linear))
                }
            }
            .node
        }
        let tree = try XCTUnwrap(bench.runtime?.tree)
        let head = try XCTUnwrap(tree.root?.first(type: .safeAreaInset))
        (try XCTUnwrap(head.parent).native as? NoView)?.keepsExits = true
        let placed = try XCTUnwrap(head.insetChainPlaces(in: room, space: nil, measure: measure))
        let scroller = try XCTUnwrap(placed.content?.pageScroller)
        (scroller.native as? NoView)?.scroller = ApplyingScroller()
        head.placesChildren(by: placed)
        shown.wrappedValue = false
        bench.render()
        XCTAssertEqual(scroller.lifecycle, .exiting)
        head.placesChildren(by: placed)
        XCTAssertFalse(tree.chainScrollers.contains { $0 === scroller }, "held by the tree as it leaves")
    }

    /// Two chains exchanging scrolled content keep both grounds in either order of placement.
    func testTwoChainsExchangingScrollersKeepTheirNewGrounds() throws {
        for first in [0, 1] {
            let bench = LayoutBench()
            let traded = State(wrappedValue: false)
            @ViewBuilder func rows(_ id: String) -> some View {
                VStack { ScrollView { Text("Long") } }.ignoresSafeArea(.top).id(id)
            }
            bench.mounted {
                VStack {
                    rows(traded.wrappedValue ? "y" : "x").safeAreaInset(edge: .top) { Text("Twenty") }
                    rows(traded.wrappedValue ? "x" : "y").safeAreaInset(edge: .top) { Text("Thirty") }
                }
                .identityScope(keeping: ["x", "y"])
                .node
            }
            func heads(_ element: MountedElement) -> [MountedElement] {
                (element.type == .safeAreaInset ? [element] : []) + element.children.flatMap(heads)
            }
            let pair = heads(try XCTUnwrap(bench.runtime?.tree.root))
            XCTAssertEqual(pair.count, 2)
            let a = try XCTUnwrap(pair.first)
            let b = try XCTUnwrap(pair.last)
            let layers = try [a, b].map { try XCTUnwrap($0.insetLayer) }
            for head in [a, b] {
                let placed = try places(head)
                let scroller = try XCTUnwrap(placed.content?.pageScroller)
                let recording = ApplyingScroller()
                recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
                (scroller.native as? NoView)?.scroller = recording
                head.placesChildren(by: placed)
            }
            XCTAssertEqual(layers.map { $0.shownGround?.frame.height }, [20, 30])

            traded.wrappedValue = true
            bench.render()
            for head in first == 0 ? [a, b] : [b, a] {
                head.placesChildren(by: try places(head))
            }
            XCTAssertEqual(layers.map { $0.shownGround?.frame.height }, [20, 30],
                           "one scroller cleared another's ground, first: \(first)")

            for head in [a, b] { head.placesChildren(by: try places(head)) }
            XCTAssertEqual(layers.map { $0.shownGround?.frame.height }, [20, 30],
                           "an identical pass changes nothing")
        }
    }

    /// Coincident layers retain their physical nesting order when an older inner panel gains an outer one.
    func testCoincidentChainsUseNestingOrderAfterAScopedMove() throws {
        let bench = LayoutBench()
        let surround = State(wrappedValue: false)
        @ViewBuilder func inner() -> some View {
            ZStack { ScrollView { Text("Long") } }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Twenty") }.id("kept")
        }
        bench.mounted {
            ZStack {
                if surround.wrappedValue {
                    ZStack { inner() }.ignoresSafeArea(.top)
                        .safeAreaInset(edge: .top) { Text("Heading") }
                } else {
                    inner()
                }
            }
            .identityScope(keeping: ["kept"])
            .node
        }

        let kept = try XCTUnwrap(bench.element(.safeAreaInset))
        let scroller = try XCTUnwrap(kept.first(type: .scrollView))
        let recording = ApplyingScroller()
        recording.standing = (Point(x: 0, y: 10), Point(x: 0, y: 400))
        (scroller.native as? NoView)?.scroller = recording
        kept.placesChildren(by: try places(kept))

        surround.wrappedValue = true
        bench.render()
        let outer = try XCTUnwrap(bench.element(.safeAreaInset))
        XCTAssertFalse(outer === kept)
        XCTAssertTrue(outer.first(type: .scrollView) === scroller)
        XCTAssertGreaterThan(outer.mount, kept.mount, "the outer panel came later")
        for order in [[outer, kept], [kept, outer]] {
            for head in order { head.placesChildren(by: try places(head)) }
            let edge = try XCTUnwrap(scroller.scrollEdges[.top])
            let layers = scroller.insetLayers(over: edge)
            XCTAssertEqual(layers.map(\.mount),
                           [try XCTUnwrap(outer.insetLayer).mount, try XCTUnwrap(kept.insetLayer).mount],
                           "the outer layer leads, whichever was mounted first")
            XCTAssertNotNil(kept.insetLayer?.shownGround, "the inner layer draws the common ground")
        }
    }

    /// An outer viewport walk asks each independently nested chain for its content's place once.
    func testAViewportWalkMeasuresEachDeeperBandOnce() throws {
        let outer = try head {
            ZStack {
                ZStack {
                    ZStack {
                        ZStack { ScrollView { Text("Long") } }
                            .safeAreaInset(edge: .top) { Text("Twenty") }
                    }
                    .safeAreaInset(edge: .top) { Text("Thirty") }
                }
                .safeAreaInset(edge: .top) { Text("Heading") }
            }
            .safeAreaInset(edge: .top) { Text("Outer") }
            .node
        }

        asked = [:]
        _ = try places(outer)
        XCTAssertEqual(asked["Outer"]?.count, 1)
        XCTAssertEqual(asked["Heading"]?.count, 1)
        XCTAssertEqual(asked["Thirty"]?.count, 1, "the second chain's suffix was walked again")
        XCTAssertEqual(asked["Twenty"]?.count, 1, "the innermost band was measured repeatedly")
    }
}


/// A scroller recording each clearance it applies.
@MainActor
private final class ApplyingScroller: InsetScroller {
    var standing: (offset: Point, reach: Point) = (.zero, .zero)
    var scrollClearances = ScrollClearances()
    var applied: [Clearance] = []
    func applyClearance(_ value: Clearance) { applied.append(value) }
}