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
                            ItemsView(0..<40) { n in Text("Item \(n)").height(30) }.id("scroller")
                        } else {
                            ScrollView { Text("Document").height(900) }.id("scroller")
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
            try s.perform(.scroll(to: Point(x: 0, y: 80)), on: scroller)
            try s.settle { try s.showsEdge(under: header) }
            s.expect(try s.showsEdge(under: header), true, "the visible rows pass under their header")
            try s.perform(.scroll(to: .zero), on: scroller)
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
