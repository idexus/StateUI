// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `BottomViewContract` on a host: the view a page declares at its foot stands there as tall as it lays out, the page's
/// content clear above it and growing smaller as it grows; a scroller let under it at its end stays at its end, one
/// elsewhere where it is - a list's as a ScrollView's, its last item brought to rest clear above it, a list that
/// becomes the page's scroller too; the edge it shows over what scrolls under it is the one its view says.
@_spi(Host) public enum BottomViewFamily: ConformanceFamily {
    public static let name = "BottomView"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aPagesContentStandsClearAboveItsBottomView", proves: [VerdictSubject(BottomViewContract.self)]) { s in
                let tall = State(wrappedValue: 40.0)
                s.start {
                    Rectangle()
                        .fill(.red)
                        .id("content")
                        .pageTitle("Foot")
                        .bottomView {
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
                VerdictSubject(BottomViewContract.self),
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
                    .pageTitle("Foot")
                    .bottomView {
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
                VerdictSubject(BottomViewContract.self),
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
                    .pageTitle("Foot")
                    .bottomView {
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
            ConformanceCase("aListUnderItsBottomViewBringsItsLastItemClearAboveIt", proves: [
                VerdictSubject(BottomViewContract.self),
            ], needs: [VerdictSubject(ItemsViewContract.scrollTo), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let handle = Control<ItemsView<Int>>()
                s.start(reducesMotion: true) {
                    Grid {
                        ItemsView(0..<60) { Text("Item \($0)").padding(12) }
                            .control(handle)
                            .id("list")
                    }
                    .ignoresSafeArea(.all)
                    .pageTitle("Foot")
                    .bottomView {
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
                VerdictSubject(BottomViewContract.self),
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
                    .pageTitle("Foot")
                    .bottomView {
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
            ConformanceCase("aStacksBottomViewStandsOnThePageItShows", proves: [VerdictSubject(BottomViewContract.self)]) { s in
                let path = State(wrappedValue: [Int]())
                s.start {
                    NavigationStack(path.projectedValue) {
                        Rectangle().fill(.red).id("root").pageTitle("Root")
                    } destination: { _ in
                        Rectangle().fill(.green).id("pushed").pageTitle("Pushed")
                    }
                    .bottomView {
                        Rectangle()
                            .fill(.blue)
                            .height(40)
                            .id("bar")
                    }
                }
                try s.settle { try standsTall(s.place(of: s.element("bar")), 40) }
                s.expect(try s.place(of: s.element("bar")).height, 40, within: 1, "under the root")

                path.wrappedValue = [1]
                try s.settle { try s.isShown("pushed") && standsTall(s.place(of: s.element("bar")), 40) }
                s.expect(try s.place(of: s.element("bar")).height, 40, within: 1, "under the page pushed")

                path.wrappedValue = []
                try s.settle { try !s.isShown("pushed") && standsTall(s.place(of: s.element("bar")), 40) }
                s.expect(try s.place(of: s.element("bar")).height, 40, within: 1, "under the root again")
            },
            ConformanceCase("aBottomViewsScrollEdgeHoldsWhatItsViewSays", proves: [VerdictSubject(BottomViewContract.scrollEdge)]) { s in
                let edge = State(wrappedValue: ScrollEdgeTreatment.hard)
                s.start {
                    Grid {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(3000)
                        }
                    }
                    .ignoresSafeArea(.all)
                    .pageTitle("Foot")
                    .bottomView(scrollEdge: edge.wrappedValue) {
                        Rectangle()
                            .fill(.blue)
                            .height(40)
                            .id("bar")
                    }
                }
                let bar = try s.element("bar")
                try s.settle { try s.held(BottomViewContract.scrollEdge, on: bar) == .hard }
                s.expect(try s.held(BottomViewContract.scrollEdge, on: bar), .hard, "the edge the view gave")

                edge.wrappedValue = .none
                try s.settle { try s.held(BottomViewContract.scrollEdge, on: bar) == ScrollEdgeTreatment.none }
                s.expect(try s.held(BottomViewContract.scrollEdge, on: bar), ScrollEdgeTreatment.none,
                    "the edge it changed to")
            },
            ConformanceCase("aBottomViewsScrollEdgeFromAStateChangesUnderAFieldKeepingTheKeyboard", proves: [
                VerdictSubject(BottomViewContract.scrollEdge),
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
                    .pageTitle("Foot")
                    .bottomView(scrollEdge: edge.projectedValue) {
                        HStack {
                            ViewDressing.wearing(TextField(typed.projectedValue).placeholder("Message"), handle)
                                .onEvent(FocusElementContract.isFocusedChanged) { heard.values.append($0) }
                                .id("field")
                            Button("Focus", policy: .ignoreWhileRunning) { _ = try await handle.focus() }
                                .id("focus")
                        }
                    }
                }
                let field = try s.element("field")
                try s.settle { try s.held(BottomViewContract.scrollEdge, on: field) == .hard }
                try s.perform(.activate, on: s.element("focus"))
                s.settle { heard.values == [true] }
                s.expect(heard.values, [true], "the keyboard came to the field at the foot")

                edge.wrappedValue = .none
                try s.settle { try s.held(BottomViewContract.scrollEdge, on: field) == ScrollEdgeTreatment.none }
                s.expect(try s.held(BottomViewContract.scrollEdge, on: field), ScrollEdgeTreatment.none,
                    "the edge the state was written")
                s.expect(try s.focused(field), true, "the field keeps the keyboard")
                s.expect(heard.values, [true], "and hears no going")
            },
        ]
    }

    @MainActor
    private static func item(_ position: Int, in harness: CaseHarness) throws -> MountedElement {
        let list = try harness.element("list")
        guard let entries = list.value(ItemsViewContract.items.token).flatMap(ItemsEntries.init(memberValue:)) else {
            throw StateUIError.noItem("\(position)")
        }
        let items = entries.sections.flatMap(\.items)
        guard items.indices.contains(position) else { throw StateUIError.noItem("\(position)") }
        return try harness.item(items[position], of: list)
    }
}

/// Whether `place` stands `height` tall to a point: a toolkit lays its views out on whole pixels, at 125% four fifths of
/// a point each.
/// Design: docs/design/host/conformance.md#what-a-case-asserts
@MainActor
private func standsTall(_ place: Rect, _ height: Double) -> Bool {
    abs(place.height - height) < 1
}
