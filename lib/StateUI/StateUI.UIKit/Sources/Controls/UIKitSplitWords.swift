// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit

/// A split button's words as VoiceOver meets them, its arrow a button beside them: what is said of the button, in the room
/// its words stand in, doing what the button does.
/// Design: docs/design/platforms/uikit/controls.md#a-buttons-menu
@MainActor
final class UIKitSplitWords: UIAccessibilityElement {
    private weak var button: UIKitButtonView?

    init(of button: UIKitButtonView) {
        self.button = button
        super.init(accessibilityContainer: button)
    }

    override var accessibilityLabel: String? {
        get { button?.accessibilityLabel }
        set {}
    }

    override var accessibilityIdentifier: String? {
        get { button?.accessibilityIdentifier }
        set {}
    }

    override var accessibilityLanguage: String? {
        get { button?.accessibilityLanguage }
        set {}
    }

    override var accessibilityHint: String? {
        get { button?.accessibilityHint }
        set {}
    }

    override var accessibilityValue: String? {
        get { button?.accessibilityValue }
        set {}
    }

    override var accessibilityTraits: UIAccessibilityTraits {
        get { button?.accessibilityTraits ?? .button }
        set {}
    }

    override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get { button?.accessibilityCustomActions }
        set {}
    }

    override var accessibilityFrameInContainerSpace: CGRect {
        get { button?.wordsRoom ?? .zero }
        set {}
    }

    override func accessibilityActivate() -> Bool {
        guard let button, button.isEnabled else { return false }
        button.sendActions(for: .primaryActionTriggered)
        return true
    }
}
#endif
