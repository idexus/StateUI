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
    /// The color the ground takes its hue from: what the page it stands on stands on (`pageHue`), as the page's
    /// bars take theirs; nil for the platform's own.
    public let hue: MemberValue?

    /// How thick the blur a host draws under an edge is: the rows show through it blurred, not hidden.
    public static let blur = Blur.Thickness.regular

    /// How much of the page's own color tints that blur, so the rows blur in the page's hue.
    public static let tint = 0.5

    /// Where the edge's line stands, in the layer's own coordinates: along the ground's inner side, one thick; nil
    /// where another ground holds it. A host drawing one stands it over the inset, which may be opaque.
    public var lineFrame: Rect? {
        guard holdsLine else { return nil }
        return switch side {
        case .top: Rect(x: frame.x, y: frame.y + frame.height - 1, width: frame.width, height: 1)
        case .bottom: Rect(x: frame.x, y: frame.y, width: frame.width, height: 1)
        case .left: Rect(x: frame.x + frame.width - 1, y: frame.y, width: 1, height: frame.height)
        case .right: Rect(x: frame.x, y: frame.y, width: 1, height: frame.height)
        }
    }
}
