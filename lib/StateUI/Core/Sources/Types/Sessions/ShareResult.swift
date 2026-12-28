// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What the platform confirmed when a share sheet closed. No result guarantees delivery.
public enum ShareResult: Int32, Sendable {
    /// The platform reported that the sharing activity completed.
    case completed = 0

    /// A target was chosen. The platform cannot report how its activity ended.
    case targetSelected = 1

    /// The platform reported cancellation.
    case cancelled = 2

    /// The sheet or its window went away without confirming a choice.
    case unconfirmed = 3
}

extension ShareResult: HostRepresentable {}
