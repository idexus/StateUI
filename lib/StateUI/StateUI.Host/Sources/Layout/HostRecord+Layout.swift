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
}
