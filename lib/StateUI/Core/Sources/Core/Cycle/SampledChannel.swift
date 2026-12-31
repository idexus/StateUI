// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The same ordered input for an engine and a drawing, including a single axis of a larger state.
@MainActor
struct SampledChannel {
    let channel: ConsumedChannel
    let lane: Int?
    let sample: () -> ChannelSample?
}
