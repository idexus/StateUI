// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `BarScrollEdgeElementContract` on a host: the edge of the bar an arrangement declares holds what the tree gives
/// it, and what the tree changes it to, on every element wearing the tier.
@_spi(Host) public enum BarScrollEdgeElementFamily: ConformanceFamily {
    public static let name = "BarScrollEdgeElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(BarScrollEdgeElementContract.self).map { element in
            MemberCases.holds(
                BarScrollEdgeElementContract.barScrollEdge, on: element, .hard, then: ScrollEdgeTreatment.none, with: [],
                page: BarElementFamily.declaring(_:_:beside:), late: true, aspect: "holdsWhatTheTreeGivesAndChanges")
        }
    }
}
