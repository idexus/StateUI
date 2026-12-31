// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// An Image: an `android.widget.ImageView` showing a picture - the application's, the platform's icon, or bytes -
/// cut to its bounds.
/// Design: docs/design/platforms/android/drawing.md#pictures
@MainActor
final class AndroidImageView: AndroidView {
    /// The picture, as the tree names it; nil for none.
    private(set) var picture: HostPicture?

    /// The color an icon of the platform's is drawn in, as Android's packed ARGB; nil for the theme's color of words.
    /// A picture of the application's keeps its own colors.
    var tint: Int32? {
        didSet { if tint != oldValue, held != nil { show(held?.bitmap) } }
    }

    /// How the picture fills the view.
    private var aspect: ContentMode = .fit

    /// The picture's size in pixels, at the display's density; zero for none.
    private var pictureSize: (width: Int32, height: Int32) = (0, 0)

    /// The picture is held read at one pixel in `sample` across and down; 0 while none is held.
    private var sample: Int32 = 0
    private var held: AndroidPictures.Held?

    /// The thinning of a reading on its way to the view; 0 while none is.
    private var awaited: Int32 = 0

    /// How many pixels an icon's canvas stands past the square it is fitted in, where a side of the image is
    /// written; 0 for any other picture, or one at its own size.
    private var outset: Int32 = 0

    /// The picture as a drawing of frames, where it has more than one; nil for a still picture.
    private var frames: JavaObject?

    /// Whether a picture with frames runs them; standing, it stands on the one it reached.
    var isAnimating = HostPicture.runsFrames(nil) {
        didSet { if isAnimating != oldValue { runFrames() } }
    }

    /// Whether the drawing shown runs its frames, as Android holds it.
    var running: Bool { frames.map { Java.callBool($0.reference, JavaAPI.framesRunning) } ?? false }

    init() {
        super.init { _ in Java.new(JavaAPI.imageView, JavaAPI.newImageView, .object(AndroidRuntime.context)) }
        Java.call(reference, JavaAPI.setCropToPadding, .bool(true))
    }

    /// Told the picture is another, which may be another size: the layouts around the view measure it again.
    var onSized: (@MainActor () -> Void)?

    /// Shows `picture`, filling its room as `aspect` says; it is read once the view's size is known.
    func apply(picture: HostPicture?, aspect: ContentMode, sideWritten: Bool = false) {
        if picture != self.picture {
            letGoOfPicture()
            self.picture = picture
            pictureSize = picture.flatMap(AndroidPictures.size(of:)) ?? (0, 0)
            frames = picture.flatMap(AndroidPictures.animation)
            Java.call(reference, JavaAPI.setImageBitmap, .object(nil))
            if let frames {
                Java.call(reference, JavaAPI.setImageDrawable, .object(frames.reference))
                runFrames()
            }
            onSized?()
        }
        if aspect != self.aspect {
            self.aspect = aspect
            Java.call(reference, JavaAPI.requestLayout)
        }
        Java.call(reference, JavaAPI.setScaleType, .object(Self.scaleTypes[aspect]!.reference))
        // An icon's live area fills the square a written side fits it in, its margin past it uncut where it is fitted.
        let side = Double(pictureSize.width) * AndroidPictures.iconLiveArea
        let canvas = PictureArithmetic.imageCanvas(
            for: picture, in: Rect(x: 0, y: 0, width: side, height: side), sideWritten: sideWritten,
            live: AndroidPictures.iconLiveArea)
        let outset = AndroidPixels.size(-canvas.x)
        Java.call(reference, JavaAPI.setCropToPadding, .bool(outset == 0 || aspect == .fill || aspect == .stretch))
        guard outset != self.outset else { return }
        self.outset = outset
        if let held { show(held.bitmap) }
    }

    /// The picture's own size, within what each spec allows: the bitmap is read at the host's density,
    /// which Android's measure would scale a second time.
    override func measure(width: Int32, height: Int32) -> (width: Int32, height: Int32) {
        func resolved(_ spec: Int32, _ natural: Int32) -> Int32 {
            switch AndroidViewConstants.mode(spec) {
            case AndroidViewConstants.exactly: AndroidViewConstants.size(spec)
            case AndroidViewConstants.atMost: min(natural, AndroidViewConstants.size(spec))
            default: natural
            }
        }

        let size = (width: resolved(width, pictureSize.width), height: resolved(height, pictureSize.height))
        // A StateUI layout measures a height it has not settled; only a size given whole is where it shows.
        if AndroidViewConstants.mode(width) == AndroidViewConstants.exactly, AndroidViewConstants.mode(height) == AndroidViewConstants.exactly {
            show(at: size)
        }
        return super.measure(
            width: AndroidViewConstants.spec(AndroidViewConstants.exactly, size.width),
            height: AndroidViewConstants.spec(AndroidViewConstants.exactly, size.height))
    }

