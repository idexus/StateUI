// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// What a button holding content is placed as: a layout holding Android's own button, the whole of it, and over
/// that the content inside the button's padding - Android's `Button` draws words alone and holds no view. The
/// button under the content stays the control: its face, its ripple, its focus and its name.
/// Design: docs/design/platforms/android/controls.md#a-buttons-content
@MainActor
final class AndroidButtonContent: AndroidSingleChildView {
    private unowned let face: AndroidButtonView

    init(face: AndroidButtonView) {
        self.face = face
        super.init()
        holdChildren()
    }

    /// How far over the button's face its content stands in Android's depth, in points: higher than a theme raises
    /// a button, a pressed one too.
    /// Design: docs/design/platforms/android/controls.md#a-buttons-content
    static let depth = 64.0

    /// The button first, under its content: Android draws a raised view over the flat ones beside it whatever their
    /// order, and the theme raises a button, so the content stands above it in depth and casts no shadow there.
    override func holdChildren() {
        let content = heldViews().map(\.outermost)
        for view in content {
            Java.call(view, JavaAPI.setTranslationZ, .float(Float(pixels(Self.depth))))
            Java.call(view, JavaAPI.setOutlineAmbientShadowColor, .int(0))
            Java.call(view, JavaAPI.setOutlineSpotShadowColor, .int(0))
        }
        let children = Java.array(of: JavaAPI.view, [face.reference] + content)
        Java.call(reference, JavaAPI.setChildren, .object(children))
        Java.release(local: children)
    }

    /// The room the button keeps between its edges and what it shows, in points.
    private var room: (left: Double, top: Double, right: Double, bottom: Double) {
        func points(_ method: jmethodID) -> Double { Double(Java.callInt(face.reference, method)) / density }
        return (points(JavaAPI.getPaddingLeft), points(JavaAPI.getPaddingTop), points(JavaAPI.getPaddingRight),
                points(JavaAPI.getPaddingBottom))
    }

    /// The content's size and the button's padding round it.
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        let room = room
        let (across, down) = (room.left + room.right, room.top + room.bottom)
        let content = SingleChildArithmetic.size(
            of: items.first, width: width.map { max(0, $0 - across) }, height: height.map { max(0, $0 - down) })
        return Size(width: content.width + across, height: content.height + down)
    }

    /// The button the whole of the holder, the content inside its padding.
    override func arrange(in bounds: Rect) {
        let frame = AndroidPixels.frame(bounds, density: density)
        Java.callStatic(
            JavaAPI.views, JavaAPI.placeView, .object(face.reference),
            .int(frame.left), .int(frame.top), .int(frame.right), .int(frame.bottom))
        guard let item = items.first, item.isShown else { return }
        let room = room
        let inside = Rect(
            x: bounds.x + room.left, y: bounds.y + room.top,
            width: max(0, bounds.width - room.left - room.right),
            height: max(0, bounds.height - room.top - room.bottom))
        item.view.layout(SingleChildArithmetic.place(of: item, in: inside, direction: direction))
    }
}
