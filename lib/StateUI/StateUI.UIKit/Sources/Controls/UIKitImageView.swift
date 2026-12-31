// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An Image: a `UIImageView` showing one of the application's pictures - its dark one where the user's appearance is
/// dark - an icon, or bytes, filling its room as its aspect says.
@MainActor
final class UIKitImageView: UIImageView, UIKitSteppable, UIKitSizedByItself {
    /// What a reader's step performs, while the element says it is adjustable.
    var stepAction: ((AccessibilityAdjustment) -> Void)?

    override func accessibilityIncrement() { stepAction?(.increment) }

    override func accessibilityDecrement() { stepAction?(.decrement) }

    private var source: ImageSource?

    /// Whether the picture shown is an icon of the platform's, which is drawn in a color; any other draws its own.
    private var isIcon = false

    /// Whether a picture with frames runs them; standing, it stands on the one it reached.
    var runsFrames = HostPicture.runsFrames(nil) {
        didSet { if runsFrames != oldValue { showFrames() } }
    }

    /// When the frames running set out, on the media clock.
    private var setOut = 0.0

    /// The color an icon is drawn in; nil for the color of the words around it.
    var iconTint: UIColor? {
        didSet { showTint() }
    }

    /// Draws an icon in its tint or the words' color, and any other picture in its own.
    private func showTint() {
        tintColor = isIcon ? iconTint ?? .label : nil
    }

    init() {
        super.init(frame: .zero)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: UIKitImageView, _) in view.showPicture() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitImageView is made in code")
    }

    /// Told the picture is another - another appearance's too - which may be another size: the layouts around the
    /// view measure it again.
    var onSized: (@MainActor () -> Void)?

    /// The picture and how it fills the room it stands in.
    func apply(source: ImageSource?, aspect: StateUI.ContentMode) {
        self.source = source
        contentMode = switch aspect {
        case .fit: .scaleAspectFit
        case .fill: .scaleAspectFill
        case .stretch: .scaleToFill
        case .center: .center
        }
        clipsToBounds = aspect == .fill
        showPicture()
    }

    private func showPicture() {
        guard let source else {
            image = nil
            return
        }
        let dark = traitCollection.userInterfaceStyle == .dark
        let picture = HostPicture(source, dark: dark)
        image = picture.flatMap(UIKitRuntime.image)
        let frames = picture.flatMap(UIKitRuntime.frames)
        stopAnimating()
        animationImages = frames?.images
        animationDuration = frames?.duration ?? 0
        // An icon is drawn in its tint, else the color of the words around it - not the accent.
        isIcon = if case .icon = picture { true } else { false }
        showTint()
        invalidateIntrinsicContentSize()
        onSized?()
        showFrames()
    }

    /// Runs the picture's frames, or stands them on the one they reached - the first of them where they run again.
    /// Design: docs/design/platforms/uikit/drawing.md#a-pictures-frames
    private func showFrames() {
        guard let frames = animationImages, frames.count > 1, animationDuration > 0 else { return }
        if runsFrames, !isAnimating {
            startAnimating()
            setOut = CACurrentMediaTime()
        } else if !runsFrames, isAnimating {
            let shares = (CACurrentMediaTime() - setOut) / animationDuration * Double(frames.count)
            let reached = Int(shares.rounded(.down)) % frames.count
            image = frames[reached]
            stopAnimating()
            animationImages = Array(frames[reached...] + frames[..<reached])
        }
    }
}
#endif
