// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit

/// A bar's words nobody chooses (`ToolbarLabel`): its picture before its words, small and in the secondary color of
/// words, as a window's status words stand. The words alone say it: the picture is no element of its own.
@MainActor
final class AppKitBarLabel: NSStackView {
    let words = NSTextField(labelWithString: "")
    let picture = NSImageView()

    /// The side of the square a picture is drawn in, whatever its image's own size.
    static let pictureSide: CGFloat = 16

    init(_ text: String, image: NSImage?) {
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = 4
        words.stringValue = text
        words.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        words.textColor = .secondaryLabelColor
        picture.image = image
        picture.contentTintColor = .secondaryLabelColor
        picture.imageScaling = .scaleProportionallyDown
        picture.isHidden = image == nil
        // The image view's cell is what assistive technology finds, not the view.
        picture.cell?.setAccessibilityElement(false)
        NSLayoutConstraint.activate([
            picture.widthAnchor.constraint(equalToConstant: Self.pictureSide),
            picture.heightAnchor.constraint(equalToConstant: Self.pictureSide),
        ])
        addArrangedSubview(picture)
        addArrangedSubview(words)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }
}

#endif
