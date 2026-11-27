// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What every view the user types in does with the words: the user's reported in the view's case and cut to its bound
/// (`InputWordsArithmetic`); none taken while it is read only; the return key heard as submitting a field. The delegate
/// of a field and of an editor alike.
/// Design: docs/design/platforms/uikit/controls.md#a-field-and-its-words
@MainActor
final class UIKitTypingDelegate: NSObject, UITextFieldDelegate, UITextViewDelegate {
    /// What the view does when the user changed its words, handed all of them.
    var onTextChanged: ((String) -> Void)?

    /// What a field does when the user submits it with the return key, and whether its return - Done, or the
    /// platform's own - then takes the keyboard down (`InputTraits.takesKeyboardDown`).
    var onSubmitted: (() -> Void)?
    var takesKeyboardDown = true

    /// How many characters the view accepts; nil for no bound.
    var maximumLength: Int?

    /// The case the view holds its words in; nil for as they are typed.
    var textCase: TextCase?

    /// Whether the user can change the words.
    var isReadOnly = false

    /// Reports the words the user left: the view's own, or what it holds of them in its case and bound - which the
    /// view shows instead, handed back - none while an input method is `composing` them.
    func heard(_ typed: String, composing: Bool) -> String? {
        let held = InputWordsArithmetic.held(typed, in: textCase, toBound: maximumLength, composing: composing)
        onTextChanged?(held ?? typed)
        return held
    }

    func textField(
        _ field: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String
    ) -> Bool {
        !isReadOnly
    }

    func textFieldShouldReturn(_ field: UITextField) -> Bool {
        onSubmitted?()
        // Design: docs/design/types/keyboard.md#the-keyboard-down
        if takesKeyboardDown, field.isFirstResponder { field.resignFirstResponder() }
        return true
    }

    func textViewDidChange(_ view: UITextView) {
        if let cut = heard(view.text, composing: view.markedTextRange != nil) { view.text = cut }
    }
}
#endif
