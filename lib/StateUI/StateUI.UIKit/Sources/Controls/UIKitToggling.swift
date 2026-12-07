// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUIHost

/// A toggle's control on iOS, whichever form it is made as - a switch or a check box: the flip it reports, and what
/// the tree writes on it.
protocol UIKitToggling: UIView {
    /// What the toggle does as the user flips it, handed whether it is on.
    var onToggled: ((Bool) -> Void)? { get set }

    /// Turns it as the program says: shown, and heard by nobody.
    func setOn(_ on: Bool)

    /// Turns it as the user's tap does: it flips and reports the turn.
    func turnAsTheUser()

    /// Whether the user may flip it.
    func setEnabled(_ enabled: Bool)

    /// Its color where it is on; nil for the platform's.
    func setTint(_ color: UIColor?)

    /// The words beside it, in their look.
    func setWords(_ text: String, look: TextLook)

    /// Whether its words stand in sight; out of sight they name it still (`MountedElement.accessibilityDescription`).
    func setWordsShown(_ shown: Bool)
}

extension UIKitSwitchView: UIKitToggling {
    func setTint(_ color: UIColor?) {
        control.onTintColor = color
    }

    func setWords(_ text: String, look: TextLook) {
        setCaption(text, color: look.color.flatMap(UIColor.init(stateUI:)))
    }
}

extension UIKitCheckBoxView: UIKitToggling {
    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
    }

    func setTint(_ color: UIColor?) {
        tintColor = color
    }

    func setWords(_ text: String, look: TextLook) {
        setText(text)
        setLook(look)
    }
}

#endif
