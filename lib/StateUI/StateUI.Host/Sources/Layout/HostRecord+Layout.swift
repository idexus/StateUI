// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension HostRecord {
    /// What every host records alike of a custom layout: its parameters animated by the host layer's channel, which
    /// every host runs. What the hand moves of it each host records itself, by what its toolkit tells of the hand.
    /// Design: docs/design/views/layout.md#the-element
    public static let layout: [HostRecord] = [
        .complete(LayoutContract.parameters),
        .complete(LayoutContract.layout),
        .complete(LayoutContract.mirrorsRightToLeft),
    ]

    /// What every host records alike of a layout's bodies: the host layer places every layout's children, and
    /// brings each onto its place as its body says.
    /// Design: docs/design/host/motion.md#a-child-that-is-a-body
    public static let layoutBodies: [HostRecord] = [
        .complete(LayoutElementContract.layoutBodies),
    ]

    /// What every host records alike of an inset: its chain, and an arrangement's own insets, stand by the host layer's
    /// one operation each, while no style names an inset - a modifier writes it, and no type stands for it in a style.
    /// Design: docs/design/host/layout.md#an-inset-chain
    public static let safeAreaInset: [HostRecord] = [
        .complete(SafeAreaInsetContract.edge),
        .complete(SafeAreaInsetContract.spacing),
        .notPlanned(StyledElementContract.style, on: SafeAreaInsetContract.self, reason: "An inset is written by a "
            + "modifier, and no style names it: a style names a kind of view by its type, and none stands for an inset."),
    ]

    /// What every host records alike of a word on scroll edges: the host layer finds the nearest word for each edge and
    /// tells every bar and inset there how it shows. A host whose platform's bars keep an edge of their own says what
    /// is `missing`.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    public static func scrollEdge(missing: String? = nil) -> [HostRecord] {
        [.complete(ScrollEdgeContract.edges),
         missing.map { .partial(ScrollEdgeContract.treatment, missing: $0) } ?? .complete(ScrollEdgeContract.treatment)]
    }
}
