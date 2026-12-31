// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Spinner: UIKit's own, turning while the work runs and hidden, its room kept, while it does not - as every
/// host's. The indicator stands inside the element's view, which hides it itself, so the element's own `isHidden`
/// stays the host's to say.
/// Design: docs/design/platforms/uikit/controls.md#a-spinner
@MainActor
final class UIKitSpinnerView: UIView, UIKitAccessibilityPresenting {
    let indicator = UIActivityIndicatorView(style: .medium)

    /// VoiceOver meets UIKit's spinner, which says whether it turns, whatever it is named.
    var presentedControl: UIView { indicator }

    init() {
        super.init(frame: .zero)
        addSubview(indicator)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitSpinnerView is made in code")
    }

    override var intrinsicContentSize: CGSize { indicator.intrinsicContentSize }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        indicator.sizeThatFits(size)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = indicator.sizeThatFits(bounds.size)
        indicator.frame = CGRect(
            x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
    }

    /// Turns while `running`.
    func setRunning(_ running: Bool) {
        if running { indicator.startAnimating() } else { indicator.stopAnimating() }
    }
}
#endif
