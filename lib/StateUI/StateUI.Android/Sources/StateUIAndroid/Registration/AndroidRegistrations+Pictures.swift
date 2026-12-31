// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AndroidRegistrations {
    /// A picture: a named one from the application's resources, a platform icon, or bytes in memory.
    static func pictures(_ registry: Registry<AndroidView>) {
        registry.add(ImageContract.self, create: { _ in AndroidImageView() }) { image in
            image.applies(
                ImageContract.source, ContentModeElementContract.contentMode, VisualElementContract.width,
                VisualElementContract.height
            ) { view, values in
                view.apply(
                    picture: HostPicture(values[ImageContract.source], dark: false),
                    aspect: values[ContentModeElementContract.contentMode] ?? .fit,
                    sideWritten: values[VisualElementContract.width] != nil || values[VisualElementContract.height] != nil)
            }
            image.property(TintElementContract.tint) { view, tint in view.tint = tint.flatMap { AndroidView.argb($0.memberValue) } }
            image.property(ImageContract.isAnimating) { view, playing in view.isAnimating = HostPicture.runsFrames(playing) }
        }
    }
}
