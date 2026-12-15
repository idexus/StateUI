// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a layout's arithmetic and its `measure` are both handed - the room offered and the views - so one plan of
/// yours places the views and says the layout's size.
///
///     PlacementLayout(parts) { part in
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
/// Measured, a side of `proposal` is nil where the layout is offered none; placed, the room it stands in is offered
/// whole, both sides known.
/// Design: docs/design/views/placement-layout.md#one-plan-for-both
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
