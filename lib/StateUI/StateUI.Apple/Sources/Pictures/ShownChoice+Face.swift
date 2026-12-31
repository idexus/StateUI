// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if canImport(Darwin)
#if os(macOS)
import AppKit
#else
import UIKit
#endif
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension ShownChoice {
    /// What a radio button says beside its circle, which is the button's own picture: `glyph`, the choice's picture standing
    /// among words, on its side of the words that show - over or under them on a line of its own, each in the other's middle;
    /// nil for none.
    @_spi(Host) public func face(_ glyph: NSAttributedString?) -> NSMutableAttributedString {
        let words = NSAttributedString(string: words(beside: glyph != nil))
        guard let glyph else { return NSMutableAttributedString(attributedString: words) }
        guard words.length > 0 else { return NSMutableAttributedString(attributedString: glyph) }
        let side = side()
        let face = NSMutableAttributedString(attributedString: side.isFirst ? glyph : words)
        face.append(NSAttributedString(string: side.isBeside ? "  " : "\n"))
        face.append(side.isFirst ? words : glyph)
        if !side.isBeside {
            let middle = NSMutableParagraphStyle()
            middle.alignment = .center
            face.addAttribute(.paragraphStyle, value: middle, range: NSRange(location: 0, length: face.length))
        }
        return face
    }
}
#endif
