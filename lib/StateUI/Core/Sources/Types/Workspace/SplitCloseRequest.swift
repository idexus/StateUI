// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What the user asks to close in a workspace, before anything closes: a tab, or a panel with every tab it holds, and
/// the items they open. A workspace's `onCloseRequested` answers it; an answer that comes after the tab moved to
/// another panel, the panel's tabs changed or the layout was restored closes nothing.
///
///     .onCloseRequested { request in
///         request.items.allSatisfy { !documents.isDirty($0) }
///     }
public struct SplitCloseRequest<Item: SplitItem> {
    /// The tab or the panel asked about.
    public let source: SplitSource

    /// The openings it would close, in their panel's order.
    public let tabs: [SplitTabID]

    /// Their items, in the same order.
    public let items: [Item]
}
