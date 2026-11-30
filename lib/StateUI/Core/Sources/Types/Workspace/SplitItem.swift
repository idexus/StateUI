// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An application value that a workspace can open in a region accepting its domain.
/// A new opening gets a new tab identity, even when two openings carry equal items.
public protocol SplitItem: Hashable {
    /// The kind of content that may share a region.
    associatedtype Domain: Hashable = SplitDefaultDomain

    /// The domain a region must accept to hold this item. It stays the same while the item is open.
    var splitDomain: Domain { get }
}

extension SplitItem where Domain == SplitDefaultDomain {
    /// The domain shared by all items in a workspace with a single kind of content.
    public var splitDomain: Domain { .content }
}
