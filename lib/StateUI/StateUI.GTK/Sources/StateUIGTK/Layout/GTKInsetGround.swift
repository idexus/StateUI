// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// What an inset's layer draws while content passes under it, as libadwaita draws a raised bar: the header bar's
/// ground under the inset, in the page's hue where it says one, and along its inner side the bar's shadow - or, for a
/// hard edge, its border.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@MainActor
struct GTKInsetGround {
    let ground: InsetGround

    /// How far a raised bar's shadow falls past it: GNOME's own.
    private static let shadow = (offset: 2.0, blur: 4.0)

    /// Draws it for `widget`, a panel whose children stand over it.
    func draw(_ snapshot: OpaquePointer, on widget: GTKWidget) {
        let frame = Self.graphene(ground.frame)
        let surface = GTKBrush.themed("headerbar_bg_color", on: widget)
        if ground.holdsLine, ground.treatment != .hard { drawShadow(snapshot, on: widget) }
        for color in [surface, ground.hue.flatMap(GTKBrush.rgba)].compactMap({ $0 }) {
            GTKBrush.solid(color).paint(snapshot, frame)
        }
        let name = ground.treatment == .hard ? "headerbar_darker_shade_color" : "headerbar_shade_color"
        guard let line = ground.lineFrame, let color = GTKBrush.themed(name, on: widget) else { return }
        GTKBrush.solid(color).paint(snapshot, Self.graphene(Self.past(line, ground.side, by: 1)))
    }

    /// The shadow past the ground's inner side alone.
    private func drawShadow(_ snapshot: OpaquePointer, on widget: GTKWidget) {
        guard let line = ground.lineFrame, var color = GTKBrush.themed("headerbar_shade_color", on: widget) else { return }
        let (offset, blur) = Self.shadow
        let across = ground.side.runsAcross
        let reach = offset + blur
        var strip = Self.graphene(Rect(
            x: ground.side == .right ? line.x - reach : line.x, y: ground.side == .bottom ? line.y - reach : line.y,
            width: across ? line.width : reach + 1, height: across ? reach + 1 : line.height))
        let past = Self.past(Rect(x: 0, y: 0, width: 0, height: 0), ground.side, by: offset)
        var outline = BoxShape.rectangle.rounded(Self.graphene(ground.frame))
        gtk_snapshot_push_clip(snapshot, &strip)
        gtk_snapshot_append_outset_shadow(snapshot, &outline, &color, Float(past.x), Float(past.y), 0, Float(blur))
        gtk_snapshot_pop(snapshot)
    }

    /// `frame` moved `distance` in from `side` of the room.
    private static func past(_ frame: Rect, _ side: RoomSide, by distance: Double) -> Rect {
        let (x, y): (Double, Double) = switch side {
        case .top: (0, distance)
        case .bottom: (0, -distance)
        case .left: (distance, 0)
        case .right: (-distance, 0)
        }
        return Rect(x: frame.x + x, y: frame.y + y, width: frame.width, height: frame.height)
    }

    private static func graphene(_ rect: Rect) -> graphene_rect_t {
        graphene_rect_t(
            origin: graphene_point_t(x: Float(rect.x), y: Float(rect.y)),
            size: graphene_size_t(width: Float(rect.width), height: Float(rect.height)))
    }
}
