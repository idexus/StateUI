// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// A Text: a `GtkLabel` - its words, how they break and stand across and down it, the space between the
    /// letters and the lines, and what fills its box.
    static func text(_ registry: Registry<GTKView>) {
        registry.add(TextContract.self, create: { _ in GTKTextView() }) { label in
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
                view.setAlignment(vertical: alignment ?? .start)
            }
            label.property(TextContract.isSelectable) { view, selectable in view.setSelectable(selectable ?? false) }
            label.property(LetterSpacingElementContract.letterSpacing) { view, spacing in
                view.setLook { $0.letterSpacing = spacing ?? 0 }
            }
            label.property(LineHeightElementContract.lineHeight) { view, height in
                view.setLook { $0.lineHeight = height }
            }
            label.property(TextDecorationsElementContract.textDecorations) { view, decorations in
                view.setLook { $0.decorations = decorations ?? [] }
            }
        }
    }

    /// Puts the text tiers' members (`TextMembers`) on a label or a button: the words in their case,
    /// the font and the color, and the room around them.
    static func applyText<Realized: ElementContract>(_ view: any GTKWordsView, _ values: ElementValues<Realized>) {
        if let words = TextMembers.words(values) { view.setText(words) }
        if let look = TextMembers.look(values) {
            view.setLook { $0.adopt(fontAndColorOf: look) }
        }
        if values.changed(PaddingElementContract.padding) {
            view.setPadding(values[PaddingElementContract.padding])
        }
    }
}
