// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AppKitRegistrations {
    /// A picture: a named one from the application's resources, a platform icon, or bytes in memory.
    ///
    /// What crosses is the SOURCE - a name, an icon or bytes - so the view is
    /// handed it and resolves it through the picture the host gave it - the resources and
    /// the cache over them are the runtime's, and a registration is made once
    /// for the whole process.
    static func pictures(_ registry: Registry<NSView>) {
        registry.add(ImageContract.self, create: { _ in AppKitImageView() }) { image in
            image.applies(
                ImageContract.source, ContentModeElementContract.contentMode, ImageContract.isAnimating) { view, values in
                view.apply(
                    source: values[ImageContract.source],
                    aspect: values[ContentModeElementContract.contentMode] ?? .fit,
                    animationPlaying: HostPicture.runsFrames(values[ImageContract.isAnimating]))
            }
            image.property(TintElementContract.tint) { view, tint in view.tint = tint.flatMap { nsColor($0.memberValue) } }
        }
    }
}

#endif
