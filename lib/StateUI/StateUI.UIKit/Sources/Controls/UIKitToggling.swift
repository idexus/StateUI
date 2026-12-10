// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A toggle's control on iOS, whichever form it is made as - a switch, a check box or a button: the flip it reports,
/// and what the tree writes on it.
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

    /// What it shows of its words and pictures, on and off; words out of sight name it still
    /// (`MountedElement.accessibilityDescription`).
    func setFace(_ face: ToggleFace<UIImage>)

    /// The form it is made as.
    var form: ToggleForm { get }

    /// Stands `item` as its content, in place of its words, laid out in `direction`; nil stands none.
    func setContent(_ item: UIKitLayoutChild?, direction: LayoutDirection)
}

extension UIKitSwitchView: UIKitToggling {
    var form: ToggleForm { .switch }

    func setTint(_ color: UIColor?) {
        control.onTintColor = color
    }

    func setWords(_ text: String, look: TextLook) {
        setCaption(text, look: look)
    }
}

extension UIKitCheckBoxView: UIKitToggling {
    var form: ToggleForm { .checkbox }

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
