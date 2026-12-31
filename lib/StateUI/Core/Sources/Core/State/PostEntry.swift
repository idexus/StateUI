// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization

/// One part's posts waiting in a mailroom.
protocol PostEntry: Sendable {
    /// Which part of the state it writes; nil for the whole.
    var part: PartPath? { get }

    /// Where its first step stands in the order posted.
    var order: UInt64 { get }

    /// Whether its first step is a value, which replaces what waited before it for its part.
    var replaces: Bool { get }

    /// Whether a change is among its steps: it reads its part as what was posted before it left it.
    var reads: Bool { get }

    /// Each of its steps as an entry of its own, in order.
    var steps: [any PostEntry] { get }

    /// Writes what waits.
    @MainActor func land()
}
