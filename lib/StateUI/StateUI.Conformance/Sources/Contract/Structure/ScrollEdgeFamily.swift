// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ScrollEdgeContract` on a host: a view's word on how rows passing some edges of its room show is held for those
/// edges as the view says it, and one lent by a state follows the state as it is written.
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
        ]
    }
}
