// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension SafeAreaInsetFamily {
    /// An inset at the foot of a page's content stands as tall as it lays out, the content clear above it and growing
    /// smaller as it grows; a scroller let under it at its end stays at its end, one elsewhere where it is - a list's as
    /// a ScrollView's, its last item brought to rest clear above it, a list that becomes the page's scroller too; and
    /// its edge changes under a field in it, which keeps the keyboard.
    @MainActor
    static var atAPagesFoot: [ConformanceCase] {
        [
            ConformanceCase("anItemScrolledToStandsAgainAsTheBarGrows", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [VerdictSubject(ItemsViewContract.scrollTo), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let tall = State(wrappedValue: 40.0)
                let handle = Control<ItemsView<Int>>()
                s.start(reducesMotion: true) {
                    Grid {
                        ItemsView(0..<60) { Text("Item \($0)").padding(12) }.control(handle).id("list")
                    }
                    .ignoresSafeArea(.all)
                    .safeAreaInset(edge: .bottom) {
                        Button("To the thirtieth", policy: .ignoreWhileRunning) {
                            try await handle.scroll(to: 30, alignment: .end)
                        }
                        .height(tall.wrappedValue)
                        .id("go")
                    }
                }
                s.settle { (try? item(0, in: s)) != nil }
                let foot = { (try? s.place(of: item(30, in: s))).map { $0.y + $0.height } }
                let resting = { try foot().map { abs($0 - (try s.place(of: s.element("go")).y)) < 1 } ?? false }
                try s.perform(.activate, on: s.element("go"))
                try s.settle { try resting() }
                s.expect(try resting(), true, "the item on the bar: \(String(describing: foot()))")

                tall.wrappedValue = 100
                try s.settle { try standsTall(s.place(of: s.element("go")), 100) }
                try s.settle { try resting() }
                s.expect(try resting(), true, "on the grown bar still: \(String(describing: foot()))")
            },
            ConformanceCase("aLeavingPanelsListKeepsItsRows", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [
                VerdictSubject(ViewContract.transition, on: "Grid"),
                VerdictSubject(ItemsViewContract.self),
            ]) { s in
                let clock = DriverClock()
                let shown = State(wrappedValue: true)
                s.start(clock: clock) {
                    VStack {
                        Text("Above").height(40)
                        if shown.wrappedValue {
                            Grid {
                                ItemsView(0..<40) { Text("Item \($0)").height(30) }
                                    .id("list")
                            }
                            .ignoresSafeArea(.top)
                            .safeAreaInset(edge: .top) { Text("Heading").height(30).id("heading") }
                            .width(240).height(160)
                            .transition(Transition(enter: .identity, exit: .opacity))
                            .motionLaw(.eased(.milliseconds(600), curve: .linear))
                            .id("panel")
                        }
                        Text("Below")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                s.frames(of: clock, until: 200)
                s.settle { (try? item(0, in: s)) != nil }
                let row = try item(0, in: s)
                let panel = try s.element("panel")
                let heading = try s.element("heading")
                let position = { () throws -> Double in
                    try s.place(of: row).y - s.place(of: heading).y
                }
                s.settle { (try? position()).map { abs($0 - 30) < 1 } == true }
                let before = try s.place(of: row)
                s.expect(try position(), 30, within: 1, "the first item below its heading")

                shown.wrappedValue = false
                s.settle { panel.lifecycle != .active }
                s.expect(panel.lifecycle == .exiting, true, "the panel is still drawn")
                for time in [300.0, 500] {
                    s.frames(of: clock, until: time)
                    let now = try? s.place(of: row)
                    s.expect(now != nil, true, "the list lost its first cell while fading at \(time)")
                    if let now {
                        s.expect(now, before, within: 1, "the item stayed in its cell at \(time)")
                    }
                }
                s.frames(of: clock, until: 1_400)
                s.settle { panel.lifecycle == .released && row.lifecycle == .released }
                s.expect(row.lifecycle == .released, true, "the list released with its panel")
            },
            ConformanceCase("aPagesContentStandsClearAboveAnInsetAtItsFoot", proves: [VerdictSubject(SafeAreaInsetContract.self)]) { s in
                let tall = State(wrappedValue: 40.0)
                s.start {
                    Rectangle()
                        .fill(.red)
                        .id("content")
                        .safeAreaInset(edge: .bottom) {
                            Rectangle()
                                .fill(.blue)
                                .height(tall.wrappedValue)
                                .id("bar")
                        }
                }
                try s.settle { try standsTall(s.place(of: s.element("bar")), 40) }
                let (content, bar) = (try s.place(of: s.element("content")), try s.place(of: s.element("bar")))
                s.expect(content.y + content.height <= bar.y + 0.5, true, "the content above the bar: \(content), \(bar)")

                tall.wrappedValue = 100
                // The bar and the page both come to rest: a bar near its height may still be on its way.
                try s.settle {
                    let (grown, taller) = (try s.place(of: s.element("content")), try s.place(of: s.element("bar")))
                    return standsTall(taller, 100) && grown.y + grown.height <= taller.y + 0.5
                        && abs(content.height - grown.height - 60) < 1
                }
                let (grown, taller) = (try s.place(of: s.element("content")), try s.place(of: s.element("bar")))
                s.expect(grown.y + grown.height <= taller.y + 0.5, true, "above it still: \(grown), \(taller)")
                s.expect(abs(content.height - grown.height - 60) < 1, true,
                         "smaller by what the bar grew: \(content.height) to \(grown.height)")
            },
            ConformanceCase("aScrollerAtItsEndStaysThereAsTheBarGrows", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [VerdictSubject(ScrollViewContract.scrollOffset)]) { s in
                let tall = State(wrappedValue: 40.0)
                let offset = State(wrappedValue: Point(x: 0, y: 0))
                s.start(reducesMotion: true) {
                    Grid {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(3000)
                        }
                        .scrollOffset(offset.projectedValue)
                        .id("scroller")
                    }
                    .ignoresSafeArea(.all)
                    .safeAreaInset(edge: .bottom) {
                        Rectangle()
                            .fill(.blue)
                            .height(tall.wrappedValue)
                            .id("bar")
                    }
                }
                let scroller = try s.element("scroller")
                let standing = { try s.held(ScrollViewContract.scrollOffset, on: scroller)?.y ?? -1 }

                offset.wrappedValue = Point(x: 0, y: 100)
                try s.settle { try standing() == 100 }
                tall.wrappedValue = 70
                try s.settle { try standsTall(s.place(of: s.element("bar")), 70) }
                s.expect(try standing(), 100, "one short of its end where it was")

                offset.wrappedValue = Point(x: 0, y: 10_000)
                try s.settle { try standing() > 100 }
                let end = try standing()
                tall.wrappedValue = 130
                try s.settle { try abs(standing() - (end + 60)) < 1 }
                s.expect(abs(try standing() - (end + 60)) < 1, true, "at its end still: \(end) to \(try standing())")
            },
            ConformanceCase("aListAtItsEndStaysThereAsTheBarGrows", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [VerdictSubject(ItemsViewContract.scrollTo), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let tall = State(wrappedValue: 40.0)
                let handle = Control<ItemsView<Int>>()
                s.start(reducesMotion: true) {
                    Grid {
                        ItemsView(0..<60) { Text("Item \($0)").padding(12) }
                            .control(handle)
                            .id("list")
                    }
                    .ignoresSafeArea(.all)
                    .safeAreaInset(edge: .bottom) {
                        Button("To the end", policy: .ignoreWhileRunning) { try await handle.scroll(to: 59, alignment: .end) }
                            .height(tall.wrappedValue)
                            .id("go")
                    }
                }
                s.settle { (try? item(0, in: s)) != nil }
                let foot = { (try? s.place(of: item(59, in: s))).map { $0.y + $0.height } }
                let resting = { try foot().map { abs($0 - (try s.place(of: s.element("go")).y)) < 1 } ?? false }
                try s.perform(.activate, on: s.element("go"))
                try s.settle { try resting() }

                tall.wrappedValue = 100
                try s.settle { try standsTall(s.place(of: s.element("go")), 100) }
                try s.settle { try resting() }
                s.expect(try resting(), true,
                         "the last item on the grown bar: \(String(describing: foot())), \(try s.place(of: s.element("go")))")
            },
            ConformanceCase("aListUnderAnInsetAtItsFootBringsItsLastItemClearAboveIt", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [VerdictSubject(ItemsViewContract.scrollTo), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let handle = Control<ItemsView<Int>>()
                s.start(reducesMotion: true) {
                    Grid {
                        ItemsView(0..<60) { Text("Item \($0)").padding(12) }
                            .control(handle)
                            .id("list")
                    }
                    .ignoresSafeArea(.all)
                    .safeAreaInset(edge: .bottom) {
                        Button("To the end", policy: .ignoreWhileRunning) { try await handle.scroll(to: 59, alignment: .end) }
                            .id("go")
                    }
                }
                s.settle { (try? item(0, in: s)) != nil }
                let (list, bar) = (try s.place(of: s.element("list")), try s.place(of: s.element("go")))
                s.expect(list.y + list.height >= bar.y - 0.5, true, "the list reaches its bar: \(list), \(bar)")

                try s.perform(.activate, on: s.element("go"))
                let foot = { (try? s.place(of: item(59, in: s))).map { $0.y + $0.height } }
                s.settle { foot().map { abs($0 - bar.y) < 1 } ?? false }
                s.expect(foot().map { abs($0 - bar.y) < 1 }, true, "the last item at rest on the bar: \(String(describing: foot())), \(bar)")
            },
            ConformanceCase("aListThatBecomesThePagesScrollerBringsItsLastItemClearAboveIt", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [VerdictSubject(ItemsViewContract.scrollTo), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let handle = Control<ItemsView<Int>>()
                let noted = State(wrappedValue: true)
                s.start(reducesMotion: true) {
                    Grid {
                        if noted.wrappedValue { Text("Note").id("note") }
                        ItemsView(0..<60) { Text("Item \($0)").padding(12) }
                            .control(handle)
                            .gridRow(1)
                            .id("list")
                    }
                    .rows(.automatic(count: 1), .proportional(1))
                    .ignoresSafeArea(.all)
                    .safeAreaInset(edge: .bottom) {
                        Button("To the end", policy: .ignoreWhileRunning) { try await handle.scroll(to: 59, alignment: .end) }
                            .id("go")
                    }
                }
                s.settle { (try? item(0, in: s)) != nil }
                // The note goes: the list, the page's content alone, is the page's scroller.
                noted.wrappedValue = false
                s.settle { (try? s.element("note")) == nil }
                let bar = try s.place(of: s.element("go"))

                try s.perform(.activate, on: s.element("go"))
                let foot = { (try? s.place(of: item(59, in: s))).map { $0.y + $0.height } }
                s.settle { foot().map { abs($0 - bar.y) < 1 } ?? false }
                s.expect(foot().map { abs($0 - bar.y) < 1 }, true, "the last item at rest on the bar: \(String(describing: foot())), \(bar)")
            },
            ConformanceCase("anInsetsEdgeFromAStateChangesUnderAFieldKeepingTheKeyboard", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
                VerdictSubject(FocusElementContract.focus, on: "TextField"),
                VerdictSubject(FocusElementContract.isFocusedChanged, on: "TextField"),
            ]) { s in
                let edge = State(wrappedValue: ScrollEdgeTreatment.hard)
                let typed = State(wrappedValue: "")
                let handle = FocusHandle()
                let heard = Received<Bool>()
                s.start {
                    Grid {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(3000)
                        }
                    }
                    .ignoresSafeArea(.all)
                    .safeAreaInset(edge: .bottom) {
                        HStack {
                            ViewDressing.wearing(TextField(typed.projectedValue).placeholder("Message"), handle)
                                .onEvent(FocusElementContract.isFocusedChanged) { heard.values.append($0) }
                                .id("field")
                            Button("Focus", policy: .ignoreWhileRunning) { _ = try await handle.focus() }
                                .id("focus")
                        }
                        .id("row")
                    }
                    .scrollEdge(edge.projectedValue, at: .bottom)
                }
                let (field, row) = (try s.element("field"), try s.element("row"))
                try s.settle { try s.showsEdge(under: row) }
                s.expect(try s.showsEdge(under: row), true, "its edge, the rows short of their end")
                try s.perform(.activate, on: s.element("focus"))
                s.settle { heard.values == [true] }
                s.expect(heard.values, [true], "the keyboard came to the field at the foot")

                edge.wrappedValue = .none
                try s.settle { try !s.showsEdge(under: row) }
                s.expect(try s.showsEdge(under: row), false, "the edge the state was written")
                s.expect(try s.focused(field), true, "the field keeps the keyboard")
                s.expect(heard.values, [true], "and hears no going")
            },
            onTheKeyboard(aroundTheStack: false), onTheKeyboard(aroundTheStack: true),
            leftAtItsEnd(list: false), leftAtItsEnd(list: true),
            ConformanceCase("aListEndingInAFooterStaysAtItsEndAsItsRoomShrinks", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ]) { s in
                let tall = State(wrappedValue: 40.0)
                s.start(reducesMotion: true) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        ItemsView(0..<60) { Text("Item \($0)").padding(12) }
                            .footer { Text("The end").padding(12) }
                            .id("list")
                    } destination: { _ in Text("Pushed") }
                    .safeAreaInset(edge: .bottom) { Rectangle().fill(.blue).height(tall.wrappedValue).id("player") }
                }
                let player = { () throws -> Rect in try s.place(of: s.element("player")) }
                let apart = { () throws -> Double in
                    let end = try s.place(of: footer(in: s))
                    return try player().y - end.y - end.height
                }
                s.settle { (try? player().height).map { abs($0 - 40) < 1 } == true }
                for _ in 0..<5 {
                    guard (try? apart()).map({ abs($0) < 1 }) != true else { break }
                    try s.perform(.scroll(to: Point(x: 0, y: 100_000)), on: s.element("list"))
                    s.turn()
                }
                s.settle { (try? apart()).map { abs($0) < 1 } == true }
                tall.wrappedValue = 100
                s.settle { (try? player().height).map { abs($0 - 100) < 1 } == true && (try? apart()).map { abs($0) < 1 } == true }
                s.expect(try apart(), 0, within: 1, "the footer on the player still")

                tall.wrappedValue = 40
                s.settle { (try? player().height).map { abs($0 - 40) < 1 } == true && (try? apart()).map { abs($0) < 1 } == true }
                s.expect(try apart(), 0, within: 1, "and as the player gives the room back")
            },
        ]
    }

    /// Rows the user left at their end above a player around their stack stay there as the player grows, which takes the
    /// room from the scroller itself: the last row on the player still.
    @MainActor
    static func leftAtItsEnd(list: Bool) -> ConformanceCase {
        let name = list ? "aListLeftAtItsEndStaysThereAsItsRoomShrinks" : "aScrollerLeftAtItsEndStaysThereAsItsRoomShrinks"
        return ConformanceCase(name, proves: [VerdictSubject(SafeAreaInsetContract.self)]) { s in
            let tall = State(wrappedValue: 40.0)
            @MainActor func content() -> any View {
                if list { return ItemsView(0..<60) { Text("Item \($0)").padding(12) }.id("list") }
                return ScrollView {
                    VStack {
                        Rectangle().fill(.red).height(3000)
                        Rectangle().fill(.green).height(20).id("last")
                    }
                }
                .id("rows")
            }
            s.start(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) { AnyView(content()) } destination: { _ in Text("Pushed") }
                    .safeAreaInset(edge: .bottom) { Rectangle().fill(.blue).height(tall.wrappedValue).id("player") }
            }
            let player = { () throws -> Rect in try s.place(of: s.element("player")) }
            let apart = { () throws -> Double in
                let last = try s.place(of: list ? item(59, in: s) : s.element("last"))
                return try player().y - last.y - last.height
            }
            s.settle { (try? player().height).map { abs($0 - 40) < 1 } == true }
            // The rows are 3020 tall; a list is as tall as its items.
            let rows = try s.element(list ? "list" : "rows")
            let end = list ? 100_000 : 3020 - (try s.place(of: rows).height)
            // A list learns how tall its last items are as they come into sight: the user goes on to its end.
            for _ in 0..<5 {
                guard (try? apart()).map({ abs($0) < 1 }) != true else { break }
                try s.perform(.scroll(to: Point(x: 0, y: end)), on: rows)
                s.turn()
            }
            s.settle { (try? apart()).map { abs($0) < 1 } == true }
            s.expect(try apart(), 0, within: 1, "the last row on the player")

            tall.wrappedValue = 100
            s.settle { (try? player().height).map { abs($0 - 100) < 1 } == true && (try? apart()).map { abs($0) < 1 } == true }
            s.expect(try player().height, 100, within: 1, "the player grew")
            s.expect(try apart(), 0, within: 1, "the last row on it still")

            tall.wrappedValue = 40
            s.settle { (try? player().height).map { abs($0 - 40) < 1 } == true && (try? apart()).map { abs($0) < 1 } == true }
            s.expect(try apart(), 0, within: 1, "and as it gives the room back")
        }
    }

    /// A foot 40 tall under rows run to their last - written on the page's content, or on the stack around its pages -
    /// stands on a keyboard as it comes up and grows, the last row on it still, and where it stood once it goes.
    @MainActor
    static func onTheKeyboard(aroundTheStack: Bool) -> ConformanceCase {
        let name = aroundTheStack ? "aStacksInsetStandsOnTheKeyboard" : "aPagesInsetStandsOnTheKeyboard"
        return ConformanceCase(name, proves: [
            VerdictSubject(SafeAreaInsetContract.self),
        ], needs: [VerdictSubject(ScrollViewContract.scrollOffset)]) { s in
            let offset = State(wrappedValue: Point(x: 0, y: 0))
            @MainActor func rows() -> some View {
                ScrollView {
                    VStack {
                        Rectangle().fill(.red).height(3000)
                        Rectangle().fill(.green).height(20).id("last")
                    }
                }
                .scrollOffset(offset.projectedValue)
                .ignoresSafeArea(.bottom)
            }
            @MainActor func foot() -> some View { Rectangle().fill(.blue).height(40).id("foot") }
            let path = State(wrappedValue: [Int]()).projectedValue
            if aroundTheStack {
                s.start(reducesMotion: true) {
                    NavigationStack(path) { rows() } destination: { _ in Text("Pushed") }
                        .safeAreaInset(edge: .bottom) { foot() }
                }
            } else {
                s.start(reducesMotion: true) {
                    NavigationStack(path) { rows().safeAreaInset(edge: .bottom) { foot() } } destination: { _ in Text("Pushed") }
                }
            }
            let stands = { () throws -> Rect in try s.place(of: s.element("foot")) }
            let apart = { () throws -> Double in
                let last = try s.place(of: s.element("last"))
                return try stands().y - last.y - last.height
            }
            s.settle { (try? stands().height).map { abs($0 - 40) < 1 } == true }
            let alone = try stands().y
            offset.wrappedValue = Point(x: 0, y: 100_000)
            try s.settle { try abs(apart()) < 1 }

            try s.standUnderKeyboard(height: 300)
            try s.settle { try stands().y < alone - 1 && abs(apart()) < 1 }
            let up = try stands().y
            s.expect(try apart(), 0, within: 1, "the last row on the foot, the keyboard up")
            try s.standUnderKeyboard(height: 380)
            try s.settle { try abs(stands().y - (up - 80)) < 1 && abs(apart()) < 1 }
            s.expect(try stands().y, up - 80, within: 1, "on the keyboard as it grows by 80")
            s.expect(try apart(), 0, within: 1, "the last row on it still")
            try s.standUnderKeyboard(height: 0)
            try s.settle { try abs(stands().y - alone) < 1 && abs(apart()) < 1 }
            s.expect(try stands().y, alone, within: 1, "where it stood once the keyboard goes")
        }
    }

    @MainActor
    private static func item(_ position: Int, in harness: CaseHarness) throws -> MountedElement {
        let list = try harness.element("list")
        let items = entries(of: list)?.sections.flatMap(\.items) ?? []
        guard items.indices.contains(position) else { throw StateUIError.noItem("\(position)") }
        return try harness.item(items[position], of: list)
    }

    /// The list's footer, which the list names itself.
    @MainActor
    private static func footer(in harness: CaseHarness) throws -> MountedElement {
        let list = try harness.element("list")
        guard let footer = entries(of: list)?.footer else { throw StateUIError.noItem("footer") }
        return try harness.item(footer, of: list)
    }

    @MainActor
    private static func entries(of list: MountedElement) -> ItemsEntries? {
        list.value(ItemsViewContract.items.token).flatMap(ItemsEntries.init(memberValue:))
    }
}

/// Whether `place` stands `height` tall to a point: a toolkit lays its views out on whole pixels, at 125% four fifths of
/// a point each.
/// Design: docs/design/host/conformance.md#what-a-case-asserts
@MainActor
private func standsTall(_ place: Rect, _ height: Double) -> Bool {
    abs(place.height - height) < 1
}
