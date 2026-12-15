// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Stands each of its views where a placement layout's arithmetic puts it, one over another - the element a
/// `PlacementLayout` is.
public enum PlacementLayoutContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "PlacementLayout"

    /// StateUI decides its geometry, its arrangement or its composition; a host
    /// draws what was decided.
    public static let layer: ElementLayer = .stateUI

    /// It is a layout; where each child stands is what its layout program answers.
    public static let tiers: [any Tier.Type] = [LayoutContract.self]

    /// Where the parameters rest or are going, one number an axis: the element wears the state of the layout's
    /// parameters, so the host moves them on that state's channel, under the law declared for its binding, and says
    /// where they stand every frame.
    public static let parameters = ElementProperty<Self, [Double]>("parameters", layer: .stateUI)

    /// The hand holding one view by itself: its phase, where it is in the element, how fast it was going as it lets
    /// go, per second, how long it has stood still, in milliseconds, and which view - its place among the
    /// layout's views.
    public static let itemDragUpdated = ElementEvent<Self, (GesturePhase, Point, Point, Double, Int)>(
        "itemDragUpdated", layer: .native)

    /// One of the layout's views was thrown away and has left the layout's room: which view - its place among
    /// the layout's views - the way it went, and how fast the hand let it go, in points a second.
    public static let itemDismissed = ElementEvent<Self, (Int, ScreenDirection, Point)>(
        "itemDismissed", layer: .stateUI)

    /// The layout's arithmetic: the host says the room the element stands in, and reads where each child stands
    /// whenever the arithmetic was worked out again.
    public static let layout = ElementProgram<Self, LayoutProgram>("layout", layer: .stateUI)

    /// Whether the layout turns about its middle where it lays out right to left: its views' places, their move
    /// along and their turn, and the hand over it.
    public static let mirrorsRightToLeft = ElementProperty<Self, Bool>(
        "mirrorsRightToLeft", layer: .stateUI, travels: false)

    /// The layout came to rest - no hand on its parameters, the parameters where they are going, every view at
    /// its place: the parameters' numbers, in their axes' order.
    public static let settled = ElementEvent<Self, [Double]>("settled", layer: .stateUI)

    /// The element's own members.
    public static let members: [any ContractMember] = [
        itemDismissed, itemDragUpdated, layout, mirrorsRightToLeft, parameters, settled,
    ]
}
