// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost

extension InputTraits {
    /// Android's kind of input for words of these traits - the keys they pick, hidden where `password`, on several
    /// lines where `multiLine`, with their capitals, correction and suggestions: a field's and a prompt's alike.
    /// Design: docs/design/platforms/android/controls.md#what-typing-is-given
    func inputType(password: Bool, multiLine: Bool) -> Int32 {
        switch keys {
        case .number:
            return AndroidViewConstants.numberInput | AndroidViewConstants.decimalNumber | (password ? AndroidViewConstants.hiddenNumber : 0)
        case .digits:
            return AndroidViewConstants.numberInput | (password ? AndroidViewConstants.hiddenNumber : 0)
        case .telephone:
            return AndroidViewConstants.phoneInput
        case .words, .email, .url:
            let variation = password ? AndroidViewConstants.passwordInput
                : keys == .email ? AndroidViewConstants.emailInput : keys == .url ? AndroidViewConstants.linkInput : 0
            return AndroidViewConstants.textInput | variation | (multiLine ? AndroidViewConstants.multiLineInput : 0)
                | (capitals == .sentences ? AndroidViewConstants.sentenceCapitals : 0)
                | (corrects && !password ? AndroidViewConstants.autoCorrect : 0)
                | (predicts ? 0 : AndroidViewConstants.noSuggestions)
        }
    }

    /// What Android's autofill is told the words are, which it fills them in from; none for words of no such kind.
    var autofillHints: [String] {
        switch content {
        case .emailAddress: ["emailAddress"]
        case .telephoneNumber: ["phone"]
        case .username: ["username"]
        case .newPassword: ["newPassword"]
        case .oneTimeCode: ["smsOTPCode"]
        case .url, nil: []
        }
    }
}
