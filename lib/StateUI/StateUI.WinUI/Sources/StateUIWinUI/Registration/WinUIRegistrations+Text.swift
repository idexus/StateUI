// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WinUIRegistrations {
    /// A Text: a `TextBlock` in a `Border` - its words, how they break and stand across it and down it, the space
    /// between the letters and the lines, and what it is drawn over.
    static func text(_ registry: Registry<WinUIView>) {
        registry.add(TextContract.self, create: { _ in WinUITextView() }) { label in
            label.applies(TextMembers.members) { view, values in applyText(view, values) }
            label.applies(LineBreakElementContract.lineBreak, TextContract.maximumLines) { view, values in
                view.setLines(
                    breaking: values[LineBreakElementContract.lineBreak] ?? .wordWrap,
                    maximum: values[TextContract.maximumLines])
            }
            label.property(TextAlignmentElementContract.horizontalTextAlignment) { view, alignment in
                view.setAlignment(horizontal: alignment ?? .start)
            }
            label.property(TextContract.verticalTextAlignment) { view, alignment in
                view.setVerticalAlignment(alignment ?? .start)
            }
            label.property(TextContract.isSelectable) { view, selectable in view.setSelectable(selectable ?? false) }
            label.property(LetterSpacingElementContract.letterSpacing) { view, spacing in
                view.setLetterSpacing(spacing ?? 0)
            }
            label.property(LineHeightElementContract.lineHeight) { view, height in view.setLineHeight(height) }
            label.property(TextDecorationsElementContract.textDecorations) { view, decorations in
                view.setDecorations(decorations)
            }
        }
    }

    /// Puts the text tiers' members (`TextMembers`) on a text, a button or a radio button: the words in their case,
    /// the font and the color, and the room around them. A control showing content in place of its words takes
    /// no look for them (`dressesWords` false): WinUI hands a control's font and color down to what stands in it.
    /// Design: docs/design/platforms/winui/controls.md#a-buttons-content
    static func applyText<Realized: ElementContract>(
        _ view: WinUIView, _ values: ElementValues<Realized>, dressesWords: Bool = true
    ) {
        if let words = TextMembers.words(values) { (view as? WinUIWordsView)?.setText(words) }
        if dressesWords, let look = TextMembers.look(values) {
            if let text = view as? WinUITextualView {
                text.setTextFont(look)
            } else {
                view.setFont(look)
            }
            view.setTextScales(look.scales)
            view.setForeground(look.color)
        }
        if values.changed(PaddingElementContract.padding) {
            view.setPadding(values[PaddingElementContract.padding])
        }
    }
}
