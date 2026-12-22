// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A side of a room as it stands on the screen: a view's start and end resolved by its direction.
/// Design: docs/design/host/layout.md#insets-along-a-views-edges
@_spi(Host) public enum RoomSide: Sendable, CaseIterable {
    /// The top.
    case top
    /// The left.
    case left
    /// The bottom.
    case bottom
    /// The right.
    case right

    /// The side `edge` - one edge of a safe area - stands on, its start and end as `direction` lays them out; nil
    /// for no edge or more than one.
    public init?(_ edge: SafeAreaEdges, direction: LayoutDirection) {
        switch edge {
        case .top: self = .top
        case .bottom: self = .bottom
        case .start: self = direction == .rightToLeft ? .right : .left
        case .end: self = direction == .rightToLeft ? .left : .right
        default: return nil
        }
    }

    /// The side `edge` stands on, its start and end as `direction` lays them out.
    public init(_ edge: SafeAreaEdge, direction: LayoutDirection) {
        switch edge {
        case .top: self = .top
        case .bottom: self = .bottom
        case .start: self = direction == .rightToLeft ? .right : .left
        case .end: self = direction == .rightToLeft ? .left : .right
        }
    }

    /// Whether the side runs across the room - the top or the bottom - so what stands on it is as deep as it is
    /// tall, and as wide as the room.
    public var runsAcross: Bool { self == .top || self == .bottom }
}

extension RoomSide {
    /// The edge of a safe area this side is, as `direction` lays the start and the end out.
    public func edge(direction: LayoutDirection) -> SafeAreaEdges {
        switch self {
        case .top: .top
        case .bottom: .bottom
        case .left: direction == .rightToLeft ? .end : .start
        case .right: direction == .rightToLeft ? .start : .end
        }
    }
}
