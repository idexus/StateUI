// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One renderer result delivered directly to a native Swift host.
@_spi(Host) public struct HostRender: Sendable {
    /// The generation the host should retain after applying this result.
    public let generation: Int32

    /// Whether the root patch completely describes the current tree.
    public let complete: Bool

    /// The root element's sparse patch.
    public let root: HostPatch

    /// The elements standing that came back where one of their authored identity left, each with the id a host
    /// knows that one by - the whole table in every render, read as an element is made.
    /// Design: docs/design/core/identity-and-diffing.md#an-identity-that-comes-back
    public let returnsAs: [ElementID: ElementID]

    /// The presentation changes made since the render before, in the order made: what this render's writes
    /// start under each aimed view is what each waits for.
    /// Design: docs/design/core/journeys.md#a-change-and-what-it-started
    public let changes: [HostPresentationChange]

    /// The movements sent to a view's property that are stopped, in the order asked: applied before `root`.
    /// Design: docs/design/core/acts.md#a-movement-sent-to-a-property
    public let stops: [HostPropertyStop]

    /// Every property of a view that is read as the host shows it, in the tree's order - the whole set, said
    /// where it changed since the render before and by every complete message; nil where it stands as said.
    /// Design: docs/design/core/journeys.md#a-reading-of-what-a-view-shows
    public let reads: [HostPropertyRead]?
}
