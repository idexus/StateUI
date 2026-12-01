// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Who a child of a workspace surface is: a group's panel or header, an opening's content, or the divider after
/// one child of a branch. A place keeps its native view while the logical tree around it changes.
/// Design: docs/design/host/workspace.md#one-element-many-places
enum SplitPlace: Hashable {
    case frame(SplitNodeID)
    case header(SplitNodeID)
    /// An opening's content, known by its item too: another item under the same number in a layout made anew is
    /// other content, and hands it nothing of its own.
    case content(SplitTabID, item: AnyHashable)
    case empty(SplitNodeID)
    case tab(SplitTabID)
    case tools(SplitNodeID)
    case menu(SplitNodeID)
    case divider(SplitNodeID, after: SplitNodeID)
    case preview
    case picker
}
