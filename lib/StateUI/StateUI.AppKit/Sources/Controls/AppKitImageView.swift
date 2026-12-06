// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native image surface with the same four scaling choices on every host: fitted, stretched and centered by the
/// native view's own scaling, and covering the room where the host layer places it (`PictureArithmetic.place`),
/// which no scaling of AppKit's does.
/// Design: docs/design/host/layout.md#a-picture
@MainActor
final class AppKitImageView: AppKitPanelView, AppKitPictureResolving {
    private let imageView = NSImageView()

    private(set) var aspect: ContentMode = .fit

    /// The color an icon, a template, is drawn in; nil for the words' color. Any other picture draws its own.
    var tint: NSColor? {
        didSet { imageView.contentTintColor = tint ?? .labelColor }
    }

    /// The picture as given; a drawing - an SVG's, a PDF's - is shown as pixels of the size it stands at.
    private(set) var image: NSImage?

    /// What the image view shows: the picture, or a drawing's pixels.
    var shownImage: NSImage? { imageView.image }

    /// The drawings of the picture shown and on their way, by their pixels across and down.
    private var rasters = PictureRasters()

    var animationPlaying: Bool { imageView.animates }
    var renderedImageFrame: NSRect { imageView.frame }
    var nativeImageScaling: NSImageScaling { imageView.imageScaling }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = true
        imageView.imageAlignment = .alignCenter
        // An icon, a template, stands in the words' color; any other picture draws its own.
        imageView.contentTintColor = .labelColor
        addSubview(imageView)
        // The panel is the one element assistive technology meets for the picture, an image named by the icon's own
        // words unless the author's stand: what is said of it - words, being left out, steps - reaches it alone.
        // Design: docs/design/platforms/appkit/views.md#accessibility-on-the-control
        imageView.setAccessibilityElement(false)
        imageView.cell?.setAccessibilityElement(false)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
    }

    /// The author's words, else the picture's own - an icon's description.
    override func accessibilityLabel() -> String? {
        super.accessibilityLabel() ?? imageView.image?.accessibilityDescription
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitImageView is created in code")
    }

    /// Resolves a picture's file name against the application's resources -
    /// the host's to answer, since the files and the cache over them are its.
    var picture: ((HostPicture) -> NSImage?)?

    func apply(image: NSImage?, aspect: ContentMode, animationPlaying: Bool) {
        let imageChanged = self.image !== image
        self.image = image
        if imageChanged {
            rasters = PictureRasters()
            imageView.image = image
        }
        imageView.animates = animationPlaying
        self.aspect = aspect

        if imageChanged { invalidateMeasurements() }
        needsLayout = true
    }

    /// The picture as its contract names it - a named file, a platform icon or
    /// bytes - which this host resolves.
    ///
    /// A registration hands a view the values its members declare, and an
    /// `ImageSource` crosses as one of those - so resolving it belongs to the
    /// side holding the application's resources, which is why `picture` is
    /// given rather than found.
    ///
    /// - Parameters:
    ///   - source: the picture, or none to show nothing.
    ///   - aspect: how it fills the room it is given.
    ///   - animationPlaying: whether an animated picture runs.
    func apply(source: ImageSource?, aspect: ContentMode, animationPlaying: Bool) {
        apply(
            image: source.flatMap { HostPicture($0.memberValue) }.flatMap { picture?($0) },
            aspect: aspect,
            animationPlaying: animationPlaying)
    }

    override var intrinsicContentSize: NSSize {
        image?.size ?? .zero
    }

    override func layout() {
        super.layout()
        imageView.frame = bounds
        switch aspect {
        case .fit:
            imageView.imageScaling = .scaleProportionallyUpOrDown
        case .fill:
            let size = image?.size ?? .zero
            imageView.frame = NSRect(placed: PictureArithmetic.place(
                Size(width: Double(size.width), height: Double(size.height)),
                in: Size(width: Double(bounds.width), height: Double(bounds.height)), aspect: .fill))
            imageView.imageScaling = .scaleAxesIndependently
        case .stretch:
            imageView.imageScaling = .scaleAxesIndependently
        case .center:
            imageView.imageScaling = .scaleNone
        }
        showPixels()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }

    /// A drawing stands as pixels of the size it is shown at, made away from the main thread - the picture standing as
    /// it is meanwhile - and again only as it crosses a step of its pixels, by the host layer's rules
    /// (`PictureArithmetic.vectorPixels`, `PictureRasters`): AppKit draws an image view again whenever a transform
    /// above it moves, and a drawing made anew each time, or on the main thread, drops frames.
    /// Design: docs/design/platforms/appkit/views.md#a-drawn-picture
    private func showPixels() {
        guard let image, image.isDrawing else { return }
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let room = imageView.frame.size
        let wanted = PictureArithmetic.vectorPixels(
            Size(width: Double(image.size.width), height: Double(image.size.height)),
            in: Size(width: Double(room.width), height: Double(room.height)), aspect: aspect, scale: Double(scale))
        guard wanted.width >= 1, wanted.height >= 1, let pixels = rasters.asks(for: wanted) else { return }

        let size = NSSize(width: pixels.width / Double(scale), height: pixels.height / Double(scale))
        let picture = AppKitSendableImage(image: image)
        // The work holds the drawing, never the view: one the tree dropped meanwhile goes, and the pixels to nobody.
        Task.detached(priority: .userInitiated) { [weak self] in
            let made = AppKitSendableImage(image: Self.pixels(of: picture.image, size: size, pixels: pixels))
            await self?.take(made.image, of: picture.image, pixels: pixels)
        }
    }

    /// The pixels made for `image`, shown where they are still the ones on their way.
    private func take(_ made: NSImage?, of image: NSImage?, pixels: Size) {
        guard image === self.image else { return }
        guard let made else { return rasters.lost(pixels) }
        guard rasters.landed(pixels) else { return }
        imageView.image = made
    }

    /// `image` drawn into `pixels` across and down, standing `size` big - on any thread.
    nonisolated private static func pixels(of image: NSImage?, size: NSSize, pixels: Size) -> NSImage? {
        guard let image else { return nil }
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(pixels.width), pixelsHigh: Int(pixels.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        bitmap.size = size
        guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        image.draw(in: NSRect(origin: .zero, size: size))
        NSGraphicsContext.restoreGraphicsState()
        let shown = NSImage(size: size)
        shown.addRepresentation(bitmap)
        return shown
    }
}

/// A picture handed between the main thread and the one drawing it: neither changes it.
private struct AppKitSendableImage: @unchecked Sendable {
    let image: NSImage?
}

#endif
