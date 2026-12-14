// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUIHost

/// A text field whose editor's text checking follows the field's traits - the field is its editor's delegate, and
/// hands its editor the traits as it takes the keyboard.
@MainActor
final class AppKitWordsField: NSTextField, AppKitBoxedField {
    var traits = InputTraits(spellChecked: true, predicted: true, purpose: nil)

    /// Told its editor's selection moved: the field is its editor's delegate.
    var selectionMoved: (() -> Void)?

    @objc(textViewDidChangeSelection:)
    func textViewDidChangeSelection(_ notification: Notification) {
        selectionMoved?()
    }

    var ringBox: NSRect? {
        didSet { if ringBox != oldValue { noteFocusRingMaskChanged() } }
    }

    override var focusRingMaskBounds: NSRect { ringBox ?? super.focusRingMaskBounds }

    override func drawFocusRingMask() {
        guard let ringBox else { return super.drawFocusRingMask() }
        drawRing(round: ringBox)
    }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        (currentEditor() as? NSTextView)?.take(traits)
        return true
    }

    @objc(textView:willCheckTextInRange:options:types:)
    func textView(
        _ view: NSTextView, willCheckTextIn range: NSRange, options: [NSSpellChecker.OptionKey: Any],
        types: UnsafeMutablePointer<NSTextCheckingTypes>
    ) -> [NSSpellChecker.OptionKey: Any] {
        traits.checking(options)
    }
}
#endif
