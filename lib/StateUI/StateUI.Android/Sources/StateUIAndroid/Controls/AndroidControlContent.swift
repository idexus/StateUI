// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// What a control holding content is placed as: a layout holding Android's own control, the whole of it, and over
/// that the content in the room the control keeps for its words - Android's `Button`, `Switch` and `CheckBox` draw
/// words alone and hold no view. The control under the content stays the control: its face, its ripple, its turn,
/// its focus and its name; a press on the content, which takes none, reaches it.
/// Design: docs/design/platforms/android/controls.md#a-controls-content
@MainActor
final class AndroidControlContent: AndroidSingleChildView {
    private unowned let face: any AndroidContentFace

    init(face: any AndroidContentFace) {
        self.face = face
        super.init()
        holdChildren()
    }

    /// How far over the control's face its content stands in Android's depth, in points: higher than a theme raises
    /// a button, a pressed one too.
    /// Design: docs/design/platforms/android/controls.md#a-controls-content
    static let depth = 64.0

    /// The control first, under its content: Android draws a raised view over the flat ones beside it whatever their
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

    /// The content's size and the control's room round it.
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        let room = face.contentRoom
        let (across, down) = (room.left + room.right, room.top + room.bottom)
        let content = SingleChildArithmetic.size(
            of: items.first, width: width.map { max(0, $0 - across) }, height: height.map { max(0, $0 - down) })
        return Size(width: content.width + across, height: content.height + down)
    }

    /// The control the whole of the holder, the content in the room it keeps for its words.
    override func arrange(in bounds: Rect) {
        let frame = AndroidPixels.frame(bounds, density: density)
        Java.callStatic(
            JavaAPI.views, JavaAPI.placeView, .object(face.reference),
            .int(frame.left), .int(frame.top), .int(frame.right), .int(frame.bottom))
        guard let item = items.first, item.isShown else { return }
        let room = face.contentRoom
        let inside = Rect(
            x: bounds.x + room.left, y: bounds.y + room.top,
            width: max(0, bounds.width - room.left - room.right),
            height: max(0, bounds.height - room.top - room.bottom))
        item.view.layout(SingleChildArithmetic.place(of: item, in: inside, direction: direction))
    }
}
