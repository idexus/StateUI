// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AndroidRegistrations {
    /// A Text: a `TextView` - its words, how they break and stand, and the space between the letters.
    /// Runs of words in a label's spans are its element's to lay down, as its children.
    static func text(_ registry: Registry<AndroidView>) {
        registry.add(TextContract.self, create: { _ in AndroidTextView() }) { label in
            label.applies(TextMembers.members) { view, values in applyText(view, values) }
            label.applies(LineBreakElementContract.lineBreak, TextContract.maximumLines) { view, values in
                view.setLines(
                    breaking: values[LineBreakElementContract.lineBreak] ?? .wordWrap,
                    maximum: values[TextContract.maximumLines])
            }
            label.applies(
                TextAlignmentElementContract.horizontalTextAlignment,
                TextContract.verticalTextAlignment) { view, values in
                view.setAlignment(
                    horizontal: values[TextAlignmentElementContract.horizontalTextAlignment] ?? .start,
                    vertical: values[TextContract.verticalTextAlignment] ?? .start)
            }
            label.property(LetterSpacingElementContract.letterSpacing) { view, spacing in
                view.setLetterSpacing(spacing ?? 0)
            }
            label.property(LineHeightElementContract.lineHeight) { view, height in view.setLineHeight(height) }
            label.property(TextDecorationsElementContract.textDecorations) { view, decorations in
                view.setDecorations(decorations)
            }
            label.property(TextContract.isSelectable) { view, selectable in view.isSelectable = selectable ?? false }
        }
    }
}
