// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a split view or a workspace hands the differ beside its children: the drawing inside the dividers laid
/// between them, and a workspace's arrangement of its places. A class, so a node, copied on every level of the walk,
/// carries one reference for both; never changed once made, so copies of a node share nothing that moves.
/// Design: docs/design/core/identity-and-diffing.md#a-node-stays-small
final class SplitDescription {
    /// The drawing inside each divider; nil for the host's own.
    let dividerDrawing: (@MainActor (SplitDividerContext) -> [Node])?
    /// A workspace's arrangement and the preview of a drop under way, given the elements its children became.
    let arrangement: (@MainActor ((SplitPlace) -> ElementID?) -> (SplitWorkspaceArrangement, SplitWorkspacePreview?))?
    /// A workspace's dividers, each its place and the direction it runs, which the differ lays after its children.
    let workspaceDividers: [(place: SplitPlace, direction: Orientation)]
    /// The layout a split view is lent, which it shows and the user's sizes are written into; nil for its own.
    let layout: Binding<SplitViewLayout>?

    init(dividerDrawing: (@MainActor (SplitDividerContext) -> [Node])? = nil,
         arrangement: (@MainActor ((SplitPlace) -> ElementID?) -> (SplitWorkspaceArrangement, SplitWorkspacePreview?))? = nil,
         workspaceDividers: [(place: SplitPlace, direction: Orientation)] = [], layout: Binding<SplitViewLayout>? = nil) {
        self.dividerDrawing = dividerDrawing
        self.arrangement = arrangement
        self.workspaceDividers = workspaceDividers
        self.layout = layout
    }
}
