// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An item whose own size turns where it stands: the list makes room for it as it is now.
extension ItemsViewFamily {
    @MainActor static var itemSizes: [ConformanceCase] {
        [
            listFollowsItsItems, listFollowsItsHeader, headerTurnedOutOfSight, headAndFootTurnWithTheItems,
            gridRowsFollowTheirItems, gridKeepsItsRowsAsItsFirstItemHides, noEndIsHeardBeforeItsItemsAreMeasured,
            noEndIsHeardAsAGridTurnsIntoAList, endIsHeardWithTheLastItemsHidden,
        ]
    }

    /// A list's items stand one after another by the size each says of itself, as that turns: said by the body, tied to
    /// a state, and none where the item is hidden.
    @MainActor private static var listFollowsItsItems: ConformanceCase {
        ConformanceCase("aListMakesRoomForAnItemAsItsOwnSizeTurns", proves: [
            VerdictSubject(ItemsViewContract.itemsLayout),
        ]) { s in
            let said = State(wrappedValue: 40.0), tied = State(wrappedValue: 40.0), shown = State(wrappedValue: true)
            s.start(reducesMotion: true) {
                let height = said.wrappedValue, isShown = shown.wrappedValue
                return VStack {
                    ItemsView(0..<4) { each in
                        if each == 1 {
                            Text("Item 1").height(tied.projectedValue)
                        } else {
                            Text("Item \(each)").height(each == 0 ? height : 40).isVisible(each != 2 || isShown)
                        }
                    }
                    .id("list").width(300).height(400)
                }
            }
            /// How far below the first item another stands.
            let below = { (each: Int) -> Double? in
                guard let first = try? s.place(of: item(0, in: s)), let place = try? s.place(of: item(each, in: s))
                else { return nil }
                return place.y - first.y
            }
            @MainActor func expect(_ places: [Double], _ then: String) {
                // A hidden item stands nowhere: only the ones after it are read.
                let read = zip([1, 2, 3], places).filter { each, _ in each != 2 || shown.wrappedValue }
                s.settle { read.allSatisfy { each, place in below(each).map { abs($0 - place) <= 1 } ?? false } }
                for (each, place) in read {
                    s.expect(below(each), place, within: 1, "\(then): where item \(each) stands")
                }
            }
            expect([40, 80, 120], "as made")
            said.wrappedValue = 90
            expect([90, 130, 170], "the first grown by the body")
            tied.wrappedValue = 70
            expect([90, 160, 200], "the second grown by its state")
            said.wrappedValue = 30
            tied.wrappedValue = 20
            expect([30, 50, 90], "both shrunk")
            shown.wrappedValue = false
            expect([30, 50, 50], "the third hidden")
            shown.wrappedValue = true
            expect([30, 50, 90], "the third shown again")
        }
    }

    /// A list's items stand under what heads them as tall as it is now - the list's header or its section's - whether
    /// its own size turned or a part's inside it.
    @MainActor private static var listFollowsItsHeader: ConformanceCase {
        ConformanceCase("aListMakesRoomForItsHeaderAsItsSizeTurns", proves: [
            VerdictSubject(ItemsViewContract.itemsLayout),
        ]) { s in
            for (of, inside) in [("the list's", false), ("the list's", true), ("a section's", false), ("a section's", true)] {
                let tall = State(wrappedValue: 40.0)
                s.start(reducesMotion: true) {
                    let head = Head(height: tall.wrappedValue, inside: inside)
                    return VStack {
                        if of == "the list's" {
                            ItemsView(0..<4) { Text("Item \($0)").height(40) }
                                .header { head }
                                .id("list").width(300).height(400)
                        } else {
                            ItemsView(sections: [
                                ItemsSection(0..<4) { Text("Item \($0)").height(40) }.header { head },
                            ])
                            .id("list").width(300).height(400)
                        }
                    }
                }
                /// How far below the list's top its first item stands.
                let under = { () -> Double? in
                    guard let list = try? s.place(of: s.element("list")), let first = try? s.place(of: item(0, in: s))
                    else { return nil }
                    return first.y - list.y
                }
                for (said, height) in [("as made", 40.0), ("grown", 90), ("shrunk", 30)] {
                    tall.wrappedValue = height
                    s.settle { under().map { abs($0 - height) <= 1 } ?? false }
                    s.expect(under(), height, within: 1, "\(of), \(inside ? "a part" : "itself") \(said): where the first item stands")
                }
            }
        }
    }

