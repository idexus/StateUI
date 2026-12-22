// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ScrollEdgeContract` on a host: a view's word on how rows passing some edges of its room show is held for those
/// edges as the view says it, one lent by a state follows the state as it is written, and an inset shows the edge it
/// says over what passes under it - rows scrolled there, or content that does not scroll - and none for none.
@_spi(Host) public enum ScrollEdgeFamily: ConformanceFamily {
    public static let name = "ScrollEdge"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aWordHoldsTheEdgesItNames", proves: [
                VerdictSubject(ScrollEdgeContract.self), VerdictSubject(ScrollEdgeContract.edges),
            ]) { s in
                s.start {
                    Grid {
                        ScrollView { Rectangle().fill(.red).height(2000) }
                    }
                    .ignoresSafeArea(.vertical)
                    .scrollEdge(.hard, at: .top)
                    .pageTitle("Edges")
                }
                let word = try s.element(ofType: .scrollEdge)
                try s.settle { try s.held(ScrollEdgeContract.edges, on: word) == .top }
                s.expect(try s.held(ScrollEdgeContract.edges, on: word), .top, "the top alone")
            },
            ConformanceCase("aWordFromAStateFollowsTheState", proves: [VerdictSubject(ScrollEdgeContract.treatment)]) { s in
                let treatment = State(wrappedValue: ScrollEdgeTreatment.hard)
                s.start {
                    Grid {
                        ScrollView { Rectangle().fill(.red).height(2000) }
                    }
                    .ignoresSafeArea(.vertical)
                    .scrollEdge(treatment.projectedValue)
                    .pageTitle("Edges")
                }
                let word = try s.element(ofType: .scrollEdge)
                try s.settle { try s.held(ScrollEdgeContract.treatment, on: word) == .hard }
                s.expect(try s.held(ScrollEdgeContract.treatment, on: word), .hard, "the treatment the view gave")

                treatment.wrappedValue = ScrollEdgeTreatment.none
                try s.settle { try s.held(ScrollEdgeContract.treatment, on: word) == ScrollEdgeTreatment.none }
                s.expect(try s.held(ScrollEdgeContract.treatment, on: word), ScrollEdgeTreatment.none,
                         "and the one the state was given")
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
                .safeAreaInset(edge: .top, spacing: 0) { Rectangle().fill(.blue).height(40).id("heading") }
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
