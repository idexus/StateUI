// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// An Image: its picture and how it fills its room.
    static func pictures(_ registry: Registry<GTKView>) {
        registry.add(ImageContract.self, create: { _ in GTKImageView() }) { image in
            image.applies(ImageContract.source, ContentModeElementContract.contentMode) { view, values in
                view.apply(
                    picture: HostPicture(values[ImageContract.source], dark: false),
                    aspect: values[ContentModeElementContract.contentMode] ?? .fit)
            }
            // An icon, the theme's symbolic one, in its tint; nil draws it in the words' color.
            image.property(TintElementContract.tint) { view, tint in
                view.wordsColor = tint.flatMap { GTKBrush.rgba($0.memberValue) }
            }
        }
    }
}
