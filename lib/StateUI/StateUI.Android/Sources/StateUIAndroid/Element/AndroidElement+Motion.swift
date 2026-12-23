// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The element's part in its layout's motion: fading in as it joins, and a change of visibility crossed,
/// both by the host layer's rule.
/// Design: docs/design/platforms/android/motion.md#joining-and-leaving
extension AndroidElement {
    /// Whether the element may come moving as it is given its first place, by the host layer's rule.
    var entersMoving: Bool {
        view != nil && element.entersMoving(presentsOpacity: TravelingProperties.presents(.opacity, on: type))
    }

    /// Brings the element in as it is given its first place, by the host layer's rule.
    func enter(_ entry: LayoutEntry) {
        guard entersMoving, let view else { return }
        element.enter(view, as: entry, presentsOpacity: TravelingProperties.presents(.opacity, on: type))
    }

    /// Crosses a change of visibility by the host layer's rule; as a fade out ends, the layout closes over it.
    func crossVisibility() {
        guard let view else { return }
        element.crossVisibility(view, closingIn: layoutParent?.travelingLayout?.places)
    }
}

extension AndroidView: FadingView {}
