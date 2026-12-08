// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A button's own box - its fill, its outline and the shape both follow - written into the keys its style reads, a
/// `Button`'s and a toggle's button alike: nil for the platform's own, an outline nought wide for none at all
/// (`BoxArithmetic.keepsPlatformOutline`). Its corners round as far as its size holds them
/// (`BoxArithmetic.cornerRadius`), a capsule's by half its shorter side; an oval, which a button's corners cannot draw,
/// is a brush holding the fill and the outline at its size.
/// Design: docs/design/platforms/winui/controls.md#a-button
@MainActor
enum WinUIButtonBox {
    /// Paints `view`'s box, and again at each new size where it follows the size; a toggle's button `whileOnToo`
    /// wears it while on too.
    static func paint(
        _ view: WinUIView, background: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?,
        whileOnToo: Bool = false
    ) {
        let outlined = shape.map(BoxArithmetic.outline)
        let (fill, outline) = (WinUIBrush(background), WinUIBrush(stroke))
        let width = BoxArithmetic.keepsPlatformOutline(stroke: stroke, width: lineWidth)
            ? -1 : BoxArithmetic.outlineWidth(stroke: stroke, width: lineWidth)
        let rounds = outlined.map { $0 != .rectangle } ?? false
        view.paint(.look, followsSize: fill.followsSize || outline.followsSize || rounds) { [weak view] size in
            guard let handle = view?.handle else { return }
            let radius = outlined.map {
                BoxArithmetic.cornerRadius(of: $0, width: size.width, height: size.height)
            } ?? -1
            fill.withRelayBrush(over: size) { fill in
                outline.withRelayBrush(over: size) { outline in
                    stateui_winui_button_set_look(
                        handle, fill, outline, width, radius, outlined == .ellipse, size.width, size.height,
                        PressedFillArithmetic.underPointer, PressedFillArithmetic.pressed, whileOnToo)
                }
            }
        }
    }
}
