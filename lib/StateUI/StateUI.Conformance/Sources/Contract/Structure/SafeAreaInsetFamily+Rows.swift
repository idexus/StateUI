// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension SafeAreaInsetFamily {
    /// In a panel, no page's own content: rows running under an inset rest clear of it, pass under it as they scroll -
    /// the inset showing their edge - and stand below an inset grown, once let out from under it.
    @MainActor
    static func keepsClear(list: Bool) -> ConformanceCase {
        let kind = list ? "ItemsView" : "ScrollView"
        return ConformanceCase("rowsOfA\(kind)KeepClearOfAnInsetTheyRunUnder", proves: [
            VerdictSubject(SafeAreaInsetContract.self), VerdictSubject(SafeAreaInsetContract.edge),
        ]) { s in
            let under = State(wrappedValue: false)
            let headerHeight = State(wrappedValue: 30.0)
            let rooms = Received<Rect>()
            s.start(reducesMotion: true) {
                VStack {
                    Grid {
                        if list {
                            ItemsView(0..<40) { n in VStack { Text("Item \(n)").height(30).id("row \(n)") } }.id("scroller")
                        } else {
                            ScrollView { Text("Document").height(900).id("row 0") }.id("scroller")
                        }
                    }
                    .ignoresSafeArea(under.wrappedValue ? .top : [])
                    .samples(\.layoutFrame[in: .global]) { rooms.values.append($0) }
                    .safeAreaInset(edge: .top) { Text("Header").height(headerHeight.wrappedValue).id("header") }
                    .width(240).height(160)
                }
            }
            @MainActor func expectHeight(_ height: Double, _ message: String) {
                s.settle { rooms.values.last.map { abs($0.height - height) <= 0.5 } == true }
                s.expect(rooms.values.last?.height, height, within: 0.5, message)
            }
            expectHeight(130, "the inset at the height its header asked")
            let below = rooms.values.last?.y ?? 0
            under.wrappedValue = true
            expectHeight(160, "the content occupies the full height below the overlay")
            s.expect(rooms.values.last?.y, below - 30, "the scrollable view reaches the panel's top")
            let (scroller, header) = (try s.element("scroller"), try s.element("header"))
            // The first row at rest stands on the header's foot, clear of it.
            let clear = { () throws -> Double in
                let (row, over) = (try s.place(of: s.element("row 0")), try s.place(of: header))
                return row.y - over.y - over.height
            }
            s.settle { (try? clear()).map { abs($0) < 1 } == true }
            s.expect(try clear(), 0, within: 1, "the first row rests clear of its header")
            try s.perform(.scroll(to: Point(x: 0, y: 80)), on: scroller)
            try s.settle { try s.showsEdge(under: header) }
            s.expect(try s.showsEdge(under: header), true, "the visible rows pass under their header")
            try s.perform(.scroll(to: .zero), on: scroller)
            try s.settle { try !s.showsEdge(under: header) }
            s.expect(try s.showsEdge(under: header), false, "the header's edge gone at the document's start")
            s.expect(try clear(), 0, within: 1, "and the first row clear of it again")
            under.wrappedValue = false
            headerHeight.wrappedValue = 41
            expectHeight(119, "the changed header reserves its new height once")
        }
    }
}

extension SafeAreaInsetFamily {
    /// Content turned under its header and back keeps its first row where it stood on every frame: where the content
    /// stands and what its scroller keeps clear of the header turn together, at once.
    @MainActor
    static var stillAsItTurns: ConformanceCase {
        ConformanceCase("aRowStandsStillAsItsContentTurnsUnderItsHeader", proves: [
            VerdictSubject(SafeAreaInsetContract.edge),
        ]) { s in
            let clock = DriverClock()
            let under = State(wrappedValue: false)
            s.start(clock: clock) {
                VStack {
                    Grid {
                        ScrollView { Text("First row").height(900).id("row") }
                    }
                    .ignoresSafeArea(under.wrappedValue ? .top : [])
                    .safeAreaInset(edge: .top) { Text("Header").height(30) }
                    .width(240).height(160)
                    .alignment(horizontal: .start, vertical: .top)
                }
            }
            let row = try s.element("row")
            s.frames(of: clock, until: 200)
            s.settle { (try? s.place(of: row).y).map { $0 > 0 } == true }
            let still = try s.place(of: row).y
            var time = 200.0
            for turn in [true, false] {
                under.wrappedValue = turn
                s.turn()
                var seen = [try s.place(of: row).y]
                for _ in 0..<8 {
                    time += 40
                    s.frames(of: clock, until: time)
                    seen.append(try s.place(of: row).y)
                }
                s.expect(seen.allSatisfy { abs($0 - still) <= 1 }, true,
                         "the first row stands still as the content turns \(turn ? "under" : "clear"): \(seen)")
            }
        }
    }
}