    /// A list's header that turned out of sight stands as tall as it is now once it is back.
    @MainActor private static var headerTurnedOutOfSight: ConformanceCase {
        ConformanceCase("aHeaderTurnedOutOfSightStandsAsItIsNow", proves: [
            VerdictSubject(ItemsViewContract.itemsLayout),
        ]) { s in
            let tall = State(wrappedValue: 40.0)
            s.start(reducesMotion: true) {
                let height = tall.wrappedValue
                return VStack {
                    ItemsView(0..<100) { Text("Item \($0)").height(40) }
                        .header { Text("Head").height(height) }
                        .id("list").width(300).height(400)
                }
            }
            /// Where the header stands, and the first item under it: read against each other, since a list scrolled by an
            /// amount over rows it has not measured stands near where it was sent.
            let head = { () -> Rect? in try? s.place(of: header(in: s)) }
            let under = { () -> Double? in
                guard let head = head(), let first = try? s.place(of: item(0, in: s)) else { return nil }
                return first.y - head.y
            }
            s.settle { under().map { abs($0 - 40) <= 1 } ?? false }
            s.expect(under(), 40, within: 1, "as made: where the first item stands under the header")
            let list = try s.place(of: s.element("list"))
            try s.perform(.scroll(to: Point(x: 0, y: 2_000)), on: s.element("list"))
            s.settle { head().map { $0.y + $0.height < list.y } ?? true }
            tall.wrappedValue = 90
            for _ in 0..<5 { s.turn() }
            try s.perform(.scroll(to: Point(x: 0, y: 0)), on: s.element("list"))
            s.settle { under().map { abs($0 - 90) <= 1 } ?? false }
            s.expect(under(), 90, within: 1, "turned out of sight: where the first item stands under the header")
        }
    }

    /// A section's header, its items and its footer, turning in one write, each stand as tall as they are now.
    @MainActor private static var headAndFootTurnWithTheItems: ConformanceCase {
        ConformanceCase("aListsHeadItsItemsAndItsFootTurnTogether", proves: [
            VerdictSubject(ItemsViewContract.itemsLayout),
        ]) { s in
            let large = State(wrappedValue: false)
            s.start(reducesMotion: true) {
                let isLarge = large.wrappedValue
                return VStack {
                    ItemsView(sections: [
                        ItemsSection([0, 1]) { Text("Item \($0)").height(isLarge ? 60 : 40) }
                            .id("first")
                            .header { Text("Head").height(isLarge ? 90 : 40) }
                            .footer { Text("Foot").height(isLarge ? 70 : 30) },
                        ItemsSection([2, 3]) { Text("Item \($0)").height(isLarge ? 60 : 40) }.id("second"),
                    ])
                    .id("list").width(300).height(400)
                }
            }
            /// Where the first item stands from the list's top, the second from the first, and the third, past the
            /// footer, from the second.
            let stand = { () -> [Double]? in
                guard let list = try? s.place(of: s.element("list")) else { return nil }
                let tops = (0..<3).compactMap { each in (try? s.place(of: item(each, in: s)))?.y }
                return tops.count == 3 ? [tops[0] - list.y, tops[1] - tops[0], tops[2] - tops[1]] : nil
            }
            let turns: [(said: String, large: Bool, stand: [Double])] = [
                ("as made", false, [40, 40, 70]), ("larger", true, [90, 60, 130]), ("smaller again", false, [40, 40, 70]),
            ]
            for turn in turns {
                large.wrappedValue = turn.large
                s.settle { stand().map { zip($0, turn.stand).allSatisfy { abs($0 - $1) <= 1 } } ?? false }
                for (index, part) in ["the first item under the header", "one item from the next", "an item past the footer"].enumerated() {
                    s.expect(stand()?[index], turn.stand[index], within: 1, "\(turn.said): \(part)")
                }
            }
        }
    }

