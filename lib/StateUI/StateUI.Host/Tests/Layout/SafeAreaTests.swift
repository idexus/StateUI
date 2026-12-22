// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Where a page's content stands against the window's safe area.
@MainActor
final class SafeAreaTests: XCTestCase {
    private let whole = Rect(x: 0, y: 0, width: 400, height: 800)
    private let safe = Rect(x: 0, y: 60, width: 400, height: 710)

    /// The room content ignoring the safe area on `edges` has, left to right.
    private func room(_ edges: SafeAreaEdges) -> Rect {
        SafeAreaArithmetic.room(safe: safe, whole: whole, edges: edges, direction: .leftToRight)
    }

    /// Content ignoring the safe area on no edge stands in it; content ignoring it reaches the window's edge on every
    /// edge it says so.
    func testContentReachesTheWindowsEdgeOnEachEdgeItIgnoresTheSafeAreaOn() {
        XCTAssertEqual(room([]), safe)
        XCTAssertEqual(room(.all), whole)
        XCTAssertEqual(room(.top), Rect(x: 0, y: 0, width: 400, height: 770), "under the top bar alone")
        XCTAssertEqual(room(.vertical), Rect(x: 0, y: 0, width: 400, height: 800), "under both")
    }

    /// The start and the end of the edges a layout says are its direction's: content let under the bars at its
    /// start reaches the window's left edge left to right and its right edge right to left.
    func testContentLetUnderTheBarsAtItsStartReachesTheEdgeItsDirectionStartsFrom() {
        let notched = Rect(x: 40, y: 60, width: 320, height: 710)
        let ltr = SafeAreaArithmetic.room(safe: notched, whole: whole, edges: .start, direction: .leftToRight)
        let rtl = SafeAreaArithmetic.room(safe: notched, whole: whole, edges: .start, direction: .rightToLeft)
        XCTAssertEqual(ltr, Rect(x: 0, y: 60, width: 360, height: 710), "out to the left edge, left to right")
        XCTAssertEqual(rtl, Rect(x: 40, y: 60, width: 360, height: 710), "out to the right edge, right to left")
    }

    /// A scroller let under the bars keeps clear what they take on each edge it reaches under - the top bar's depth
    /// at its start, the strip's at its end - so its first and last rows scroll out from under them; one standing
    /// clear of the bars keeps nothing.
    func testAScrollerUnderTheBarsKeepsItsFirstAndLastRowsClear() {
        let under = room(.all)
        XCTAssertEqual(SafeAreaArithmetic.clearance(room: under, safe: safe), Clearance(top: 60, left: 0, bottom: 30, right: 0))
        XCTAssertEqual(SafeAreaArithmetic.clearance(room: safe, safe: safe), .none, "clear of the bars")
        XCTAssertEqual(SafeAreaArithmetic.clearance(room: room(.top), safe: safe), Clearance(top: 60, left: 0, bottom: 0, right: 0))
    }

    /// A bar standing beside its page takes what stands over its own edge - reaching under it, its content clear of
    /// it and of the sides - and leaves the page the rest.
    func testABarBesideItsPageTakesItsEdgeAndLeavesThePageTheRest() {
        let over = Clearance(top: 24, left: 8, bottom: 48, right: 0)
        XCTAssertEqual(over.underABarAtTheTop.bar, Clearance(top: 24, left: 8, bottom: 0, right: 0))
        XCTAssertEqual(over.underABarAtTheTop.page, Clearance(top: 0, left: 8, bottom: 48, right: 0))
        XCTAssertEqual(over.overABarAtTheBottom.bar, Clearance(top: 0, left: 8, bottom: 48, right: 0))
        XCTAssertEqual(over.overABarAtTheBottom.page, Clearance(top: 24, left: 8, bottom: 0, right: 0))
    }

    /// A scroller keeping its start clear says where it stands from its first row clear of the bars: its toolkit's
    /// offset with the start's clearance added, and the toolkit's offset for one the tree writes less it.
    func testAScrollersOffsetCountsFromItsFirstRowClearOfTheBars() {
        let clear = Clearance(top: 60, left: 20, bottom: 30, right: 0)
        XCTAssertEqual(SafeAreaArithmetic.offset(native: Point(x: -20, y: -60), clearance: clear), Point(x: 0, y: 0))
        XCTAssertEqual(SafeAreaArithmetic.native(offset: Point(x: 0, y: 100), clearance: clear), Point(x: -20, y: 40))
        XCTAssertEqual(SafeAreaArithmetic.offset(native: Point(x: 5, y: 7), clearance: .none), Point(x: 5, y: 7))
    }

