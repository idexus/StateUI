// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit

@MainActor
final class AppKitSafeAreaInsetTests: XCTestCase {
    /// AN INSET CHAIN STANDS ITS VIEWS AT EXACT PLACES IN A PANEL: a heading 20 tall over the whole top, a rail 100
    /// wide under it, the content beside the rail - by the panel's own origin, the panel below another view, left to
    /// right and right to left.
    func testAnInsetChainStandsItsViewsAtExactPlaces() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let host = AppKitRuntime.running(reducesMotion: true) {
                VStack {
                    Text("Above").height(30)
                    Rectangle().fill(.red).id("content")
                        .safeAreaInset(edge: .start) { Rectangle().fill(.green).width(100).id("rail") }
                        .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(20).id("heading") }
                        .width(300).height(180).id("panel").layoutDirection(direction)
                }
            }
            defer { host.finish() }
            let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
            host.runtime.pump.turn()
            panel.window?.contentView?.layoutSubtreeIfNeeded()
            panel.layoutSubtreeIfNeeded()
            func place(_ id: String) throws -> NSRect {
                let view = try XCTUnwrap(host.viewForTesting(id: .named(id)))
                return view.convert(view.bounds, to: panel)
            }
            let rightToLeft = direction == .rightToLeft
            XCTAssertEqual(try place("heading"), NSRect(x: 0, y: 0, width: 300, height: 20), "\(direction)")
            XCTAssertEqual(try place("rail"), NSRect(x: rightToLeft ? 200 : 0, y: 20, width: 100, height: 160), "\(direction)")
            XCTAssertEqual(try place("content"), NSRect(x: rightToLeft ? 0 : 100, y: 20, width: 200, height: 160),
                           "\(direction)")
        }
    }

    /// A SCROLLER RUNNING UNDER AN INSET CHAIN KEEPS ITS BANDS CLEAR: its first row starts below the heading, and an
    /// inset no longer run under keeps nothing clear.
    func testAScrollerUnderAnInsetChainKeepsItsBandsClear() throws {
        let under = State(wrappedValue: true)
        let host = AppKitRuntime.running(reducesMotion: true) {
            VStack { ScrollView { Text("First row").height(500) }.id("scroller") }
                .ignoresSafeArea(under.wrappedValue ? .top : [])
                .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                .width(240).height(160).id("panel")
        }
        defer { host.finish() }
        let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
        func settle() {
            host.runtime.pump.turn()
            panel.window?.contentView?.layoutSubtreeIfNeeded()
            panel.layoutSubtreeIfNeeded()
        }
        settle()
        let native = try XCTUnwrap(host.viewForTesting(id: .named("scroller")))
        let scroll = try XCTUnwrap((native as? NSScrollView) ?? native.subviews.compactMap { $0 as? NSScrollView }.first)
        XCTAssertEqual(scroll.contentInsets.top, 35, accuracy: 1, "the heading kept clear")
        under.wrappedValue = false
        settle()
        XCTAssertEqual(scroll.contentInsets.top, 0, accuracy: 1, "standing below it, nothing kept clear")
    }

    /// AN INSET SHOWS ITS GROUND WHILE ROWS PASS UNDER IT: bare at rest, a blur its own size under it
    /// and a line over it along its hard edge once rows are scrolled 10 under, no line for the automatic edge, and
    /// nothing for no edge or for rows back at rest.
    func testAnInsetShowsItsGroundWhileRowsPassUnderIt() throws {
        let (offset, treatment) = (State(wrappedValue: Point(x: 0, y: 0)), State(wrappedValue: ScrollEdgeTreatment.hard))
        let host = AppKitRuntime.running(reducesMotion: true) {
            Grid { ScrollView { Rectangle().fill(.red).height(900) }.scrollOffset(offset.projectedValue).id("scroller") }
                .ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                .scrollEdge(treatment.wrappedValue, at: .top)
                .width(240).height(160).id("panel")
        }
        defer { host.finish() }
        let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
        func settle() {
            host.runtime.pump.turn()
            panel.window?.contentView?.layoutSubtreeIfNeeded()
            panel.layoutSubtreeIfNeeded()
        }
        settle()
        let heading = try XCTUnwrap(host.viewForTesting(id: .named("heading")))
        let layer = try XCTUnwrap(heading.superview as? AppKitZStackView)
        XCTAssertNil(layer.insetGround, "bare at rest")
        offset.wrappedValue = Point(x: 0, y: 10)
        settle()
        let ground = try XCTUnwrap(layer.insetGround)
        XCTAssertEqual(layer.subviews.map(ObjectIdentifier.init), [ground.blur, heading, ground.line].map(ObjectIdentifier.init),
                       "under the heading, the line over it")
        XCTAssertEqual(ground.blur.frame, NSRect(x: 0, y: 0, width: 240, height: 35))
        XCTAssertEqual(ground.line.frame, NSRect(x: 0, y: 34, width: 240, height: 1))
        XCTAssertEqual([ground.blur.isHidden, ground.line.isHidden], [false, false], "a hard edge")
        for (word, stands, hidden) in [
            (ScrollEdgeTreatment.automatic, 10.0, [false, true]), (.none, 10, [true, true]), (.hard, 0, [true, true]),
        ] {
            treatment.wrappedValue = word
            offset.wrappedValue = Point(x: 0, y: stands)
            settle()
            XCTAssertEqual([ground.blur.isHidden, ground.line.isHidden], hidden, "\(word), \(stands) on")
        }
    }

    /// A CHANGE TO AN INSET CHAIN'S FIRST INSET THAT MOVES NOTHING LEAVES ITS SCROLLER'S CLEARANCE AS IT STANDS: no
    /// patch takes the band's part away before a layout puts it back.
    func testAChangeMovingNothingKeepsTheChainsClearance() throws {
        let faded = State(wrappedValue: 1.0)
        let host = AppKitRuntime.running(reducesMotion: true) {
            VStack { ScrollView { Text("First row").height(500) }.id("scroller") }
                .ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                .opacity(faded.wrappedValue)
                .width(240).height(160).id("panel")
        }
        defer { host.finish() }
        let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
        host.runtime.pump.turn()
        panel.window?.contentView?.layoutSubtreeIfNeeded()
        panel.layoutSubtreeIfNeeded()
        let native = try XCTUnwrap(host.viewForTesting(id: .named("scroller")))
        let scroll = try XCTUnwrap((native as? NSScrollView) ?? native.subviews.compactMap { $0 as? NSScrollView }.first)
        XCTAssertEqual(scroll.contentInsets.top, 35, accuracy: 1)
        faded.wrappedValue = 0.5
        host.runtime.pump.turn()
        XCTAssertEqual(scroll.contentInsets.top, 35, accuracy: 1, "the patch alone, before any layout")
    }

    func testScrollAndItemsRespectTheLocalHeaderAndClearItWhenContentMovesBelow() throws {
        for list in [false, true] {
            let under = State(wrappedValue: true), header = State(wrappedValue: 35.0)
            let host = AppKitRuntime.running(reducesMotion: true) {
                Grid {
                    if list { ItemsView(0..<40) { Text("Item \($0)") }.id("scroller") }
                    else { ScrollView { Text("First row").height(500) }.id("scroller") }
                }
                .ignoresSafeArea(under.wrappedValue ? .top : [])
                .id("content")
                .safeAreaInset(edge: .top) { Text("Measured header").height(header.wrappedValue).id("header") }
                .width(240).height(160).id("panel")
            }
            defer { host.finish() }
            let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
            panel.frame.size = NSSize(width: 240, height: 160)
            func settle() {
                host.runtime.pump.turn()
                panel.window?.contentView?.layoutSubtreeIfNeeded()
                panel.layoutSubtreeIfNeeded()
                _ = host.runtime.frames.reportLaidOut()
            }
            settle()
            let content = try XCTUnwrap(host.viewForTesting(id: .named("content")))
            let native = try XCTUnwrap(host.viewForTesting(id: .named("scroller")))
            let scroll = try XCTUnwrap((native as? NSScrollView) ?? native.subviews.compactMap { $0 as? NSScrollView }.first)
            func contentY() -> CGFloat { content.convert(content.bounds, to: panel).minY }
            XCTAssertEqual(contentY(), 0, accuracy: 1)
            XCTAssertEqual(scroll.contentInsets.top, 35, accuracy: 1)
            let insideBar = panel.convert(NSPoint(x: 4, y: 4), to: panel.superview)
            let hit = try XCTUnwrap(panel.hitTest(insideBar))
            XCTAssertFalse(hit === native || hit.isDescendant(of: native), "the local bar takes the press")
            header.wrappedValue = 47
            settle()
            XCTAssertEqual(scroll.contentInsets.top, 47, accuracy: 1)
            under.wrappedValue = false
            settle()
            XCTAssertEqual(contentY(), 47, accuracy: 1)
            XCTAssertEqual(scroll.contentInsets.top, 0)
        }
    }

    /// A SCROLLER OR A COLLECTION UNDER AN INSET CHAIN KEEPS ITS BAND CLEAR AS IT GROWS, THE BAND TAKING THE PRESS,
    /// and keeps nothing clear once its content stands below the band.
    func testScrollAndItemsUnderAnInsetChainClearItsBandAsItGrowsAndStandBelowIt() throws {
        for list in [false, true] {
            let under = State(wrappedValue: true), header = State(wrappedValue: 35.0)
            let host = AppKitRuntime.running(reducesMotion: true) {
                Grid {
                    if list { ItemsView(0..<40) { Text("Item \($0)") }.id("scroller") }
                    else { ScrollView { Text("First row").height(500) }.id("scroller") }
                }
                .ignoresSafeArea(under.wrappedValue ? .top : [])
                .id("content")
                .safeAreaInset(edge: .top) { Text("Measured header").height(header.wrappedValue).id("header") }
                .width(240).height(160).id("panel")
            }
            defer { host.finish() }
            let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
            panel.frame.size = NSSize(width: 240, height: 160)
            func settle() {
                host.runtime.pump.turn()
                panel.window?.contentView?.layoutSubtreeIfNeeded()
                panel.layoutSubtreeIfNeeded()
                _ = host.runtime.frames.reportLaidOut()
            }
            settle()
            let content = try XCTUnwrap(host.viewForTesting(id: .named("content")))
            let native = try XCTUnwrap(host.viewForTesting(id: .named("scroller")))
            let scroll = try XCTUnwrap((native as? NSScrollView) ?? native.subviews.compactMap { $0 as? NSScrollView }.first)
            func contentY() -> CGFloat { content.convert(content.bounds, to: panel).minY }
            XCTAssertEqual(contentY(), 0, accuracy: 1)
            XCTAssertEqual(scroll.contentInsets.top, 35, accuracy: 1)
            let insideBar = panel.convert(NSPoint(x: 4, y: 4), to: panel.superview)
            let hit = try XCTUnwrap(panel.hitTest(insideBar))
            XCTAssertFalse(hit === native || hit.isDescendant(of: native), "the band takes the press")
            header.wrappedValue = 47
            settle()
            XCTAssertEqual(scroll.contentInsets.top, 47, accuracy: 1)
            under.wrappedValue = false
            settle()
            XCTAssertEqual(contentY(), 47, accuracy: 1)
            XCTAssertEqual(scroll.contentInsets.top, 0)
        }
    }

    /// Content let under its header and back keeps its first row where it stood on every frame: where the content
    /// stands and what it keeps clear of the header change together, at once.
    func testContentLetUnderItsHeaderKeepsItsFirstRowStill() throws {
        for list in [false, true] {
            var now = 0.0
            let under = State(wrappedValue: false)
            let host = AppKitRuntime.running(clock: { now }) {
                Grid {
                    if list { ItemsView(0..<40) { Text("Item \($0)").id("row\($0)") }.id("scroller") }
                    else { ScrollView { Text("First row").height(500).id("row0") }.id("scroller") }
                }
                .ignoresSafeArea(under.wrappedValue ? .top : [])
                .safeAreaInset(edge: .top) { Text("Header").height(35) }
                .width(240).height(160).id("panel")
            }
            defer { host.finish() }
            let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
            panel.frame.size = NSSize(width: 240, height: 160)
            func settle() {
                host.runtime.pump.turn()
                panel.window?.contentView?.layoutSubtreeIfNeeded()
                panel.layoutSubtreeIfNeeded()
                _ = host.runtime.frames.reportLaidOut()
            }
            settle()
            func firstRow() -> NSView? {
                if let row = host.viewForTesting(id: .named("row0")) { return row }
                let native = host.viewForTesting(id: .named("scroller"))
                let scroll = (native as? NSScrollView) ?? native?.subviews.compactMap { $0 as? NSScrollView }.first
                return (scroll?.documentView as? NSCollectionView)?.item(at: IndexPath(item: 0, section: 0))?.view
            }
            let row = try XCTUnwrap(firstRow())
            func rowY() -> CGFloat { row.convert(row.bounds, to: panel).minY }
            XCTAssertEqual(rowY(), 35, accuracy: 1, "below the header")
            for turn in [true, false] {
                under.wrappedValue = turn
                settle()
                var seen: [CGFloat] = [rowY()]
                for _ in 1...8 {
                    now += 40
                    host.advanceAnimationsForTesting()
                    settle()
                    seen.append(rowY())
                }
                XCTAssertTrue(seen.allSatisfy { abs($0 - 35) < 1 }, "the first row stands still: \(seen)")
            }
        }
    }

    /// CONTENT LET UNDER AN INSET CHAIN KEEPS ITS FIRST ROW STILL: the content and its rows arrive with the depth its
    /// scroller keeps clear, as under a local header, whatever the scroller.
    func testContentLetUnderAnInsetChainKeepsItsFirstRowStill() throws {
        for list in [false, true] {
            var now = 0.0
            let under = State(wrappedValue: false)
            let host = AppKitRuntime.running(clock: { now }) {
                Grid {
                    if list { ItemsView(0..<40) { Text("Item \($0)").id("row\($0)") }.id("scroller") }
                    else { ScrollView { Text("First row").height(500).id("row0") }.id("scroller") }
                }
                .ignoresSafeArea(under.wrappedValue ? .top : [])
                .safeAreaInset(edge: .top) { Text("Header").height(35) }
                .width(240).height(160).id("panel")
            }
            defer { host.finish() }
            let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
            panel.frame.size = NSSize(width: 240, height: 160)
            func settle() {
                host.runtime.pump.turn()
                panel.window?.contentView?.layoutSubtreeIfNeeded()
                panel.layoutSubtreeIfNeeded()
                _ = host.runtime.frames.reportLaidOut()
            }
            settle()
            func firstRow() -> NSView? {
                if let row = host.viewForTesting(id: .named("row0")) { return row }
                let native = host.viewForTesting(id: .named("scroller"))
                let scroll = (native as? NSScrollView) ?? native?.subviews.compactMap { $0 as? NSScrollView }.first
                return (scroll?.documentView as? NSCollectionView)?.item(at: IndexPath(item: 0, section: 0))?.view
            }
            let row = try XCTUnwrap(firstRow())
            func rowY() -> CGFloat { row.convert(row.bounds, to: panel).minY }
            XCTAssertEqual(rowY(), 35, accuracy: 1, "below the header")
            for turn in [true, false] {
                under.wrappedValue = turn
                settle()
                var seen: [CGFloat] = [rowY()]
                for _ in 1...8 {
                    now += 40
                    host.advanceAnimationsForTesting()
                    settle()
                    seen.append(rowY())
                }
                XCTAssertTrue(seen.allSatisfy { abs($0 - 35) < 1 }, "the first row stands still: \(seen)")
            }
        }
    }

    /// A CHAIN TRAVELING TO ANOTHER SIZE PLACES ITS VIEWS FOR THE ROOM IT IS BOUND FOR: an inset standing as wide as
    /// its heading, the heading's words grown, travels to its new width - and on its way its content is placed for the
    /// room it is bound for, as every traveling layout arranges, not for the width it passes.
    func testAChainTravelingToAnotherSizePlacesForTheRoomItIsBoundFor() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil, presentsWindows: false, clock: { now }, reducesMotion: { false })
        defer { host.finish() }
        func panel(_ heading: String) -> HostPatch {
            var outer = HostPatch(id: .named("outer"), type: .stack)
            outer.layoutMotion = HostLayoutMotion(law: .eased(.milliseconds(200), curve: .linear), lanes: .all)
            var words = HostPatch(id: .named("heading"), type: .text)
            words.properties = [.text: .string(heading)]
            var layer = HostPatch(id: .named("layer"), type: .zStack)
            layer.children = .arranged([words])
            var body = HostPatch(id: .named("content"), type: .text)
            body.properties = [.text: .string("Body")]
            var inset = HostPatch(id: .named("panel"), type: .safeAreaInset)
            inset.wrapsContent = true
            inset.properties = [
                SafeAreaInsetContract.edge.token: SafeAreaEdge.top.memberValue,
                SafeAreaInsetContract.spacing.token: .number(0),
                .horizontalAlignment: .enumeration(HorizontalAlignment.start.rawValue),
            ]
            inset.children = .arranged([body, layer])
            outer.children = .arranged([inset])
            return outer
        }
        host.applyForTesting(panel("Short"))
        let outer = try XCTUnwrap(host.viewForTesting(id: .named("outer")))
        outer.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        outer.layoutSubtreeIfNeeded()
        let view = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
        let start = view.frame.width

        host.applyForTesting(panel("A heading a good deal longer"))
        outer.layoutSubtreeIfNeeded()
        now = 100
        host.advanceAnimationsForTesting()
        outer.layoutSubtreeIfNeeded()
        let bound = try XCTUnwrap((view as? AppKitTravelingLayout)?.arrangementRoom, "the inset travels")
        XCTAssertGreaterThan(bound.width, start + 20, "to a wider room")
        XCTAssertLessThan(view.frame.width, bound.width - 5, "and stands short of it on its way")
        let content = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("content")))
        let placed = try XCTUnwrap(host.runtime.travelingLayouts.placed(content.mount))
        XCTAssertEqual(placed.room?.width ?? 0, Double(bound.width), accuracy: 0.5, "the room it is bound for")
        XCTAssertEqual(placed.place.width, Double(bound.width), accuracy: 0.5, "placed across that room")
    }

    /// AN EDGE IGNORED WHERE NO BAND STANDS LEAVES THE CHAIN'S MOTION AS IT IS: the inset's spacing grown under the
    /// panel's law travels its content the same whether or not, in the same change, the content starts ignoring its
    /// foot, where nothing stands to run under.
    func testAnEdgeIgnoredWhereNoBandStandsLeavesTheChainsMotion() throws {
        func travel(ignoringTheFoot: Bool) throws -> [CGFloat] {
            var now = 0.0
            let (spacing, foot) = (State(wrappedValue: 0.0), State(wrappedValue: false))
            let host = AppKitRuntime.running(reducesMotion: false, clock: { now }) {
                ZStack { Rectangle().fill(.red) }.ignoresSafeArea(foot.wrappedValue ? .bottom : []).id("content")
                    .safeAreaInset(edge: .top, spacing: spacing.wrappedValue) { Rectangle().fill(.blue).height(20) }
                    .width(240).height(160).id("panel")
                    .motionLaw(.eased(.milliseconds(200), curve: .linear))
            }
            defer { host.finish() }
            let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
            func settle() {
                host.runtime.pump.turn()
                panel.window?.contentView?.layoutSubtreeIfNeeded()
                _ = host.runtime.frames.reportLaidOut()
            }
            settle()
            let content = try XCTUnwrap(host.viewForTesting(id: .named("content")))
            spacing.wrappedValue = 40
            if ignoringTheFoot { foot.wrappedValue = true }
            settle()
            var seen = [content.convert(content.bounds, to: panel).minY]
            for _ in 1...5 {
                now += 40
                host.advanceAnimationsForTesting()
                settle()
                seen.append(content.convert(content.bounds, to: panel).minY)
            }
            return seen
        }
        let alone = try travel(ignoringTheFoot: false)
        XCTAssertGreaterThan(alone[1], alone[0] + 1, "the spacing alone travels the content: \(alone)")
        XCTAssertEqual(try travel(ignoringTheFoot: true), alone, "and the foot ignored besides changes none of it")
    }

    /// A PAGE'S CHAIN STANDS ITS BANDS BELOW THE WINDOW'S BARS AND ITS CONTENT UNDER THEM: a heading 35 tall at the
    /// page's content stands below the toolbar, the scroller ignoring the top runs under both, and keeps clear the
    /// toolbar's depth and the heading's at once.
    func testAPagesChainStandsItsBandsBelowTheBarsAndItsContentUnderThem() throws {
        let host = AppKitRuntime.running(reducesMotion: true) {
            VStack { ScrollView { Text("First row").height(500) }.id("scroller") }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                .pageTitle("Notes")
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        let content = try XCTUnwrap(window.contentView)
        host.runtime.pump.turn()
        content.layoutSubtreeIfNeeded()
        let bars = content.safeAreaRect.minY
        XCTAssertGreaterThan(bars, 0, "a toolbar over the page")
        let heading = try XCTUnwrap(host.viewForTesting(id: .named("heading")))
        XCTAssertEqual(heading.convert(heading.bounds, to: content).minY, bars, accuracy: 1, "below the toolbar")
        let native = try XCTUnwrap(host.viewForTesting(id: .named("scroller")))
        let scroll = try XCTUnwrap((native as? NSScrollView) ?? native.subviews.compactMap { $0 as? NSScrollView }.first)
        XCTAssertEqual(scroll.convert(scroll.bounds, to: content).minY, 0, accuracy: 1, "under the toolbar")
        XCTAssertEqual(scroll.contentInsets.top, bars + 35, accuracy: 1, "clear of both at once")
    }

    func testBottomInsetGrowsWithTheHeadersFontAndAddsToThePagesClearance() throws {
        let font = State(wrappedValue: 14.0)
        let host = AppKitRuntime.running(reducesMotion: true) {
            Grid { ScrollView { Text("Document").height(500) }.id("scroller") }
                .ignoresSafeArea(.bottom)
                .safeAreaInset(edge: .bottom) { Text("Footer").font(.size(font.wrappedValue)) }
                .width(240).height(160).id("panel")
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
        panel.frame.size = NSSize(width: 240, height: 160)
        func layOut() {
            host.runtime.pump.turn()
            panel.window?.contentView?.layoutSubtreeIfNeeded()
            panel.layoutSubtreeIfNeeded()
            _ = host.runtime.frames.reportLaidOut()
        }
        layOut()
        let native = try XCTUnwrap(host.viewForTesting(id: .named("scroller")) as? AppKitScrollView)
        let before = native.contentInsets.bottom
        XCTAssertGreaterThan(before, 0)
        font.wrappedValue = 30
        layOut()
        let enlarged = native.contentInsets.bottom
        XCTAssertGreaterThan(enlarged, before)
        native.keepClear(Clearance(top: 0, left: 0, bottom: 11, right: 0))
        XCTAssertEqual(native.contentInsets.bottom, enlarged + 11, accuracy: 1)
    }


    /// AN INSET'S GROUND TAKES ITS WINDOW'S COLOR AS THE APPEARANCE HAS IT NOW: light, dark and light again under one
    /// heading, nothing else changing.
    func testAnInsetsGroundFollowsTheWindowsAppearance() throws {
        let host = AppKitRuntime.running(reducesMotion: true) {
            ZStack { Rectangle().fill(.red) }.ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                .width(240).height(160).id("panel")
        }
        defer { host.finish() }
        let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
        let window = try XCTUnwrap(panel.window)
        window.contentView?.layoutSubtreeIfNeeded()
        let layer = try XCTUnwrap(host.viewForTesting(id: .named("heading"))?.superview as? AppKitZStackView)
        let ground = try XCTUnwrap(layer.insetGround, "still content stands under it")
        for name in [NSAppearance.Name.aqua, .darkAqua, .aqua] {
            let appearance = try XCTUnwrap(NSAppearance(named: name))
            window.appearance = appearance
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            var standing = 0.0
            appearance.performAsCurrentDrawingAppearance {
                standing = Double(window.backgroundColor.usingColorSpace(.sRGB)?.brightnessComponent ?? -1)
            }
            let tint = ground.blur.wash.layer?.backgroundColor.flatMap(NSColor.init(cgColor:))?.usingColorSpace(.sRGB)
            XCTAssertEqual(Double(tint?.brightnessComponent ?? -1), standing, accuracy: 0.05, name.rawValue)
        }
    }

    /// A SIDEBAR VIEW IN A SHEET STANDS ITS DETAIL'S INSET ONCE, in the detail's pane as a window's does: the player at the
    /// sheet's foot, the page down to it.
    func testASidebarViewInASheetStandsItsDetailsInsetOnce() throws {
        let host = AppKitRuntime.running(reducesMotion: true) {
            Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                SidebarView { Text("Menu").pageTitle("Menu") } detail: {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        ZStack { Rectangle().fill(.red) }.id("page").pageTitle("Page")
                    } destination: { _ in Text("Pushed") }
                    .safeAreaInset(edge: .bottom) { Rectangle().fill(.blue).height(60).id("player") }
                }
            }
        }
        defer { host.finish() }
        let sheet = try XCTUnwrap(host.windowsForTesting.first?.modalsForTesting.first?.window)
        let content = try XCTUnwrap(sheet.contentView)
        func place(_ id: String) throws -> NSRect {
            let view = try XCTUnwrap(host.viewForTesting(id: .named(id)))
            return view.convert(view.bounds, to: content)
        }
        for pass in 1...3 {
            host.runtime.pump.turn()
            content.needsLayout = true
            sheet.layoutIfNeeded()
            XCTAssertEqual(try place("player").maxY, content.bounds.maxY, accuracy: 1, "pass \(pass): at the sheet's foot")
            XCTAssertEqual(try place("page").maxY, try place("player").minY, accuracy: 1, "pass \(pass): the page to it")
        }
    }
}
#endif
