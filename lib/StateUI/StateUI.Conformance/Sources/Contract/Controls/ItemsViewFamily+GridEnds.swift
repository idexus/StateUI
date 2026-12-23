// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A grid standing at its end as the columns its width holds turn: the same items in more rows, or in fewer.
extension ItemsViewFamily {
    @MainActor static var gridEnds: [ConformanceCase] {
        [gridStaysAtItsEnd(leftByTheUser: true), gridStaysAtItsEnd(leftByTheUser: false)]
    }

    /// A grid left at its end - by the user, or by the program's scroll to its last item - stays there as a rail beside it
    /// takes a column and gives it back, and as the grid itself grows narrower.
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
            if leftByTheUser {
                for _ in 0..<5 {
                    guard !rests() else { break }
                    try s.perform(.scroll(to: Point(x: 0, y: 100_000)), on: s.element("list"))
                    s.turn()
                }
            } else {
                try s.perform(.activate, on: s.element("go"))
            }
            s.settle { rests() }
            s.expect(try apart(), 0, within: 1, "the last item at the grid's end")

            for (said, railed, wide) in [
                ("a rail took a column", 100.0, 300.0), ("the rail gave it back", 0, 300), ("the grid grew narrower", 0, 200),
                ("and wide again", 0, 300),
            ] {
                (rail.wrappedValue, width.wrappedValue) = (railed, wide)
                s.settle { (try? s.place(of: s.element("list")).width).map { abs($0 - wide) < 1 } == true && rests() }
                s.turn()
                s.expect(try apart(), 0, within: 1, said)
            }
        }
    }
}
