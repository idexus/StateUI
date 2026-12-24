// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Whose value a picker shows: the state it is tied to, and how many times that began anew. A choice a toolkit keeps until
/// the user confirms it is of the value it was opened for, and of no other the picker came to show since.
/// Design: docs/design/host/runtime.md#a-day-and-a-time
@_spi(Host) public struct PickedValue: Equatable, Sendable {
    let state: Int32
    let generation: Int
}

@_spi(Host) extension MountedElement {
    /// Whose value this picker shows on `property`; nil for one no state holds.
    public func pickedValue(_ property: PropertyKey) -> PickedValue? {
        guard let tie = driven[property], let core = tree?.core else { return nil }
        return PickedValue(state: tie.state, generation: core.generation(of: tie.state))
    }
}
