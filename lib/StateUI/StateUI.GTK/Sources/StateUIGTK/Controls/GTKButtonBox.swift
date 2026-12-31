// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A button's own box - its fill, its outline's color and width, and its shape - as a class of the host's style
/// sheet, a `Button`'s and a toggle's button alike: what is nil stays the platform's, and an outline nought wide is
/// none, the theme's neither. The sheet stands over the theme, so the box holds in every state of the button's.
/// Design: docs/design/platforms/gtk/controls.md#a-buttons-box
@MainActor
enum GTKButtonBox {
    /// The class drawing the box; nil where the tree gives none.
    static func style(fill: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) -> String? {
        GTKStyleSheet.box(
            fill: fill.flatMap { GTKBrush($0).firstColor }, stroke: stroke.flatMap { GTKBrush($0).firstColor },
            lineWidth: BoxArithmetic.keepsPlatformOutline(stroke: stroke, width: lineWidth)
                ? nil : BoxArithmetic.outlineWidth(stroke: stroke, width: lineWidth),
            shape: shape.map(BoxArithmetic.outline))
    }
}
