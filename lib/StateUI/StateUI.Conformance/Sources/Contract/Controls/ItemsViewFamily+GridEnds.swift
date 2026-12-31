// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A grid standing at its end as the columns its width holds turn: the same items in more rows, or in fewer.
extension ItemsViewFamily {
    @MainActor static var gridEnds: [ConformanceCase] {
        [gridStaysAtItsEnd(leftByTheUser: true), gridStaysAtItsEnd(leftByTheUser: false), gridKeepsItsColumns]
    }

    /// A grid's items stand in the columns their places give them, the first of every row at its start, as the grid is
    /// scrolled to an item in no first column and the columns its width holds turn under it.
    @MainActor private static var gridKeepsItsColumns: ConformanceCase {
        ConformanceCase("aGridsItemsStandInTheirColumnsWhereverItIsScrolled", proves: [
            VerdictSubject(ItemsViewContract.itemsLayout),
        ], needs: [VerdictSubject(ItemsViewContract.scrollTo)]) { s in
            let width = State(wrappedValue: 300.0)
            let handle = Control<ItemsView<Int>>()
            s.start(reducesMotion: true) {
                VStack {
                    ItemsView(0..<200) { Text("Item \($0)").height(44) }
                        .layout(.grid(minimumItemWidth: 90, spacing: 0))
                        .control(handle).id("list").width(width.wrappedValue).height(220)
                    Button("To the hundredth", policy: .ignoreWhileRunning) { try await handle.scroll(to: 100, alignment: .center) }
                        .id("go")
                }
            }
            s.settle { (try? item(0, in: s)) != nil }
            /// The items standing in the list's room, and those of them out of their column where it holds `columns`.
            let standing = { (columns: Int) throws -> (items: [Int], astray: [Int]) in
                let list = try s.place(of: s.element("list"))
                let places = (0..<200).compactMap { each -> (item: Int, x: Double)? in
                    guard let place = try? s.place(of: item(each, in: s)), place.y >= list.y - 1,
                          place.y + place.height <= list.y + list.height + 1 else { return nil }
                    return (each, place.x - list.x)
                }
                let wide = list.width / Double(columns)
                return (places.map(\.item), places.filter { abs($0.x - Double($0.item % columns) * wide) > 1 }.map(\.item))
            }
            try s.perform(.activate, on: s.element("go"))
            s.settle { (try? standing(3))?.items.contains(100) == true }
            for (said, wide, columns) in [
                ("scrolled to the hundredth", 300.0, 3), ("grown narrower", 200, 2), ("wide again", 300, 3), ("wider still", 400, 4),
            ] {
                width.wrappedValue = wide
                s.settle { (try? standing(columns)).map { $0.items.count >= columns && $0.astray.isEmpty } == true }
                let (items, astray) = try standing(columns)
                s.expect(items.count >= columns, true, "\(said): its items show")
                s.expect(astray, [], "\(said): the items out of their columns")
            }
        }
    }

    /// A grid left at its end - by the user, or by the program's scroll to its last item - stays there as a rail beside it
    /// takes a column and gives it back, and as the grid itself grows narrower. The user leaves it there before each turn:
    /// the turn before stood the last item, and an item stood stands again by itself.
    @MainActor private static func gridStaysAtItsEnd(leftByTheUser: Bool) -> ConformanceCase {
        let name = leftByTheUser ? "aGridLeftAtItsEndStaysThereAsItsColumnsTurn" : "aGridScrolledToItsEndStaysThereAsItsColumnsTurn"
        return ConformanceCase(name, proves: [
            VerdictSubject(ItemsViewContract.itemsLayout),
        ], needs: [VerdictSubject(SafeAreaInsetContract.self)]
            + (leftByTheUser ? [] : [VerdictSubject(ItemsViewContract.scrollTo)])) { s in
            let (rail, width) = (State(wrappedValue: 0.0), State(wrappedValue: 300.0))
            let handle = Control<ItemsView<Int>>()
            s.start(reducesMotion: true) {
                VStack {
                    ItemsView(0..<60) { Text("Item \($0)").height(44) }
                        .layout(.grid(minimumItemWidth: 90, spacing: 0))
                        .control(handle).id("list")
                        .ignoresSafeArea(.start)
                        .safeAreaInset(edge: .start) { Rectangle().fill(.blue).width(rail.wrappedValue).id("rail") }
                        .width(width.wrappedValue).height(220)
                    Button("To the end", policy: .ignoreWhileRunning) { try await handle.scroll(to: 59, alignment: .end) }.id("go")
                }
            }
            s.settle { (try? item(0, in: s)) != nil }
            let apart = { () throws -> Double in
                let (list, last) = (try s.place(of: s.element("list")), try s.place(of: item(59, in: s)))
                return list.y + list.height - last.y - last.height
            }
            let rests = { (try? apart()).map { abs($0) < 1 } == true }
            let leave = {
                for _ in 0..<5 {
                    try s.perform(.scroll(to: Point(x: 0, y: 100_000)), on: s.element("list"))
                    s.turn()
                    guard !rests() else { break }
                }
            }
            if leftByTheUser { try leave() } else { try s.perform(.activate, on: s.element("go")) }
            s.settle { rests() }
            s.expect(try apart(), 0, within: 1, "the last item at the grid's end")

            // Of sixty items the last three share a row of three, and the last two a row of two.
            let columns = { () throws -> Int in
                let last = try s.place(of: item(59, in: s)).y
                return try (55...59).filter { abs(try s.place(of: item($0, in: s)).y - last) < 1 }.count
            }
            for (said, railed, wide, held) in [
                ("a rail took a column", 100.0, 300.0, 2), ("the rail gave it back", 0, 300, 3),
                ("the grid grew narrower", 0, 200, 2), ("and wide again", 0, 300, 3),
            ] {
                if leftByTheUser { try leave() }
                (rail.wrappedValue, width.wrappedValue) = (railed, wide)
                s.settle { (try? columns()) == held && rests() }
                s.expect(try? columns(), held, "\(said): its columns")
                s.expect(try? apart(), 0, within: 1, said)
            }

            // Turned again and again before it stands, as a window's edge drags it: a scroll under way meets another room.
            for (turn, wide) in [200.0, 300, 200, 300, 200, 300, 200].enumerated() {
                if leftByTheUser, turn == 0 { try leave() }
                width.wrappedValue = wide
                for _ in 0...(turn % 3) { s.turn() }
            }
            s.settle { (try? columns()) == 2 && rests() }
            s.expect(try? columns(), 2, "turned quickly: its columns")
            s.expect(try? apart(), 0, within: 1, "turned quickly")
        }
    }
}