    override func layout(_ place: Rect) {
        show(at: (AndroidPixels.size(place.width, density: density), AndroidPixels.size(place.height, density: density)))
        super.layout(place)
    }

    /// Holds the picture at the fewest pixels a view `shown` big needs: read at once the first time, then again only
    /// for more, beside the UI thread while the view shows what it holds - a size in motion never waits on it.
    /// Design: docs/design/platforms/android/drawing.md#pictures
    private func show(at shown: (width: Int32, height: Int32)) {
        // A drawing of frames is shown whole: no bitmap of it is read.
        guard frames == nil, let picture, pictureSize.width > 0, shown.width > 0, shown.height > 0 else { return }

        let needed = aspect == .center ? 1 : AndroidPictures.sample(picture, size: pictureSize, shown: shown)
        if sample == 0 {
            hold(AndroidPictures.take(picture, sample: needed), at: needed)
        } else if needed < (awaited == 0 ? sample : awaited) {
            awaited = needed
            if let taken = AndroidPictures.takeLater(picture, sample: needed, for: self) { hold(taken, at: needed) }
        }
    }

    /// A reading of the view's picture landed: shown where the view still waits for it.
    func landed(_ reading: AndroidPictures.Reading) {
        guard reading.picture == picture, reading.sample == awaited else { return }
        hold(AndroidPictures.take(reading.picture, sample: reading.sample), at: reading.sample)
    }

    /// Shows `taken`, read at one pixel in `sample`, and lets go of what the view held.
    private func hold(_ taken: AndroidPictures.Held?, at sample: Int32) {
        show(taken?.bitmap)
        letGoOfPicture()
        (held, self.sample) = (taken, sample)
    }

    /// Starts or stops the frames of the drawing shown.
    private func runFrames() {
        guard let frames else { return }
        Java.call(frames.reference, isAnimating ? JavaAPI.startFrames : JavaAPI.stopFrames)
    }

    /// Shows `bitmap` drawn at the host's density, as the picture was read and measured, not at the system's; an
    /// icon in the theme's color, its canvas `outset` past the square it is fitted in. A drawing of frames stands
    /// in its place.
    private func show(_ bitmap: JavaObject?) {
        guard frames == nil else { return }
        Java.frame {
            let drawable = bitmap.flatMap { bitmap in
                Java.callStaticObject(
                    JavaAPI.views, JavaAPI.pictureDrawable, .object(AndroidRuntime.context), .object(bitmap.reference))
            }
            if let drawable {
                Java.call(drawable, JavaAPI.setTargetDensity, .int(AndroidPictures.displayDensity))
                // An icon's drawing wears the theme's color of words; its tint, where one is said, stands in its place.
                // On the view a tint list would take the theme's color off the drawing once cleared.
                if case .icon = picture, let tint {
                    let list = Java.callStaticObject(JavaAPI.colorStateList, JavaAPI.colorStateListOf, .int(tint))
                    Java.call(drawable, JavaAPI.setBitmapTintList, .object(list))
                    Java.release(local: list)
                }
            }
            let shown = drawable.flatMap { drawable in
                Java.callStaticObject(JavaAPI.views, JavaAPI.outsetDrawable, .object(drawable), .int(outset))
            }
            Java.call(reference, JavaAPI.setImageDrawable, .object(shown))
        }
    }

    /// Lets go of the picture the view holds, and of any reading on its way to it.
    private func letGoOfPicture() {
        if let held { AndroidPictures.letGo(held) }
        (held, sample, awaited) = (nil, 0, 0)
    }

    override func detach() {
        super.detach()
        letGoOfPicture()
        frames.map { Java.call($0.reference, JavaAPI.stopFrames) }
        frames = nil
    }

    /// Android's scaling for each of StateUI's four.
    private static let scaleTypes: [ContentMode: JavaObject] = [
        .fit: Java.staticObject(JavaAPI.scaleType, "FIT_CENTER", "Landroid/widget/ImageView$ScaleType;"),
        .fill: Java.staticObject(JavaAPI.scaleType, "CENTER_CROP", "Landroid/widget/ImageView$ScaleType;"),
        .stretch: Java.staticObject(JavaAPI.scaleType, "FIT_XY", "Landroid/widget/ImageView$ScaleType;"),
        .center: Java.staticObject(JavaAPI.scaleType, "CENTER", "Landroid/widget/ImageView$ScaleType;"),
    ]
}
