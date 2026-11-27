// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The element's part in its layout's motion: its children traveling to their places, fading in as it joins, and
/// a change of visibility crossed - each by the host layer's rule.
/// Design: docs/design/platforms/uikit/motion.md
extension UIKitElement {
    /// Hands a layout what its children travel under, and tells it a patch reached it.
    func configureLayoutMotion() {
        guard let layout = view as? UIKitLayoutView else { return }
        layout.places.travelingLayouts = host?.runtime.travelingLayouts
        layout.places.layoutMotion = element.layoutMotion
        layout.places.patchArrived()
    }

    /// Whether the element may come moving as it is given its first place, by the host layer's rule.
    var entersMoving: Bool {
        drawing != nil && element.entersMoving(presentsOpacity: TravelingProperties.presents(.opacity, on: type))
    }

    /// Brings the element in as it is given its first place, by the host layer's rule.
    func enter(_ entry: LayoutEntry) {
        guard entersMoving, let drawing else { return }
        element.enter(drawing, as: entry, presentsOpacity: TravelingProperties.presents(.opacity, on: type))
    }

    /// Crosses a change of visibility by the host layer's rule; as a fade out ends, the layout closes over it.
    func crossVisibility() {
        guard let drawing else { return }
        element.crossVisibility(drawing, closingIn: (layoutParent?.view as? UIKitLayoutView)?.places)
    }

    /// The element whose layout places this one: the nearest above it with a view (`MountedElement.layoutParent`).
    var layoutParent: UIKitElement? {
        element.layoutParent?.native as? UIKitElement
    }
}

/// A view fades by its drawing: its own opacity, whether UIKit shows it, and whether it takes a touch.
extension UIKitViewDrawing: FadingView {
    var isShown: Bool { view?.isHidden == false }

    func setShown(_ shown: Bool) {
        view?.isHidden = !shown
    }

    func setOpacity(_ opacity: Double) {
        ownOpacity = opacity
    }

    func setIgnoresInput(_ ignores: Bool) {
        view?.isUserInteractionEnabled = !ignores
    }
}
#endif
