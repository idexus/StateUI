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
            if scrolls { try s.perform(.scroll(to: Point(x: 0, y: 60)), on: s.element("scroller")) }
            for (word, drawn) in [(ScrollEdgeTreatment.hard, true), (.none, false), (.automatic, true)] {
                treatment.wrappedValue = word
                try s.settle { try s.showsEdge(under: heading) == drawn }
                s.expect(try s.showsEdge(under: heading), drawn, "an edge, the word \(word)")
            }
        }
    }
}
