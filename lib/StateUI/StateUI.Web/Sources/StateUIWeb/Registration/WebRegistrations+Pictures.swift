// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WebRegistrations {
    /// An Image: the picture it shows, and how it fits its room.
    static func pictures(_ registry: Registry<WebDOMView>) {
        registry.add(ImageContract.self, create: { _ in WebImageView() }) { image in
            image.applies(
                ImageContract.source, ContentModeElementContract.contentMode, VisualElementContract.width,
                VisualElementContract.height
            ) { view, values in
                view.apply(
                    picture: HostPicture(values[ImageContract.source], dark: false),
                    aspect: values[ContentModeElementContract.contentMode] ?? .fit,
                    sideWritten: values[VisualElementContract.width] != nil || values[VisualElementContract.height] != nil)
            }
            image.property(TintElementContract.tint) { view, tint in view.setTint(WebCSS.color(tint?.memberValue)) }
        }
    }
}