extension SafeAreaInsetFamily {
    /// A scroller as tall as its content in a room running under a foot: the content shortened until it ends above
    /// the foot, the scroller is as tall as one that was never longer - what it kept clear is no part of its size.
    @MainActor
    static var asTallAsItsContent: ConformanceCase {
        ConformanceCase("aScrollersSizeIsItsContentsWhateverItKeptClear", proves: [
            VerdictSubject(SafeAreaInsetContract.edge),
        ]) { s in
            let height = State(wrappedValue: 600.0)
            s.start(reducesMotion: true) {
                VStack {
                    ScrollView { Rectangle().fill(.red).width(200).height(height.wrappedValue) }.id("scroller")
                }
                .alignment(vertical: .top)
                .ignoresSafeArea(.bottom)
                .safeAreaInset(edge: .bottom) { Rectangle().fill(.blue).height(30).id("foot") }
                .width(300).height(180).id("panel")
            }
            let tall = { () throws -> Double in try s.place(of: s.element("scroller")).height }
            for content in [600.0, 150, 100, 600, 100] {
                height.wrappedValue = content
                try s.settle { try abs(tall() - content) < 1 }
                s.expect(try tall(), content, within: 1, "the scroller of content \(content) tall")
            }
        }
    }
}

extension SafeAreaInsetFamily {
    /// A panel leaving by an effect, its rows let under its header: it is drawn as it stood until it is gone - its
    /// first row clear of the header still - and then nothing holds it.
    @MainActor
    static var stillAsItLeaves: ConformanceCase {
        ConformanceCase("aLeavingPanelsRowsStandWhereTheyStood", proves: [
            VerdictSubject(SafeAreaInsetContract.self),
        ], needs: [VerdictSubject(ViewContract.transition, on: "Grid")]) { s in
            let clock = DriverClock()
            let shown = State(wrappedValue: true)
            s.start(clock: clock) {
                VStack {
                    if shown.wrappedValue {
                        Grid { ScrollView { Text("First row").height(900).id("row") }.id("rows") }
                            .ignoresSafeArea(.top)
                            .safeAreaInset(edge: .top) { Text("Header").height(30).id("header") }
                            .width(240).height(160)
                            .transition(Transition(enter: .identity, exit: .opacity))
                            .motionLaw(.eased(.milliseconds(600), curve: .linear))
                            .id("panel")
                    }
                    Text("Beside").id("beside")
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            s.frames(of: clock, until: 200)
            let (panel, row, header) = (try s.element("panel"), try s.element("row"), try s.element("header"))
            let clear = { () throws -> Double in try s.place(of: row).y - s.place(of: header).y }
            s.settle { (try? clear()).map { abs($0 - 30) < 1 } == true }
            s.expect(try clear(), 30, within: 1, "the first row clear of its header")
            try s.perform(.scroll(to: Point(x: 0, y: 80)), on: s.element("rows"))
            try s.settle { try s.showsEdge(under: header) && abs(clear() + 50) < 1 }
            s.expect(try s.showsEdge(under: header), true, "the rows under the header, their edge shown")

            shown.wrappedValue = false
            s.settle { panel.lifecycle != .active }
            guard panel.lifecycle != .released else { return s.fail("the panel left at once, its exit not drawn") }
            for time in [300.0, 500] {
                s.frames(of: clock, until: time)
                s.expect(try clear(), -50, within: 1, "where it was scrolled to as the panel fades, at \(time)")
                s.expect(try s.showsEdge(under: header), true, "their edge still, at \(time)")
            }
            s.frames(of: clock, until: 1_400)
            s.settle { panel.lifecycle == .released && row.lifecycle == .released }
            s.expect(row.lifecycle == .released, true, "let go of once it is gone")
        }
    }
}