    /// A grid's rows stand as far apart as its items are tall, wherever it is scrolled as they grow and shrink.
    @MainActor private static var gridRowsFollowTheirItems: ConformanceCase {
        ConformanceCase("aGridsRowsFollowTheirItemsWhereverItIsScrolled", proves: [
            VerdictSubject(ItemsViewContract.itemsLayout),
        ], needs: [VerdictSubject(ItemsViewContract.scrollTo)]) { s in
            let tall = State(wrappedValue: 44.0)
            let handle = Control<ItemsView<Int>>()
            s.start(reducesMotion: true) {
                let height = tall.wrappedValue
                return VStack {
                    ItemsView(0..<200) { Text("Item \($0)").height(height) }
                        .layout(.grid(minimumItemWidth: 90, spacing: 0))
                        .control(handle).id("list").width(300).height(220)
                    Button("To the hundredth", policy: .ignoreWhileRunning) { try await handle.scroll(to: 100, alignment: .center) }
                        .id("go")
                }
            }
            s.settle { (try? item(0, in: s)) != nil }
            /// How far the first row in view stands from the next.
            let apart = { () -> Double? in
                guard let list = try? s.place(of: s.element("list")) else { return nil }
                let tops = (0..<200).compactMap { each in (try? s.place(of: item(each, in: s)))?.y.rounded() }
                let rows = Set(tops.filter { $0 > list.y - 1 && $0 < list.y + list.height }).sorted()
                return rows.count > 1 ? rows[1] - rows[0] : nil
            }
            try s.perform(.activate, on: s.element("go"))
            s.settle { (try? item(100, in: s)) != nil && apart() == 44 }
            for (said, height) in [("grown", 80.0), ("shrunk", 30)] {
                tall.wrappedValue = height
                s.settle { apart() == height }
                s.expect(apart(), height, within: 1, "\(said): how far one row stands from the next")
            }
        }
    }

    /// A grid stands its rows by the items that take room: its first item hidden, the others stand as tall as they are.
    @MainActor private static var gridKeepsItsRowsAsItsFirstItemHides: ConformanceCase {
        ConformanceCase("aGridKeepsItsRowsAsItsFirstItemHides", proves: [
            VerdictSubject(ItemsViewContract.itemsLayout),
        ]) { s in
            let hidden = State(wrappedValue: false)
            s.start(reducesMotion: true) {
                let isHidden = hidden.wrappedValue
                return VStack {
                    ItemsView(0..<30) { each in
                        // The others grow as the first goes, which says the grid was laid out since.
                        Text("Item \(each)").height(isHidden ? 60 : 44).isVisible(each != 0 || !isHidden)
                    }
                    .layout(.grid(minimumItemWidth: 90, spacing: 0)).id("list").width(300).height(220)
                }
            }
            /// How far the fifth item stands from the eighth, under it in three columns.
            let apart = { () -> Double? in
                guard let one = try? s.place(of: item(4, in: s)), let under = try? s.place(of: item(7, in: s)) else { return nil }
                return under.y - one.y
            }
            for (said, turned, height) in [("as made", false, 44.0), ("hidden", true, 60), ("shown again", false, 44)] {
                hidden.wrappedValue = turned
                s.settle { apart() == height }
                s.expect(apart(), height, within: 1, "its first item \(said): how far one row stands from the next")
            }
        }
    }

    /// A list of tall items made anew is short of its end, whatever its platform takes for their height before they are
    /// measured: its end is heard once the user comes to it.
    @MainActor private static var noEndIsHeardBeforeItsItemsAreMeasured: ConformanceCase {
        ConformanceCase("noEndIsHeardBeforeAListsItemsAreMeasured", proves: [
            VerdictSubject(ItemsViewContract.endReached),
        ]) { s in
            for (layout, shows) in [(ItemsLayout.list(), [0, 1]), (.grid(minimumItemWidth: 140), [0, 1, 2, 3])] {
                let reached = State(wrappedValue: 0), seen = State<[Int]>(wrappedValue: [])
                s.start(reducesMotion: true) {
                    VStack {
                        ItemsView(0..<9) { Text("Item \($0)").height(300) }
                            .layout(layout)
                            .onEndReached { reached.wrappedValue += 1 }
                            .onVisibleItemsChanged { seen.wrappedValue = $0 }
                            .id("list").width(300).height(400)
                    }
                }
                // What the user sees is told on the frames that would tell the end: the list stands as it is.
                s.settle { seen.wrappedValue == shows }
                s.expect(seen.wrappedValue, shows, "\(layout): what the user sees")
                for _ in 0..<5 { s.turn() }
                s.expect(reached.wrappedValue, 0, "\(layout): the last of nine far out of sight")

                for _ in 0..<12 {
                    guard reached.wrappedValue == 0 else { break }
                    try s.perform(.scroll(to: Point(x: 0, y: 100_000)), on: s.element("list"))
                    let before = seen.wrappedValue
                    s.settle { reached.wrappedValue == 1 || seen.wrappedValue != before }
                }
                s.expect(reached.wrappedValue, 1, "\(layout): its end, once the user is there")
            }
        }
    }

