// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension UIKitRegistrations {
    /// An Image - one of the application's pictures, filling its room as its aspect says, its frames running as told.
    static func pictures(_ registry: Registry<UIView>) {
        registry.add(ImageContract.self, create: { _ in UIKitImageView() }) { image in
            image.applies(ImageContract.source, ContentModeElementContract.contentMode) { view, values in
                view.apply(source: values[ImageContract.source], aspect: values[ContentModeElementContract.contentMode] ?? .fit)
            }
            image.property(TintElementContract.tint) { view, tint in
                view.iconTint = tint.flatMap { UIColor(stateUI: $0.memberValue) }
            }
            image.property(ImageContract.isAnimating) { view, playing in view.runsFrames = HostPicture.runsFrames(playing) }
        }
    }
}
#endif