    /// A scroller whose toolkit keeps nothing clear pads its document: the author's padding with the depth kept clear
    /// added on each edge, the start and the end its direction's.
    func testAScrollerPadsItsDocumentWithWhatItKeepsClear() {
        let clear = Clearance(top: 60, left: 20, bottom: 30, right: 4)
        let padding = Insets(start: 1, top: 2, end: 3, bottom: 5)
        XCTAssertEqual(
            SafeAreaArithmetic.padding(padding, keeping: clear, direction: .leftToRight),
            Insets(start: 21, top: 62, end: 7, bottom: 35))
        XCTAssertEqual(
            SafeAreaArithmetic.padding(padding, keeping: clear, direction: .rightToLeft),
            Insets(start: 5, top: 62, end: 23, bottom: 35), "right to left, the start is the right edge")
        XCTAssertEqual(SafeAreaArithmetic.padding(padding, keeping: .none, direction: .leftToRight), padding)
    }

    /// A page's scroller is its content when that scrolls - a ScrollView, or an ItemsView's collection - or the
    /// scroller its content holds alone; content holding more than one view has none.
    @MainActor
    func testAPagesScrollerIsTheOneItsContentHoldsAlone() {
        for scroller in [NodeType.scrollView, .itemsView] {
            let runtime = HostRuntime.still()
            runtime.tree.apply(Self.layout(["rows"], scroller: scroller), complete: true)
            XCTAssertEqual(runtime.tree.root?.pageScroller?.id, .named("rows"), "the \(scroller) its layout holds alone")

            runtime.tree.apply(Self.layout(["rows", "foot"], scroller: scroller), complete: true)
            XCTAssertNil(runtime.tree.root?.pageScroller, "a layout holding two views holds no page's scroller")
        }
    }

    /// A room seeks its scroller through its content and each view down from it a layout holds alone - views whose
    /// children may change the scroller - and through no view beside another, nor the scroller's own.
    @MainActor
    func testARoomSeeksItsScrollerThroughTheViewsALayoutHoldsAlone() throws {
        let runtime = HostRuntime.still()
        let inner = Self.layout(["rows", "foot"], scroller: .itemsView, id: "inner")
        var outer = HostPatch(id: .named("outer"), type: .stack)
        outer.children = .arranged([inner])
        var page = HostPatch(id: .named("page"), type: .page)
        page.children = .arranged([outer])
        runtime.tree.apply(page, complete: true)
        let room = try XCTUnwrap(runtime.tree.root)
        let seeking = { (name: String) in room.first(id: .named(name))?.roomSeekingScroller }

        XCTAssertTrue(seeking("outer") === room, "the room's content")
        XCTAssertTrue(seeking("inner") === room, "a layout its content holds alone")
        XCTAssertNil(seeking("rows"), "a view beside another")
        XCTAssertNil(room.roomSeekingScroller, "the room, which no room holds")

        outer.children = .arranged([Self.layout(["rows"], scroller: .itemsView)])
        page.children = .arranged([outer])
        runtime.tree.apply(page, complete: true)
        XCTAssertTrue(seeking("stack") === room, "the scroller's layout")
        XCTAssertNil(seeking("rows"), "the scroller, whose children change no scroller")
    }

    /// AN EDGE IS READ IN THE DIRECTION OF THE VIEW SAYING IT: content laid out right to left ignoring its start lets
    /// a page laid out left to right under its end, the right; the same content laid out left to right, its start.
    @MainActor
    func testAnEdgeIsReadInTheDirectionOfTheViewSayingIt() throws {
        let bench = LayoutBench()
        for (direction, edge) in [(LayoutDirection.rightToLeft, SafeAreaEdges.end), (.leftToRight, .start)] {
            bench.mounted { VStack { Text("Row") }.ignoresSafeArea(.start).layoutDirection(direction).node }
            XCTAssertEqual(bench.element(.page)?.contentIgnoresSafeArea, edge, "content laid out \(direction)")
        }
    }

