// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ItemsViewContract` on a host: an item far outside what the list holds near is not built; a list lays its items
/// down, a row across and a grid in the columns its width holds; the user's choice - one or many - lands on the
/// state, the program's is shown and heard by nobody; an item opened is heard; the end is heard once as the user nears
/// it; and the list scrolls to an item.
@_spi(Host) public enum ItemsViewFamily: ConformanceFamily {
    public static let name = "ItemsView"

    public static var cases: [ConformanceCase] {
        gridEnds + itemSizes + [
            MemberCases.standsAlone("ItemsView"),
            ConformanceCase("anItemFarOutsideReachIsNotBuilt", proves: [
                VerdictSubject(ItemsViewContract.items), VerdictSubject(ItemsViewContract.itemsReachChanged),
            ]) { s in
                s.start { VStack { numbers().width(300).height(400).id("list") } }

                s.settle { (try? item(0, in: s)) != nil }
                s.expect(try s.held(TextElementContract.text, on: item(0, in: s)), "Item 0")
                s.expect((try? item(999, in: s)) == nil, true, "an item far out of view is not built")
            },
            ConformanceCase("aListLaysItsItemsDown", proves: [VerdictSubject(ItemsViewContract.itemsLayout)]) { s in
                s.start { VStack { numbers().layout(.list(spacing: 6)).width(300).height(400).id("list") } }
                s.settle { (try? item(1, in: s)) != nil }
                let (first, second) = (try s.place(of: item(0, in: s)), try s.place(of: item(1, in: s)))

                s.expect(second.x, first.x, within: 0.5, "one under another")
                s.expect(second.y, first.y + first.height + 6, within: 0.5, "six apart")
                s.expect(first.width, 300, within: 0.5, "each as wide as the list")
            },
            ConformanceCase("aRowLaysItsItemsAcross", proves: [VerdictSubject(ItemsViewContract.itemsLayout)]) { s in
                s.start { VStack { numbers().layout(.row(spacing: 8)).width(300).height(60).id("list") } }
                // The toolkit's scroller may take its bar's room for a moment as it is made: the row is read once
                // its items stand as tall as it.
                s.settle {
                    (try? item(1, in: s)) != nil && ((try? s.place(of: item(0, in: s)))?.height ?? 0) > 59.5
                }
                let (first, second) = (try s.place(of: item(0, in: s)), try s.place(of: item(1, in: s)))

                s.expect(second.y, first.y, within: 0.5, "one beside another")
                s.expect(second.x, first.x + first.width + 8, within: 0.5, "eight apart")
                s.expect(first.height, 60, within: 0.5, "each as tall as the row")
            },
            ConformanceCase("aGridLaysItsItemsInTheColumnsItsWidthHolds", proves: [
                VerdictSubject(ItemsViewContract.itemsLayout),
            ]) { s in
                s.start {
                    VStack {
                        numbers().layout(.grid(minimumItemWidth: 90, spacing: 10)).width(300).height(400).id("list")
                    }
                }
                s.settle { (try? item(3, in: s)) != nil }
                let places = try (0...3).map { try s.place(of: item($0, in: s)) }
                // A third of the width is no whole number of pixels: the toolkit stands each column on whole ones.
                let width = (300.0 - 2 * 10) / 3

                s.expect(places[1].y, places[0].y, within: 0.5, "three columns")
                s.expect(places[2].y, places[0].y, within: 0.5, "three columns")
                s.expect(places[1].x, places[0].x + width + 10, within: 1, "sharing the width, ten apart")
                s.expect(places[3].x, places[0].x, within: 0.5, "the fourth under the first")
                s.expect(places[0].width, width, within: 1)
            },
            ConformanceCase("aGridWhoseWidthChangesLaysItsItemsInTheColumnsItNowHolds", proves: [
                VerdictSubject(ItemsViewContract.itemsLayout),
            ]) { s in
                // Its width on its way there, and put there at once: the columns turn in one layout.
                for atOnce in [false, true] {
                    let wide = State(wrappedValue: false)
                    s.start(reducesMotion: atOnce) {
                        VStack {
                            numbers().layout(.grid(minimumItemWidth: 90, spacing: 10))
                                .width(wide.wrappedValue ? 300 : 200).height(400).id("list")
                        }
                    }
                    s.settle { (try? item(3, in: s)) != nil }
                    wide.wrappedValue = true
                    try expectThreeColumns(in: s, atOnce ? "at once" : "on its way")
                }
            },
            ConformanceCase("aGridKeepsItsColumnsRoomAsItemsComeAndGo", proves: [
                VerdictSubject(ItemsViewContract.itemsLayout),
            ]) { s in
                for atOnce in [false, true] {
                    let shown = State(wrappedValue: Array(0..<9))
                    s.start(reducesMotion: atOnce) {
                        VStack {
                            ItemsView(shown.wrappedValue) { Text("Item \($0)").padding(12) }
                                .layout(.grid(minimumItemWidth: 90, spacing: 10)).width(300).height(400).id("list")
                        }
                    }
                    try expectThreeColumns(in: s, "as it came")
                    // Each item that stays moves to another column, with another column's room around it.
                    for (items, said) in [(Array(1..<9), "the first gone"), ([1, 10] + Array(2..<9), "one comes after it")] {
                        let second = try identity(1, in: s)
                        shown.wrappedValue = items
                        try s.settle { try identity(1, in: s) != second }
                        try expectThreeColumns(in: s, said)
                    }
                }
            },
            ConformanceCase("itemsLieBetweenWhatCoversTheListsSides", proves: [
                VerdictSubject(ItemsViewContract.itemsLayout),
            ], needs: [VerdictSubject(SafeAreaInsetContract.self)]) { s in
                // A list keeps clear of a rail beside it, a row of a head above it.
                for across in [false, true] {
                    s.start(reducesMotion: true) {
                        VStack {
                            numbers()
                                .layout(across ? .row(spacing: 0) : .list(spacing: 0))
                                .id("list")
                                .ignoresSafeArea(across ? .top : .start)
                                .safeAreaInset(edge: across ? .top : .start) {
                                    Rectangle().fill(.blue).width(across ? 300 : 100).height(across ? 100 : 240)
                                }
                                .width(300).height(240)
                        }
                    }
                    s.settle { (try? (0...1).map { try s.place(of: item($0, in: s)) }) != nil }
                    let list = try s.place(of: s.element("list"))
                    let (first, second) = (try s.place(of: item(0, in: s)), try s.place(of: item(1, in: s)))
                    s.expect(across ? list.height : list.width, across ? 240 : 300, within: 1, "it runs under what covers it")
                    for (said, place) in [("the first", first), ("the second", second)] {
                        s.expect(across ? place.y - list.y : place.x - list.x, 100, within: 1, "\(said) begins past it")
                        s.expect(across ? place.height : place.width, across ? 140 : 200, within: 1, "\(said) ends with the list")
                    }
                }
            },
            ConformanceCase("aGridCountsColumnsInsideItsSideClearance", proves: [
                VerdictSubject(ItemsViewContract.itemsLayout),
            ], needs: [VerdictSubject(SafeAreaInsetContract.self)]) { s in
                s.start(reducesMotion: true) {
                    VStack {
                        numbers()
                            .layout(.grid(minimumItemWidth: 90, spacing: 10))
                            .id("list")
                            .ignoresSafeArea(.start)
                            .safeAreaInset(edge: .start) {
                                Rectangle().fill(.blue).width(100).id("rail")
                            }
                            .width(300).height(240)
                    }
                }

                s.settle { (try? (0...3).map { try s.place(of: item($0, in: s)) }) != nil }
                let places = try (0...3).map { try s.place(of: item($0, in: s)) }
                let list = try s.place(of: s.element("list"))
                let rail = try s.place(of: s.element("rail"))

                s.expect(list.width, 300, within: 1, "the list runs under the rail")
                s.expect(rail.width, 100, within: 1, "the rail")
                s.expect(places[2].y > places[0].y, true,
                         "only two columns fit beside the rail")
                s.expect(places[0].width, 95, within: 1,
                         "the two columns share the uncovered width")
            },
            ConformanceCase("aLayoutChangedKeepsItsItemsAndTheUsersChoice", proves: [
                VerdictSubject(ItemsViewContract.itemsLayout),
            ], needs: [VerdictSubject(ItemsViewContract.selectedItems)]) { s in
                let grid = State(wrappedValue: false)
                let selected = State<Int?>(wrappedValue: nil)
                s.start(reducesMotion: true) {
                    VStack {
                        numbers()
                            .layout(grid.wrappedValue ? .grid(minimumItemWidth: 90, spacing: 10) : .list(spacing: 0))
                            .selection(selected.projectedValue)
                            .width(300).height(400).id("list")
                    }
                }
                let list = try s.element("list")
                s.settle { (try? item(3, in: s)) != nil }
                try s.perform(.choose(3), on: list)
                s.settle { selected.wrappedValue == 3 }
                let third = try item(3, in: s)

                grid.wrappedValue = true
                s.settle {
                    guard let first = try? s.place(of: item(0, in: s)), let second = try? s.place(of: item(1, in: s))
                    else { return false }
                    return abs(second.y - first.y) < 0.5
                }
                let (first, second) = (try s.place(of: item(0, in: s)), try s.place(of: item(1, in: s)))
                s.expect(second.y, first.y, within: 0.5, "laid in its new columns")
                s.expect(try item(3, in: s) === third, true, "the same item, not made anew")
                s.expect(selected.wrappedValue, 3, "the user's choice kept")
                s.expect(try s.held(ItemsViewContract.selectedItems, on: list), [try identity(3, in: s)], "and shown")
            },
            ConformanceCase("aChoiceTheUserMakesLandsOnTheState", proves: [
                VerdictSubject(ItemsViewContract.selectionMode), VerdictSubject(ItemsViewContract.selectedItems),
                VerdictSubject(ItemsViewContract.selectedItemsChanged),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let selected = State<Int?>(wrappedValue: nil)
                let heard = Received<[String]>()
                s.start(reducesMotion: true) {
                    VStack {
                        Button("Five") { selected.wrappedValue = 5 }.id("five")
                        numbers().selection(selected.projectedValue)
                            .onEvent(ItemsViewContract.selectedItemsChanged) { heard.values.append($0) }
                            .width(300).height(400).id("list")
                    }
                }
                let list = try s.element("list")
                s.settle { (try? item(3, in: s)) != nil }
                s.expect(try s.held(ItemsViewContract.selectionMode, on: list), .single)

                try s.perform(.choose(3), on: list)
                s.settle { selected.wrappedValue == 3 }
                s.expect(selected.wrappedValue, 3, "the user's choice")
                s.expect(try s.held(ItemsViewContract.selectedItems, on: list), [try identity(3, in: s)])

                try s.perform(.activate, on: s.element("five"))
                try s.settle { try s.held(ItemsViewContract.selectedItems, on: list) == [try identity(5, in: s)] }
                s.expect(
                    try s.held(ItemsViewContract.selectedItems, on: list), [try identity(5, in: s)],
                    "the program's selection shown")
                s.expect(heard.values, [[try identity(3, in: s)]], "and heard by nobody")
            },
            ConformanceCase("manyChoicesLandOnTheState", proves: [
                VerdictSubject(ItemsViewContract.selectionMode), VerdictSubject(ItemsViewContract.selectedItems),
                VerdictSubject(ItemsViewContract.selectedItemsChanged),
            ]) { s in
                let selected = State<Set<Int>>(wrappedValue: [])
                s.start { VStack { numbers().selection(selected.projectedValue).width(300).height(400).id("list") } }
                let list = try s.element("list")
                s.settle { (try? item(3, in: s)) != nil }
                s.expect(try s.held(ItemsViewContract.selectionMode, on: list), .multiple)

                try s.perform(.choose(1), on: list)
                s.settle { selected.wrappedValue == [1] }
                try s.perform(.choose(3), on: list)
                s.settle { selected.wrappedValue == [1, 3] }
                s.expect(selected.wrappedValue, [1, 3])
                s.expect(try s.held(ItemsViewContract.selectedItems, on: list), [try identity(1, in: s), try identity(3, in: s)], "in the order they show")
            },
            ConformanceCase("anItemOpenedIsHeard", proves: [VerdictSubject(ItemsViewContract.itemActivated)]) { s in
                let opened = Received<Int>()
                s.start {
                    VStack {
                        numbers().onItemActivated { opened.values.append($0) }.width(300).height(400).id("list")
                    }
                }
                s.settle { (try? item(2, in: s)) != nil }

                try s.perform(.activate, on: item(2, in: s))
                s.settle { !opened.values.isEmpty }
                s.expect(opened.values, [2])
            },
            ConformanceCase("aClickSelectsAndOpensTheItem", proves: [VerdictSubject(ItemsViewContract.itemActivated)]) { s in
                let selected = State<Int?>(wrappedValue: nil)
                let opened = Received<String>()
                s.start(reducesMotion: true) {
                    VStack {
                        numbers().selection(selected.projectedValue)
                            .onItemActivated { opened.values.append("\($0), \(selected.wrappedValue.map(String.init) ?? "none") selected") }
                            .width(300).height(400).id("list")
                    }
                }
                s.settle { (try? item(2, in: s)) != nil }

                try s.perform(.tap(count: 1), on: item(2, in: s))
                s.settle { !opened.values.isEmpty }
                s.expect(opened.values, ["2, 2 selected"], "one click selects the item and opens it")
            },
            ConformanceCase("aClickAfterOthersLeftOpensTheItemClicked", proves: [VerdictSubject(ItemsViewContract.itemActivated)]) { s in
                let shown = State(wrappedValue: Array(0..<20))
                let opened = Received<Int>()
                s.start(reducesMotion: true) {
                    VStack {
                        ItemsView(shown.wrappedValue) { Text("Item \($0)").padding(12) }
                            .onItemActivated { opened.values.append($0) }.width(300).height(400).id("list")
                    }
                }
                s.settle { (try? item(5, in: s)) != nil }
                let second = try identity(1, in: s)
                shown.wrappedValue = Array(2..<20)
                try s.settle { try identity(1, in: s) != second }
                s.turn()

                try s.perform(.tap(count: 1), on: item(1, in: s))
                s.settle { !opened.values.isEmpty }
                s.expect(opened.values, [3], "the item standing there now, whatever stood there before")
            },
            ConformanceCase("aDoubleClickOpensTheItemOnce", proves: [VerdictSubject(ItemsViewContract.itemActivated)]) { s in
                let opened = Received<Int>()
                s.start(reducesMotion: true) {
                    VStack { numbers().onItemActivated { opened.values.append($0) }.width(300).height(400).id("list") }
                }
                s.settle { (try? item(2, in: s)) != nil }

                try s.perform(.tap(count: 2), on: item(2, in: s))
                s.settle { !opened.values.isEmpty }
                s.turn()
                s.expect(opened.values, [2], "a double-click opens it once: its second click no more")
            },
            ConformanceCase("aClickOnAListSelectingManyOpensNothing", proves: [VerdictSubject(ItemsViewContract.itemActivated)]) { s in
                let selected = State<Set<Int>>(wrappedValue: [])
                let opened = Received<Int>()
                s.start(reducesMotion: true) {
                    VStack {
                        numbers().selection(selected.projectedValue).onItemActivated { opened.values.append($0) }
                            .width(300).height(400).id("list")
                    }
                }
                s.settle { (try? item(2, in: s)) != nil }

                try s.perform(.tap(count: 1), on: item(2, in: s))
                s.settle { selected.wrappedValue == [2] }
                s.expect(selected.wrappedValue, [2], "the click selects")
                s.turn()
                s.expect(opened.values, [], "and opens nothing")
            },
            ConformanceCase("returnOpensTheSelectedItemOfAListSelectingOne", proves: [
                VerdictSubject(ItemsViewContract.itemActivated),
            ]) { s in
                let selected = State<Int?>(wrappedValue: 3)
                let opened = Received<Int>()
                s.start(reducesMotion: true) {
                    VStack {
                        numbers().selection(selected.projectedValue).onItemActivated { opened.values.append($0) }
                            .width(300).height(400).id("list")
                    }
                }
                let list = try s.element("list")
                s.settle { (try? item(3, in: s)) != nil }

                try s.perform(.focus, on: list)
                try s.perform(.pressKeys(KeyboardShortcut(.return, modifiers: [])), on: list)
                s.settle { !opened.values.isEmpty }
                s.expect(opened.values, [3], "Return opens the selected item")
            },
            ConformanceCase("returnOpensNothingInAListSelectingMany", proves: [VerdictSubject(ItemsViewContract.itemActivated)]) { s in
                let selected = State<Set<Int>>(wrappedValue: [3])
                let opened = Received<Int>()
                s.start(reducesMotion: true) {
                    VStack {
                        numbers().selection(selected.projectedValue).onItemActivated { opened.values.append($0) }
                            .width(300).height(400).id("list")
                    }
                }
                let list = try s.element("list")
                s.settle { (try? item(3, in: s)) != nil }

                // Return reaches a list holding the keyboard as in a list selecting one, where it opens.
                try s.perform(.focus, on: list)
                try s.settle { try s.focused(list) }
                s.expect(try s.focused(list), true, "the list holds the keyboard")
                try s.perform(.pressKeys(KeyboardShortcut(.return, modifiers: [])), on: list)
                s.turn()
                s.expect(opened.values, [], "which of many is not said")
            },
            ConformanceCase("theEndIsHeardOnceAsTheUserNearsIt", proves: [
                VerdictSubject(ItemsViewContract.endReached), VerdictSubject(ItemsViewContract.endReachedWithin),
            ]) { s in
                let count = State(wrappedValue: 30)
                s.start {
                    VStack {
                        ItemsView(0..<count.wrappedValue) { Text("Item \($0)").padding(12) }
                            .onEndReached(within: 5) { count.wrappedValue += 30 }
                            .width(300).height(300).id("list")
                    }
                }
                let list = try s.element("list")
                s.settle { (try? item(0, in: s)) != nil }
                s.expect(count.wrappedValue, 30, "nothing asked for at the start")

                try s.perform(.scroll(to: Point(x: 0, y: 100_000)), on: list)
                s.settle { count.wrappedValue == 60 }
                s.turn()
                s.expect(count.wrappedValue, 60, "thirty more, asked for once")
            },
            ConformanceCase("theEndIsHeardAgainWhenTheListLosesItemsWithItsEndInView", proves: [
                VerdictSubject(ItemsViewContract.endReached),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let count = State(wrappedValue: 30)
                let heard = Received<Int>()
                s.start {
                    VStack {
                        Button("Start over") { count.wrappedValue = 30 }.id("again")
                        ItemsView(0..<count.wrappedValue) { Text("Item \($0)").padding(12) }
                            .onEndReached(within: 5) {
                                heard.values.append(count.wrappedValue)
                                count.wrappedValue += 30
                            }
                            .width(300).height(300).id("list")
                    }
                }
                s.settle { (try? item(0, in: s)) != nil }
                for more in [60, 90, 120, 150] {
                    try s.perform(.scroll(to: Point(x: 0, y: 100_000)), on: try s.element("list"))
                    s.settle { count.wrappedValue == more }
                }

                // Thirty again, the view far past their end brought back to it; what the thirty more bring into view
                // is the toolkit's, which may keep the view where it stood.
                try s.perform(.activate, on: s.element("again"))
                s.settle { heard.values.count >= 5 }
                s.expect(Array(heard.values.prefix(5)), [30, 60, 90, 120, 30], "the end in view once more, heard once more")
            },
            ConformanceCase("aPrependKeepsTheVisibleRecordsAndTheFirstPartialRow", proves: [
                VerdictSubject(ItemsViewContract.items), VerdictSubject(ItemsViewContract.itemsReachChanged),
            ]) { s in
                let records = State(wrappedValue: Array(50..<130))
                let reports = Received<[Int]>()
                s.start(reducesMotion: true) {
                    VStack {
                        ItemsView(records.wrappedValue) { id in
                            Text("Record \(id)").height(40)
                        }.height(120).width(300)
                            .onVisibleItemsChanged { reports.values.append($0) }
                            .preservesScrollPosition(true).id("list")
                    }
                }
                s.settle { reports.values.last?.first == 50 }
                let list = try s.element("list")
                try s.perform(.scroll(to: Point(x: 0, y: 17)), on: list)
                s.settle { reports.values.last == [50, 51, 52, 53] }
                let offset = try s.place(of: item(0, in: s)).y - s.place(of: list).y
                s.expect(offset, -17, within: 1, "partially visible")
                records.wrappedValue = Array(0..<130)
                s.turn()
                s.settle {
                    guard let frame = try? s.place(of: item(50, in: s)), let box = try? s.place(of: list) else { return false }
                    return abs(frame.y - box.y - offset) <= 1 && reports.values.last == [50, 51, 52, 53]
                }
                let finalOffset = try s.place(of: item(50, in: s)).y - s.place(of: list).y
                s.expect(finalOffset, offset, within: 1, "the original row's offset after prepending")
                s.expect(reports.values.last, [50, 51, 52, 53])
            },
            // Rows of several heights, the list far down among them: records added at its end move nothing of what is read - a row, a
            // whole group under its heading, a footer the last group gains.
            ConformanceCase("recordsAddedAtTheEndLeaveWhatIsReadWhereItIs", proves: [
                VerdictSubject(ItemsViewContract.items),
            ]) { s in
                for grouped in [false, true] {
                    let days = State(wrappedValue: [0, 1, 2])
                    let (extra, footed) = (State(wrappedValue: 0), State(wrappedValue: false))
                    let reports = Received<[Int]>()
                    @MainActor func row(_ id: Int) -> some View {
                        // A row is known by its record: the words in it are found by an id of their own.
                        VStack { Text("Record \(id)").id("record\(id)") }.height(Double(30 + id % 3 * 25))
                    }
                    s.start(reducesMotion: true) {
                        VStack {
                            let count = 40 * days.wrappedValue.count + extra.wrappedValue
                            let groups = days.wrappedValue.map { day in
                                let rows = ItemsSection(Array(day * 40..<(day + 1) * 40)) { row($0) }.id(day).header { Text("Day \(day)") }
                                return footed.wrappedValue && day == days.wrappedValue.last ? rows.footer { Text("Loading") } : rows
                            }
                            (grouped ? ItemsView(sections: groups) : ItemsView(0..<count) { row($0) })
                                .height(240).width(300)
                                .onVisibleItemsChanged { reports.values.append($0) }
                                .preservesScrollPosition(true).id("list")
                        }
                    }
                    s.settle { reports.values.last?.first == 0 }
                    let list = try s.element("list")
                    for y in stride(from: 200.0, through: 1_400, by: 200) {
                        try s.perform(.scroll(to: Point(x: 0, y: y)), on: list)
                        for _ in 0..<4 { s.turn() }
                    }
                    @MainActor func stands(_ id: Int) throws -> Double {
                        try s.place(of: s.element("record\(id)")).y - s.place(of: list).y
                    }
                    /// Steps the host until the first row in sight stands still, so nothing it measures late is taken for a move.
                    @MainActor func rest() throws -> (id: Int, y: Double) {
                        var (still, last) = (0, (id: -1, y: 0.0))
                        try s.settle {
                            guard let first = reports.values.last?.first, let y = try? stands(first) else { return false }
                            still = first == last.id && abs(y - last.y) < 0.01 ? still + 1 : 0
                            last = (first, y)
                            return still > 20
                        }
                        return last
                    }
                    let read = try rest()
                    s.expect(read.id > 10, true, "far down the list: record \(read.id)")
                    for said in grouped ? ["a footer", "a day"] : ["a record", "thirty more"] {
                        switch said {
                        case "a footer": footed.wrappedValue = true
                        case "a day": days.wrappedValue.append(3)
                        case "a record": extra.wrappedValue = 1
                        default: extra.wrappedValue = 31
                        }
                        s.turn()
                        let now = try rest()
                        s.expect(now.id, read.id, "the first row in sight, \(said) added")
                        s.expect(try stands(read.id), read.y, within: 1, "where it stood, \(said) added")
                    }
                }
            },
            // Kept where it stood, a list stands within its reach: filtered to fewer rows than its room holds, or its header gone
            // from over them, its rows begin at its start.
            ConformanceCase("aListKeepingItsPlaceStandsWithinItsReach", proves: [
                VerdictSubject(ItemsViewContract.items),
            ]) { s in
                for headed in [false, true] {
                    let (records, header) = (State(wrappedValue: Array(50..<130)), State(wrappedValue: headed))
                    let reports = Received<[Int]>()
                    s.start(reducesMotion: true) {
                        VStack {
                            let rows = ItemsView(records.wrappedValue) { id in Text("Record \(id)").height(40) }
                            (header.wrappedValue ? rows.header { Text("Header").height(60) } : rows)
                                .height(120).width(300)
                                .onVisibleItemsChanged { reports.values.append($0) }
                                .preservesScrollPosition(true).id("list")
                        }
                    }
                    s.settle { reports.values.last?.first == 50 }
                    let list = try s.element("list")
                    @MainActor func begins() throws -> Double { try s.place(of: item(0, in: s)).y - s.place(of: list).y }
                    if headed {
                        s.settle { (try? begins()).map { abs($0 - 60) <= 1 } ?? false }
                        s.expect(try begins(), 60, within: 1, "under the header")
                        header.wrappedValue = false
                    } else {
                        try s.perform(.scroll(to: Point(x: 0, y: 17)), on: list)
                        s.settle { (try? begins()).map { abs($0 + 17) <= 1 } ?? false }
                        s.expect(try begins(), -17, within: 1, "partly out of sight")
                        records.wrappedValue = [50, 51]
                    }
                    // Where it stands once the host is done with it, not on the way there.
                    var steps = 0
                    s.settle {
                        steps += 1
                        return steps > 40 && (try? begins()).map { abs($0) <= 1 } ?? false
                    }
                    s.expect(try begins(), 0, within: 1, headed ? "its header gone" : "filtered to two rows")
                }
            },
            ConformanceCase("theListScrollsToAnItem", proves: [
                VerdictSubject(ItemsViewContract.scrollTo),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let handle = Control<ItemsView<Int>>()
                s.start(reducesMotion: true) {
                    VStack {
                        Button("To 80", policy: .ignoreWhileRunning) { try await handle.scroll(to: 80, alignment: .start) }.id("go")
                        numbers().control(handle).width(300).height(300).id("list")
                    }
                }
                s.settle { (try? item(0, in: s)) != nil }

                let list = try s.place(of: s.element("list"))
                try s.perform(.activate, on: s.element("go"))
                // A toolkit may build the item a moment before it has brought it there.
                s.settle { (try? s.place(of: item(80, in: s))).map { abs($0.y - list.y) < 1 } ?? false }
                let item = try s.place(of: item(80, in: s))
                s.expect(item.y, list.y, within: 1, "at the list's start")
            },
            ConformanceCase("aScrollAskedAsTheListIsMadeStandsItsItemOnceLaidOut", proves: [
                VerdictSubject(ItemsViewContract.scrollTo),
            ]) { s in
                // Before the toolkit ever laid the list out, with motion: a conversation opening at its last message.
                let handle = Control<ItemsView<Int>>()
                let seen = Received<String>()
                s.start {
                    VStack {
                        numbers().control(handle).width(300).height(300).id("list")
                    }
                    .onCreated {
                        try await handle.scroll(to: 999, alignment: .end)
                        seen.values.append("returned")
                    }
                }
                let list = try s.place(of: s.element("list"))
                let foot = { (try? s.place(of: item(999, in: s))).map { $0.y + $0.height } }
                s.settle { foot().map { abs($0 - (list.y + list.height)) < 1 } ?? false }
                s.expect(foot().map { abs($0 - (list.y + list.height)) < 1 }, true,
                         "the last item at the list's end: \(String(describing: foot())), \(list)")
                s.settle { !seen.values.isEmpty }
                s.expect(seen.values, ["returned"], "what the scroll's caller heard")
            },
            ConformanceCase("anAwaitedScrollReturnsWithItsItemStanding", proves: [
                VerdictSubject(ItemsViewContract.scrollTo),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                // With motion, far past rows no cell has measured: the glide takes about as long as a near one, and the
                // handler's next line finds the item in place.
                let handle = Control<ItemsView<Int>>()
                let seen = Received<String>()
                s.start {
                    VStack {
                        Button("To 800", policy: .ignoreWhileRunning) {
                            try await handle.scroll(to: 800, alignment: .start)
                            seen.values.append(standing(800, in: s))
                        }.id("go")
                        uneven().control(handle).width(300).height(300).id("list")
                    }
                }
                s.settle { (try? item(0, in: s)) != nil }

                try s.perform(.activate, on: s.element("go"))
                s.settle { !seen.values.isEmpty }
                s.expect(seen.values, ["at the start"], "where item 800 stood as its scroll returned")
            },
            ConformanceCase("anAwaitedScrollToAFarItemReturnsWithItStanding", proves: [
                VerdictSubject(ItemsViewContract.scrollTo),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                // Far past rows no cell has measured, standing at once: the handler's next line finds the item in place.
                let handle = Control<ItemsView<Int>>()
                let seen = Received<String>()
                s.start(reducesMotion: true) {
                    VStack {
                        Button("To 800", policy: .ignoreWhileRunning) {
                            try await handle.scroll(to: 800, alignment: .start)
                            seen.values.append(standing(800, in: s))
                        }.id("go")
                        uneven().control(handle).width(300).height(300).id("list")
                    }
                }
                s.settle { (try? item(0, in: s)) != nil }

                try s.perform(.activate, on: s.element("go"))
                s.settle { !seen.values.isEmpty }
                s.expect(seen.values, ["at the start"], "where item 800 stood as its scroll returned")
            },
            ConformanceCase("aScrollToAnItemInViewReturnsAsItStands", proves: [
                VerdictSubject(ItemsViewContract.scrollTo),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                // Nearest, to an item wholly in view: nothing moves, nothing comes to be laid out, and the call returns.
                let handle = Control<ItemsView<Int>>()
                let seen = Received<String>()
                s.start {
                    VStack {
                        Button("To 2", policy: .ignoreWhileRunning) {
                            try await handle.scroll(to: 2, alignment: .nearest)
                            seen.values.append("returned")
                        }.id("go")
                        uneven().control(handle).width(300).height(300).id("list")
                    }
                }
                s.settle { (try? item(2, in: s)) != nil }
                let before = try s.place(of: item(2, in: s))

                try s.perform(.activate, on: s.element("go"))
                s.settle { !seen.values.isEmpty }
                s.expect(seen.values, ["returned"], "what the scroll's caller heard")
                s.expect(try s.place(of: item(2, in: s)).y, before.y, within: 1, "where item 2 stands")
            },
            ConformanceCase("aNewerScrollEndsTheOlder", proves: [
                VerdictSubject(ItemsViewContract.scrollTo),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                // Both asked in one turn, the far one first: the near one is the newer, and the far one never stands.
                let handle = Control<ItemsView<Int>>()
                let seen = Received<String>()
                s.start {
                    VStack {
                        Button("Far, then near", policy: .ignoreWhileRunning) {
                            let far = Task { try await handle.scroll(to: 900, alignment: .start) }
                            let near = Task {
                                try await handle.scroll(to: 100, alignment: .start)
                                seen.values.append("near \(standing(100, in: s))")
                            }
                            do {
                                try await far.value
                                seen.values.append("far returned")
                            } catch is CancellationError { seen.values.append("far ended") }
                            try await near.value
                        }.id("go")
                        uneven().control(handle).width(300).height(300).id("list")
                    }
                }
                s.settle { (try? item(0, in: s)) != nil }

                try s.perform(.activate, on: s.element("go"))
                s.settle { seen.values.count == 2 }
                s.expect(seen.values.sorted(), ["far ended", "near at the start"], "what each scroll's caller heard")
            },
        ]
    }

    @MainActor
    private static func entries(in harness: CaseHarness) throws -> ItemsEntries {
        let value = try harness.element("list").value(ItemsViewContract.items.token)
        guard let entries = value.flatMap(ItemsEntries.init(memberValue:)) else { throw StateUIError.noItem("list") }
        return entries
    }

    @MainActor
    private static func identity(_ position: Int, in harness: CaseHarness) throws -> String {
        let items = try entries(in: harness).sections.flatMap(\.items)
        guard items.indices.contains(position) else { throw StateUIError.noItem("\(position)") }
        return items[position]
    }

    /// The list's own header, where the platform holds a cell of it.
    @MainActor
    static func header(in harness: CaseHarness) throws -> MountedElement {
        guard let header = try entries(in: harness).header else { throw StateUIError.noItem("header") }
        return try harness.item(header, of: harness.element("list"))
    }

    @MainActor
    static func item(_ position: Int, in harness: CaseHarness) throws -> MountedElement {
        try harness.item(identity(position, in: harness), of: harness.element("list"))
    }

    /// Expects the list's first four items in the three columns 300 points hold, ten apart.
    @MainActor
    private static func expectThreeColumns(in s: CaseHarness, _ said: String) throws {
        // A toolkit counting whole pixels shares what is left among its columns: a pixel each way.
        let (width, pixel) = ((300.0 - 2 * 10) / 3, 1.0)
        let shown = { try (0...3).map { try s.place(of: item($0, in: s)) } }
        s.settle {
            guard let places = try? shown() else { return false }
            return abs(places[2].y - places[0].y) <= 0.5 && abs(places[3].x - places[0].x) <= 0.5
                && places[3].y > places[0].y && places.allSatisfy { abs($0.width - width) <= pixel }
                && abs(places[2].x - places[0].x - 2 * (width + 10)) <= pixel
        }
        let places = try shown()
        s.expect(places[2].y, places[0].y, within: 0.5, "three columns, \(said)")
        s.expect(places[1].x, places[0].x + width + 10, within: pixel, "sharing the width, ten apart, \(said)")
        s.expect(places[2].x, places[0].x + 2 * (width + 10), within: pixel, said)
        s.expect(places[3].x, places[0].x, within: 0.5, "the fourth under the first, \(said)")
        for place in places { s.expect(place.width, width, within: pixel, "a column's width, \(said)") }
    }

    /// Where the item at `position` stands in the list, read the moment a handler asks.
    @MainActor
    private static func standing(_ position: Int, in harness: CaseHarness) -> String {
        guard let frame = try? harness.place(of: item(position, in: harness)),
              let list = try? harness.place(of: harness.element("list")) else { return "not built" }
        return abs(frame.y - list.y) <= 1 ? "at the start" : "\(frame.y - list.y) from the start"
    }

    /// A thousand numbered items of three heights: a toolkit's estimate is wrong for most of those it has not measured.
    @MainActor
    static func uneven() -> ItemsView<Int> {
        ItemsView(0..<1_000) { Text("Item \($0)").padding(Insets([8, 20, 36][$0 % 3])) }
    }

    /// A thousand numbered items, each words with room around them.
    @MainActor
    static func numbers() -> ItemsView<Int> {
        ItemsView(0..<1_000) { Text("Item \($0)").padding(12) }
    }
}
