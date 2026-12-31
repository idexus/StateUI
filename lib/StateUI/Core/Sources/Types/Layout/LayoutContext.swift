// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The proposed size and ordered children shared by measurement and placement.
/// Use this protocol to compute the layout's size and child placements with one function.
///
///     Layout(parts) { part in
///         Text(part)
///     } placements: { context in
///         plan(context).placements
///     }
///     .measure { context in
///         plan(context).size
///     }
///
///     func plan(_ context: some LayoutContext<String>) -> (size: Size, placements: [Placement]) { … }
///
/// During measurement either dimension of `proposal` can be nil.
/// During placement both dimensions match the actual bounds.
/// Design: docs/design/views/layout.md#one-plan-for-both
public protocol LayoutContext<ID> {
    /// What makes a view of the layout itself.
    associatedtype ID: Hashable

    /// The room offered: as the layout is measured, or the room it stands in as it is placed.
    var proposal: LayoutProposal { get }

    /// The layout's views, in the items' order.
    var subviews: LayoutSubviews<ID> { get }
}

extension LayoutPlacementContext: LayoutContext {
    /// The room the layout stands in, offered whole: its width and its height.
    public var proposal: LayoutProposal {
        LayoutProposal(width: bounds.width, height: bounds.height)
    }
}

extension LayoutMeasurementContext: LayoutContext {}
