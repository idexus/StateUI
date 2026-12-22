// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How the host says a channel's run ended - what answers the movement's waiter. Its number is what crosses.
/// Design: docs/design/core/channels.md#a-movements-result
@_spi(Host) public enum HostMotionResult: Int32, CaseIterable, Sendable {
    /// The lanes stand at the destination, having traveled there or been put there at once.
    case reached = 0

    /// A newer destination, a written value, the user's hand or an engine taking the state over took the lanes.
    case superseded = 1

    /// A stop ended it.
    case stopped = 2

    /// The channel's last receiver left.
    case detached = 3
}

extension HostMotionResult {
    /// What a waiter is answered.
    var result: MotionResult {
        switch self {
        case .reached: .reached
        case .superseded: .superseded
        case .stopped: .stopped
        case .detached: .detached
        }
    }
}
