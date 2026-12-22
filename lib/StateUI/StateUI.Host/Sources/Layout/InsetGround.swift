// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The ground an inset's layer draws under itself while content passes under it, the same on every host: one for
/// every run of insets touching one another, drawn by the innermost of them, under the others and over the content.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@_spi(Host) public struct InsetGround: Equatable, Sendable {
    /// The side of the room the layer stands at.
    public let side: RoomSide
    /// Where the ground stands, in the layer's own coordinates: out past the layer under the insets it touches, to
    /// the bar outside them.
    public let frame: Rect
    /// How the content passing under it shows; never `.none`, which draws no ground.
    public let treatment: ScrollEdgeTreatment
    /// Whether the edge's one line stands along its inner side: the innermost ground's alone.
    public let holdsLine: Bool
}
