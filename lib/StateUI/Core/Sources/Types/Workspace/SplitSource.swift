// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An existing tab, group or branch that a workspace edit acts on.
public enum SplitSource: Equatable, Sendable {
    /// One opening, identified independently of its current group.
    case tab(SplitTabID)

    /// A complete group or branch of the region's tree.
    case node(SplitNodeID)
}