    /// A view wrapping its content - an identity scope, an inset - is a path to it: the room finds the scroller and
    /// the edges its content ignores through it, never in its parking place or its layer.
    @MainActor
    func testARoomFindsItsContentThroughTheViewsWrappingIt() throws {
        let bench = LayoutBench()
        bench.mounted {
            VStack { ScrollView { Text("Row") } }.ignoresSafeArea(.top).identityScope(keeping: [1]).node
        }
        let scoped = try XCTUnwrap(bench.element(.page))
        XCTAssertEqual(scoped.pageScroller?.type, .scrollView, "the scroller through the identity scope")
        XCTAssertEqual(scoped.contentIgnoresSafeArea, [.top], "the edges its content ignores")

        bench.mounted {
            VStack { ScrollView { Text("Row") } }.ignoresSafeArea(.top).safeAreaInset(edge: .bottom) { Text("Composer") }
                .node
        }
        XCTAssertEqual(bench.element(.page)?.pageScroller?.type, .scrollView, "the scroller through the inset")

        bench.mounted { Text("Body").safeAreaInset(edge: .bottom) { ScrollView { Text("Chip") } }.node }
        XCTAssertNil(bench.element(.page)?.pageScroller, "never a scroller standing in the inset's layer")
    }

    /// Only a view saying it wraps its content is a path to it: a ZStack holding two views, one hidden, is no path.
    @MainActor
    func testOnlyAViewWrappingItsContentIsAPathToIt() throws {
        for wraps in [true, false] {
            let runtime = HostRuntime.still()
            var parking = HostPatch(id: .named("parking"), type: .zStack)
            parking.properties[.isVisible] = .bool(false)
            var scope = HostPatch(id: .named("scope"), type: .zStack)
            scope.wrapsContent = wraps
            scope.children = .arranged([Self.layout(["rows"], scroller: .itemsView), parking])
            var page = HostPatch(id: .named("page"), type: .page)
            page.children = .arranged([scope])
            runtime.tree.apply(page, complete: true)
            let room = try XCTUnwrap(runtime.tree.root)
            XCTAssertEqual(room.pageScroller?.id, wraps ? .named("rows") : nil, "wrapping: \(wraps)")
            XCTAssertTrue(room.first(id: .named("stack"))?.roomSeekingScroller === (wraps ? room : nil),
                          "its content seeks the room's scroller, wrapping: \(wraps)")
        }
    }

    /// A VIEW TURNING INTO A WRAPPER, OR OUT OF ONE, SAYS SO TO ITS ROOM: the room's content path moved, and the
    /// room seeks its scroller again.
    @MainActor
    func testChangingTheContentRoleInvalidatesTheRoom() throws {
        let runtime = HostRuntime.still()
        var wrapper = HostPatch(id: .named("scope"), type: .zStack)
        wrapper.children = .arranged([Self.layout(["rows"], scroller: .itemsView), HostPatch(id: .named("other"), type: .text)])
        var page = HostPatch(id: .named("page"), type: .page)
        page.children = .arranged([wrapper])
        runtime.tree.apply(page, complete: true)
        let room = try XCTUnwrap(runtime.tree.root)
        let held = try XCTUnwrap(room.first(id: .named("scope")))
        let native = try XCTUnwrap(held.native as? NoView)
        native.appliedChanges = []
        XCTAssertNil(room.pageScroller)

        var role = HostPatch(id: held.id, type: held.type)
        role.wrapsContent = true
        var patch = HostPatch(id: room.id, type: room.type)
        patch.children = .changed([role])
        runtime.tree.apply(patch, complete: false)
        XCTAssertEqual(room.pageScroller?.id, .named("rows"))
        XCTAssertTrue(room.childrenNeedArranging || !native.appliedChanges.isEmpty, "the room is told")
    }

    /// AN OLD GRID INSET TAKES THE EDGES ITS CONTENT IGNORES THROUGH A SCOPE: its content runs under the header.
    @MainActor
    func testTheGridInsetHonorsEdgesThroughAScope() throws {
        let bench = LayoutBench()
        bench.mounted {
            VStack { ScrollView { Text("Row") } }.ignoresSafeArea(.top).identityScope(keeping: [1])
                .safeAreaInset(.top) { Text("Header") }
                .node
        }
        let grid = try XCTUnwrap(bench.element(.grid))
        let content = try XCTUnwrap(grid.insetContent)
        XCTAssertEqual(content.contentIgnoresSafeArea, [.top])
        XCTAssertEqual(content.layoutValues.row, 0)
        XCTAssertEqual(content.layoutValues.rowSpan, 2)
    }

    /// A stack named `id` holding a `scroller` for the first name and text for the rest.
    private static func layout(_ names: [String], scroller: NodeType, id: String = "stack") -> HostPatch {
        var stack = HostPatch(id: .named(id), type: .stack)
        stack.children = .arranged(names.enumerated().map { index, name in
            HostPatch(id: .named(name), type: index == 0 ? scroller : .text)
        })
        return stack
    }
}
