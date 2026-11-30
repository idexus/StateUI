// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One open tab's identity, application value and current assignment in a workspace.
public struct SplitTabContext<Item: SplitItem>: Equatable {
    /// The identity of this opening for its lifetime in the layout.
    public let id: SplitTabID

    /// The value supplied by the application when it opened the tab.
    public let item: Item

    /// The group holding this opening, when assigned.
    public let groupID: SplitNodeID?

    /// The region holding this opening, when assigned.
    public let regionID: SplitRegionID?
}
