// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One group of a workspace as its panel's tools and empty state see it.
public struct SplitGroupContext<Item: SplitItem>: Equatable {
    /// The group's identity in its layout.
    public let id: SplitNodeID

    /// The region the group stands in.
    public let region: SplitRegionID

    /// The domain the group's region accepts.
    public let domain: Item.Domain

    /// The selected tab, or nil while the group is empty.
    public let selected: SplitTabContext<Item>?
}
