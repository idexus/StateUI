// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A toggle as a button that stays pressed while it is on - its form on a toolbar: an `android.widget.ToggleButton`,
/// its words its own both ways, where Android's would say its own "on" and "off", and its picture
/// beside them or alone, standing in a button's box as a button stands one.
/// Design: docs/design/platforms/android/controls.md#a-toggle-buttons-words
@MainActor
final class AndroidToggleButtonView: AndroidToggleView {
    init(holdsContent: Bool = false) {
        super.init(form: .button, holdsContent: holdsContent) { _ in Java.new(JavaAPI.toggleButton, JavaAPI.newToggleButton, .object(AndroidRuntime.context)) }
        // A toggle with no words is handed none: Android's own "on" and "off" go as it is made.
        show("")
    }

    /// The picture it shows, as it holds it.
    private var picture: (source: HostPicture, held: AndroidPictures.Held)?

    /// Whether it shows a picture now.
    var showsPictureForTesting: Bool { picture != nil }

    /// The picture it shows now, as the tree named it.
    var pictureForTesting: HostPicture? { picture?.source }

    /// Its own box, drawn as a button's, and the face it stands in: the theme's - its line lit while on - where the
    /// tree paints none; the tree's alone else.
    private var box = AndroidButtonBox()

    /// Where its picture stands of its words, the room between them and the square it fills, in points - the
    /// platform's gap and the picture's own size for nil.
    private var placement: (side: IconSide, spacing: Double?, size: Double?) = (.start, nil, nil)

    /// Where its picture stands, the room beside it and the square it fills.
    func setPlacement(side: IconSide, spacing: Double?, size: Double?) {
        placement = (side, spacing, size)
        place(picture?.held, source: picture?.source)
    }

    /// Its fill: its box is drawn again with it.
    override func setBackground(_ value: MemberValue?) {
        box.fill = value
        drawBox()
    }

    /// Its outline and the shape its box follows, the width in points.
    func setOutline(stroke: MemberValue?, width: Double?, shape: MemberValue?) {
        box.stroke = stroke
        box.lineWidth = width
        box.shape = AndroidShapeDrawable.Shape(container: shape)
        drawBox()
    }

    private func drawBox() {
        guard !ButtonFace(background: box.fill, stroke: box.stroke).isPlatforms else {
            box.forget()
            return showBackground(nil)
        }
        showBackground(box.pressable(density: density, size: placedSize))
    }

    override func sized(width: Int32, height: Int32) {
        box.fit(width: width, height: height)
    }

    /// Its words as they show, the button's on and off alike - a toggle button shows its own otherwise.
    override func show(_ text: String) {
        let string = Java.string(text)
        Java.call(reference, JavaAPI.setTextOn, .object(string))
        Java.call(reference, JavaAPI.setTextOff, .object(string))
        Java.release(local: string)
        super.show(text)
        // Beside its words or alone in the middle: the words decide where it stands.
        if let picture { place(picture.held, source: picture.source) }
    }

    /// Its picture, at its own size: beside its words, or alone in the middle.
    override func show(picture source: HostPicture?) {
        if let picture { AndroidPictures.letGo(picture.held) }
        picture = source.flatMap { source in AndroidPictures.take(source, sample: 1).map { (source, $0) } }
        place(picture?.held, source: source)
    }

    /// Puts the picture on the button on the side its placement says, in its square where one is written.
    private func place(_ held: AndroidPictures.Held?, source: HostPicture?) {
        let own = source.flatMap(AndroidPictures.size(of:))
        let written = AndroidPictures.inSquare(placement.size, size: own, aspect: .fit, density: density)
        let size = written ?? own ?? (width: 0, height: 0)
        let outset = written.map { AndroidPictures.outset(of: source, in: $0) } ?? 0
        withExtendedLifetime(held) {
            Java.callStatic(
                JavaAPI.views, JavaAPI.setIcon, .object(reference), .object(held?.bitmap.reference),
                .int(AndroidButtonView.position(of: placement.side)), .int(iconGap(placement.spacing)),
                .int(size.width), .int(size.height), .int(outset), .int(0), .object(nil), .bool(false), .int(0), .int(0),
                .int(0), .int(0))
        }
    }

    override func detach() {
        if let picture { AndroidPictures.letGo(picture.held) }
        picture = nil
        super.detach()
    }
}
