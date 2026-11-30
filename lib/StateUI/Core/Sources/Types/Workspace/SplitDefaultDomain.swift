// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The domain used when the application places all of its items in the same kind of region.
public enum SplitDefaultDomain: Hashable, Codable, Sendable {
    /// Content accepted by an unqualified group preset.
    case content
}
