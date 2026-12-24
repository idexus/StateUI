// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An item whose own size turns where it stands: the list makes room for it as it is now.
extension ItemsViewFamily {
    @MainActor static var itemSizes: [ConformanceCase] {
        [listFollowsItsItems, listFollowsItsHeader, gridRowsFollowTheirItems, gridKeepsItsRowsAsItsFirstItemHides]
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
}

/// What heads a list or a section: words of a height, or a stack holding them.
private struct Head: View {
    let height: Double
    let inside: Bool

    var body: some View {
        if inside { VStack { Text("Head").height(height) } } else { Text("Head").height(height) }
    }
}
