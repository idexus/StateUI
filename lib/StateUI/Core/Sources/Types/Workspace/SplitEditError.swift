// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The reason a workspace edit was rejected. A rejected edit leaves the layout and its revision intact.
public enum SplitEditError: Error, Equatable, Sendable {
    /// The tab, group or branch being edited no longer exists.
    case missingSource

    /// The destination no longer exists.
    case missingTarget

    /// The destination region does not accept the source's domain.
    case incompatibleDomain

    /// An insertion position or pair of neighbors no longer belongs to the destination.
    case staleTarget

    /// Moving a subtree there would make it its own ancestor.
    case cycle

    /// The operation cannot use this kind of node or destination.
    case unsupportedTarget

    /// An archive this layout cannot unarchive: another version, a reference to nothing, an opening placed twice, an
    /// item in a region of another domain, or a length that is no length. The layout stays as it was.
    case invalidArchive

    /// A bookmark names a resource for which the application gives no item.
    case unknownResource
}
