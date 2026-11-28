// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension TextLook {
    /// The size and the weight words stand at: the tree's where it gives them, else their style's on the platform -
    /// `roleSize` and `roleWeight` - else nil for the host's own.
    /// Design: docs/design/host/tree.md#a-text-role
    public func standing(roleSize: Double?, roleWeight: FontWeight?) -> (size: Double?, weight: FontWeight?) {
        (size ?? roleSize, weight ?? roleWeight)
    }
}
