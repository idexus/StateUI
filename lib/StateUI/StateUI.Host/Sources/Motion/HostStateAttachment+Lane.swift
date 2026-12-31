// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension HostStateAttachment {
    /// What a property bound this way shows of its channel's `numbers`: all of them, or the one lane it wears -
    /// none where the channel has no such lane.
    /// Design: docs/design/host/motion.md#a-control-on-one-lane
    func worn(of numbers: [Double]) -> [Double] {
        guard let lane else { return numbers }

        return numbers.indices.contains(lane) ? [numbers[lane]] : []
    }
}
