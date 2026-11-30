// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The tree a layout with two arrangements shows: the landscape one where its workspace is wider than tall, the
/// portrait one where it is taller than wide. A square keeps the tree it showed.
public enum SplitVariant: Hashable, Sendable {
    /// The arrangement for a workspace wider than it is tall.
    case landscape

    /// The arrangement for a workspace taller than it is wide.
    case portrait
}
