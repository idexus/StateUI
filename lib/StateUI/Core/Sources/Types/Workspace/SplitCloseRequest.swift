// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What the user asks to close in a workspace, before anything closes: a tab, or a group with every tab it holds, and
/// the items they open. A workspace's `onCloseRequested` answers it; an answer that comes after the tab moved to
/// another group, the group's tabs changed or the layout was unarchived closes nothing.
///
///     .onCloseRequested { request in
///         request.items.allSatisfy { !documents.isDirty($0) }
///     }
public struct SplitCloseRequest<Item: SplitItem> {
    /// The tab or the group asked about.
    public let source: SplitSource

    /// The openings it would close, in their group's order.
    public let tabs: [SplitTabID]

    /// Their items, in the same order.
    public let items: [Item]
}
