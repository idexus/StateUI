// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A shape filled and outlined: a layout's box, drawn behind its children.
/// Design: docs/design/platforms/winui/drawing.md#a-box-and-its-brush
@MainActor
final class WinUIBoxView: WinUIView {
    /// Whether the shape is an ellipse; a rectangle, rounded or not, is the other element.
    let isEllipse: Bool

    private var painted: (outline: BoxShape, fill: WinUIBrush, stroke: WinUIBrush, width: Double)?

    init(ellipse: Bool) {
        isEllipse = ellipse
        super.init { _ in stateui_winui_box_make(ellipse ? .ellipse : .rectangle) }
    }

    /// Paints the shape, written only where it differs from what was; its corners round as far as its size holds
    /// them, a capsule's by half its shorter side, at each size it takes - and a brush of one color is written once.
    /// Design: docs/design/platforms/winui/layout.md#what-ends-a-pass
    func paint(outline: BoxShape, fill: WinUIBrush, stroke: WinUIBrush, width: Double) {
        if let painted, painted.outline == outline, painted.fill == fill, painted.stroke == stroke,
           painted.width == width { return }

        painted = (outline, fill, stroke, width)
        rounded = nil
        let rounds = outline != .rectangle && outline != .ellipse
        let brushesFollow = fill.followsSize || stroke.followsSize
        let paint: (Size) -> Void = { [weak self] size in
            guard let self else { return }
            let radius = Self.radius(of: outline, at: size)
            guard radius != rounded || brushesFollow else { return }
            let paintedOnce = rounded != nil
            rounded = radius
            if paintedOnce, !brushesFollow { return stateui_winui_box_round(handle, radius) }
            fill.withRelayBrush(over: size) { fill in
                stroke.withRelayBrush(over: size) { stroke in
                    stateui_winui_box_set(handle, radius, fill, stroke, width)
                }
            }
        }
        repaint = paint
        self.paint(.shape, followsSize: brushesFollow || rounds, paint)
    }

    /// Paints the shape at a size, written only where that changes something.
    private var repaint: ((Size) -> Void)?

    /// The box is about to be placed at `size`, as its layout measured: a capsule's corners are rounded for it before its
    /// first place, so the pass placing it writes nothing; other corners stand as they are said.
    func expect(_ size: Size) {
        if placed == nil, painted?.outline == .capsule { repaint?(size) }
    }

    /// The corners' radius last written; nil before the shape is painted.
    private var rounded: Double?

    /// The corners' radius at `size`; as they are said while the box has no place yet, a capsule's none.
    private static func radius(of outline: BoxShape, at size: Size) -> Double {
        guard size == .zero, outline != .capsule else {
            return outline.relay(width: size.width, height: size.height).radius
        }
        return outline.relay(width: .greatestFiniteMagnitude, height: .greatestFiniteMagnitude).radius
    }
}
