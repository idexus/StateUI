// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a view carried whole compares of the controls holding it: one disabled by a stated value or enabled as a
/// bound state says, and a toggle holding it in its content, on or off by a stated value or as a bound state says.
/// Another key describes the views in it again; a bound state's writes reach its readers by their reads.
/// Design: docs/design/core/identity-and-diffing.md#carrying-a-view
enum BranchKey: Hashable {
    /// Disabled by a stated value.
    case statedOff
    /// Enabled as the state bound to it says.
    case enabledBy(ObjectIdentifier)
    /// A toggle holding the view in its content, stated on or off.
    case ownerStated(NodeType, on: Bool)
    /// A toggle holding the view in its content, on or off as the state bound to it says.
    case ownerTurnedBy(NodeType, ObjectIdentifier)
}
