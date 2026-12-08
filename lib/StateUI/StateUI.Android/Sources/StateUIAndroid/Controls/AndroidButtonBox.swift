// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A button's own box - its fill, its outline and the shape both follow - as one shape under the platform's pressed
/// ripple, a `Button`'s and a toggle's button alike, fitted to each size the button is placed at.
/// Design: docs/design/platforms/android/controls.md#a-buttons-look
@MainActor
struct AndroidButtonBox {
    var fill: MemberValue?
    var stroke: MemberValue?
    var lineWidth: Double?
    var shape = AndroidShapeDrawable.Shape.rectangle

    /// Whether the box draws anything of its own: no outline, a plain rectangle and no fill keep the theme's look.
    var paints: Bool { fill != nil || stroke != nil || shape != .rectangle }

    /// The shape the box is drawn in, and the one its pressed ripple is kept within; none while the theme's look
    /// shows.
    private var drawn: (shape: AndroidShapeDrawable, mask: AndroidShapeDrawable)?

    /// The box drawn at `density` under the platform's ripple, fitted to `size` where the button stands placed.
    mutating func pressable(density: Double, size: (width: Int32, height: Int32)?) -> JavaObject? {
        let shape = AndroidShapeDrawable()
        shape.setStroke(stroke, width: lineWidth, density: density)
        shape.setShape(self.shape, density: density)
        shape.setFill(fill)
        let mask = AndroidShapeDrawable()
        mask.setShape(self.shape, density: density)
        mask.setFill(Color(hex: 0x000000).memberValue)
        drawn = (shape, mask)
        if let size { fit(width: size.width, height: size.height) }
        return withExtendedLifetime((shape, mask)) {
            Java.callStaticObject(
                JavaAPI.views, JavaAPI.pressable,
                .object(AndroidRuntime.context), .object(shape.reference), .object(mask.reference))
        }.map(JavaObject.init)
    }

    /// Lets go of the drawn box: the theme's look shows.
    mutating func forget() {
        drawn = nil
    }

    /// Fits the drawn box to the button's size in pixels.
    func fit(width: Int32, height: Int32) {
        drawn?.shape.fit(width: width, height: height)
        drawn?.mask.fit(width: width, height: height)
    }
}
