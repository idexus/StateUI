// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What an inset's layer draws over content that does not scroll, where UIKit draws no edge: a blur in the page's hue
/// under the inset, and a line over it along a hard edge.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@MainActor
final class UIKitInsetGround {
    let blur = UIVisualEffectView(effect: UIBlurEffect(style: UIKitBackdropView.style(BottomViewPlace.blur)))
    let line = UIView()

    init() {
        line.backgroundColor = .separator
        for view in [blur, line] { view.isUserInteractionEnabled = false }
    }

    /// Stands as `ground` says; hidden for none.
    func show(_ ground: InsetGround?) {
        let line = ground.flatMap { $0.treatment == .hard ? $0.lineFrame : nil }
        blur.isHidden = ground == nil
        self.line.isHidden = line == nil
        if let ground { blur.frame = Self.rect(ground.frame) }
        if let line { self.line.frame = Self.rect(line) }
        blur.contentView.backgroundColor = ground?.hue.flatMap(UIColor.init(stateUI:)).map {
            $0.withAlphaComponent($0.cgColor.alpha * BottomViewPlace.tint)
        }
    }

    private static func rect(_ frame: Rect) -> CGRect {
        CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height)
    }
}
#endif
