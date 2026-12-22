// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ScrollEdgeContract` on a host: a view's word on how rows passing some edges of its room show turns those edges
/// alone, the last word naming one saying it, and an inset shows the edge a word says over what passes under it - rows
/// scrolled there, or content that does not scroll - and none for none, as a state writes it.
@_spi(Host) public enum ScrollEdgeFamily: ConformanceFamily {
    public static let name = "ScrollEdge"

    public static var cases: [ConformanceCase] {
        [
            turnsWithItsRows(list: false), turnsWithItsRows(list: true),
            ConformanceCase("aWordTurnsTheEdgesItNamesAlone", proves: [
                VerdictSubject(ScrollEdgeContract.self), VerdictSubject(ScrollEdgeContract.edges),
            ]) { s in
                let named = State(wrappedValue: ScrollEdgeTreatment.none)
                s.start {
                    ScrollView { Rectangle().fill(.red).height(2000) }.id("scroller")
                        .ignoresSafeArea(.vertical)
                        .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(40).id("heading") }
                        .safeAreaInset(edge: .bottom) { Rectangle().fill(.blue).height(40).id("footing") }
                        .scrollEdge(.hard)
                        .scrollEdge(named.projectedValue, at: .top)
                        .width(300).height(180)
                }
                let (heading, footing) = (try s.element("heading"), try s.element("footing"))
                try s.settle { try abs(s.place(of: footing).height - 40) < 1 }
                try s.perform(.scroll(to: Point(x: 0, y: 60)), on: s.element("scroller"))
                for (word, drawn) in [(ScrollEdgeTreatment.none, false), (.hard, true)] {
                    named.wrappedValue = word
                    try s.settle { try s.showsEdge(under: heading) == drawn && s.showsEdge(under: footing) }
                    s.expect(try s.showsEdge(under: heading), drawn, "the edge the last word names, the word \(word)")
                    s.expect(try s.showsEdge(under: footing), true, "the other by the word before it")
                }
            },
            shows("anInsetShowsTheEdgeOfRowsScrolledUnderIt", scrolls: true),
            shows("anInsetShowsTheEdgeOfStillContentUnderIt", scrolls: false),
        ]
    }

    /// A panel whose heading stands over its content - rows scrolled 60 under it, or a picture that does not scroll -
    /// showing an edge while the word asks for one: hard, the platform's own, none between them.
    @MainActor
    private static func shows(_ name: String, scrolls: Bool) -> ConformanceCase {
        ConformanceCase(name, proves: [VerdictSubject(ScrollEdgeContract.treatment)]) { s in
            let treatment = State(wrappedValue: ScrollEdgeTreatment.hard)
            s.start {
                Grid {
                    if scrolls {
                        ScrollView { Rectangle().fill(.red).height(2000) }.id("scroller")
                    } else {
                        Rectangle().fill(.red)
                    }
                }
                .ignoresSafeArea(.top)
                .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(40).id("heading") }
                .scrollEdge(treatment.projectedValue, at: .top)
                .width(300).height(180)
            }
            let heading = try s.element("heading")
            try s.settle { try abs(s.place(of: heading).height - 40) < 1 }
            if scrolls {
                s.turn()
                s.expect(try s.showsEdge(under: heading), false, "nothing drawn while nothing passes under")
                try s.perform(.scroll(to: Point(x: 0, y: 60)), on: s.element("scroller"))
            }
            for (word, drawn) in [(ScrollEdgeTreatment.hard, true), (.none, false), (.automatic, true)] {
                treatment.wrappedValue = word
                try s.settle { try s.showsEdge(under: heading) == drawn }
                s.expect(try s.showsEdge(under: heading), drawn, "an edge, the word \(word)")
            }
            guard scrolls else { return }
            try s.perform(.scroll(to: .zero), on: s.element("scroller"))
            try s.settle { try !s.showsEdge(under: heading) }
            s.expect(try s.showsEdge(under: heading), false, "and none with the rows back at rest")
        }
    }
}

extension ScrollEdgeFamily {
    /// Rows come and gone under an inset at the foot, nothing scrolled: its edge shows once they go on under it, and
    /// goes as they end above it.
    @MainActor
    private static func turnsWithItsRows(list: Bool) -> ConformanceCase {
        ConformanceCase(list ? "anInsetsEdgeTurnsAsItemsComeWithNoScroll" : "anInsetsEdgeTurnsAsRowsComeWithNoScroll", proves: [
            VerdictSubject(ScrollEdgeContract.treatment),
        ]) { s in
            let rows = State(wrappedValue: 1)
            s.start(reducesMotion: true) {
                Grid {
                    if list {
                        ItemsView(0..<rows.wrappedValue) { Text("Item \($0)").height(30) }
                    } else {
                        ScrollView { Rectangle().fill(.red).height(Double(rows.wrappedValue) * 30) }
                    }
                }
                .ignoresSafeArea(.bottom)
                .safeAreaInset(edge: .bottom) { Rectangle().fill(.blue).height(40).id("footing") }
                .scrollEdge(.hard, at: .bottom)
                .width(300).height(180)
            }
            let footing = try s.element("footing")
            try s.settle { try abs(s.place(of: footing).height - 40) < 1 }
            s.expect(try s.showsEdge(under: footing), false, "one row, ending above it")
            for (count, drawn) in [(30, true), (1, false)] {
                rows.wrappedValue = count
                try s.settle { try s.showsEdge(under: footing) == drawn }
                s.expect(try s.showsEdge(under: footing), drawn, "\(count) rows, nothing scrolled")
            }
        }
    }
}
