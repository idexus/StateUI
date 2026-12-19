// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUIHost

/// The responder holding the keyboard, found as UIKit finds the target of an action sent to none.
@MainActor
enum UIKitFocus {
    private static weak var found: UIResponder?

    /// The responder holding the keyboard; nil where none does.
    static func find() -> UIResponder? {
        found = nil
        UIApplication.shared.sendAction(#selector(UIResponder.reportAsFirstResponder(_:)), to: nil, from: nil, for: nil)
        return found
    }

    /// What the field holding the keyboard does with keys (`Typing`): the user typing into one, or no field holding
    /// it.
    static var typing: Typing {
        find() is UITextInput ? .words : .none
    }

    fileprivate static func report(_ responder: UIResponder) {
        found = responder
    }
}

extension UIResponder {
    /// The action the first responder answers, telling who it is.
    @objc fileprivate func reportAsFirstResponder(_ sender: Any?) {
        UIKitFocus.report(self)
    }
}
#endif
