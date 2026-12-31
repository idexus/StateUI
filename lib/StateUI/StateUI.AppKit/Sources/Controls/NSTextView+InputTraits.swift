// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUIHost

extension NSTextView {
    /// Checks, corrects, replaces and predicts the words a user types here as `traits` say.
    /// Design: docs/design/platforms/appkit/views.md#what-typing-is-given
    func take(_ traits: InputTraits) {
        isContinuousSpellCheckingEnabled = traits.checksSpelling
        isAutomaticSpellingCorrectionEnabled = traits.corrects
        isAutomaticTextReplacementEnabled = traits.corrects
        isAutomaticTextCompletionEnabled = traits.predicts
        inlinePredictionType = traits.predicts ? .default : .no
        contentType = traits.contentType
    }
}
#endif