    /// A grid of tall items turned into a list by the program, its last row out of sight, tells no end.
    @MainActor private static var noEndIsHeardAsAGridTurnsIntoAList: ConformanceCase {
        ConformanceCase("noEndIsHeardAsAGridTurnsIntoAList", proves: [
            VerdictSubject(ItemsViewContract.endReached),
        ]) { s in
            let grid = State(wrappedValue: true), reached = State(wrappedValue: 0), seen = State<[Int]>(wrappedValue: [])
            s.start(reducesMotion: true) {
                VStack {
                    ItemsView(0..<30) { Text("Item \($0)").height(400) }
                        .layout(grid.wrappedValue ? .grid(minimumItemWidth: 90) : .list())
                        .onEndReached { reached.wrappedValue += 1 }
                        .onVisibleItemsChanged { seen.wrappedValue = $0 }
                        .id("list").width(300).height(400)
                }
            }
            s.settle { seen.wrappedValue == [0, 1, 2] }
            for step in 1...7 {
                try s.perform(.scroll(to: Point(x: 0, y: Double(step) * 400 + 50)), on: s.element("list"))
                s.settle { seen.wrappedValue == Array(step * 3..<step * 3 + 6) }
            }
            s.expect(seen.wrappedValue, Array(21..<27), "two rows, the last of them the ninth of ten")
            s.expect(reached.wrappedValue, 0, "the last of ten rows out of sight")
            grid.wrappedValue = false
            s.settle { (1...2).contains(seen.wrappedValue.count) }
            s.expect((1...2).contains(seen.wrappedValue.count), true, "a list now: \(seen.wrappedValue)")
            for _ in 0..<5 { s.turn() }
            s.expect(reached.wrappedValue, 0, "a list now, its last items out of sight")
        }
    }

    /// A list whose last items are hidden ends by the last the user can see: its end is heard there, once.
    @MainActor private static var endIsHeardWithTheLastItemsHidden: ConformanceCase {
        ConformanceCase("theEndIsHeardWithTheLastItemsHidden", proves: [
            VerdictSubject(ItemsViewContract.endReached),
        ], needs: [VerdictSubject(ItemsViewContract.scrollTo), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            for layout in [ItemsLayout.list(), .grid(minimumItemWidth: 140)] {
                let reached = State(wrappedValue: 0), seen = State<[Int]>(wrappedValue: [])
                s.start(reducesMotion: true) {
                    VStack {
                        ItemsView(0..<30) { Text("Item \($0)").height(60).isVisible($0 < 28) }
                            .layout(layout)
                            .onEndReached { reached.wrappedValue += 1 }
                            .onVisibleItemsChanged { seen.wrappedValue = $0 }
                            .id("list").width(300).height(400)
                    }
                }
                s.settle { seen.wrappedValue.first == 0 }
                for _ in 0..<5 { s.turn() }
                s.expect(reached.wrappedValue, 0, "\(layout): far from its end")
                // To the end the list has now, which moves as the items on the way are measured, until the last shown is there.
                for _ in 0..<12 {
                    try s.perform(.scroll(to: Point(x: 0, y: 100_000)), on: s.element("list"))
                    for _ in 0..<5 { s.turn() }
                    guard reached.wrappedValue == 0 else { break }
                }
                s.settle { reached.wrappedValue > 0 && seen.wrappedValue.contains(27) }
                for _ in 0..<5 { s.turn() }
                s.expect(reached.wrappedValue, 1, "\(layout): the last shown in view, \(seen.wrappedValue)")
            }

            // Brought by the program to its last shown item, no further: nothing is left to scroll to, so it is the end.
            let handle = Control<ItemsView<Int>>(), reached = State(wrappedValue: 0)
            s.start(reducesMotion: true) {
                VStack {
                    ItemsView(0..<30) { Text("Item \($0)").height(60).isVisible($0 < 28) }
                        .onEndReached { reached.wrappedValue += 1 }
                        .control(handle).id("list").width(300).height(400)
                    Button("To the last shown", policy: .ignoreWhileRunning) { try await handle.scroll(to: 27, alignment: .end) }
                        .id("go")
                }
            }
            s.settle { (try? item(0, in: s)) != nil }
            try s.perform(.activate, on: s.element("go"))
            s.settle { reached.wrappedValue > 0 }
            for _ in 0..<5 { s.turn() }
            s.expect(reached.wrappedValue, 1, "brought to the last shown")
        }
    }
}

/// What heads a list or a section: words of a height, or a stack holding them.
private struct Head: View {
    let height: Double
    let inside: Bool

    var body: some View {
        if inside { VStack { Text("Head").height(height) } } else { Text("Head").height(height) }
    }
}
