// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit

/// A bar's words nobody chooses (`ToolbarLabel`): its picture before its words, a glyph in the secondary color of
/// words, as a window's status words stand. The words alone say it: the picture is no element of its own.
@MainActor
final class AppKitBarLabel: NSStackView {
    let words = NSTextField(labelWithString: "")
    let picture = NSImageView()

    init(_ text: String, image: NSImage?) {
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = 4
        words.stringValue = text
        words.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        words.textColor = .secondaryLabelColor
        picture.image = image?.glyph(tinted: false)
        picture.contentTintColor = .secondaryLabelColor
        picture.isHidden = image == nil
        // The image view's cell is what assistive technology finds, not the view.
        picture.cell?.setAccessibilityElement(false)
        addArrangedSubview(picture)
        addArrangedSubview(words)
    }

    /// Lets its words end short, in an ellipsis, where the bar has less room than they ask - before words yielding at a
    /// higher `priority` - their whole words still said.
    func yields(at priority: NSLayoutConstraint.Priority) {
        words.lineBreakMode = .byTruncatingTail
        words.setContentCompressionResistancePriority(priority, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }
}

#endif
