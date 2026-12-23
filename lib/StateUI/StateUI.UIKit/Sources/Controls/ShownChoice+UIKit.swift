// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension ShownChoice {
    /// Its picture `height` points tall, saying its words where they are out of sight; nil where it shows none. `onABar` as a
    /// bar and a segment draw one, in their own color; else as a button does: a symbol of the platform's in the words' color
    /// and as tall as they are, a picture of the application's in its own.
    @MainActor
    func image(height: Double, onABar: Bool) -> UIImage? {
        guard let picture else { return nil }
        let symbol = if case .icon = picture { !onABar } else { false }
        guard let drawn = symbol ? UIKitRuntime.image(picture) : UIKitRuntime.glyph(picture, height: height) else { return nil }
        guard !showsWords else { return drawn }
        // A picture of its own: the one drawn is every view's.
        let named = drawn.withRenderingMode(drawn.renderingMode)
        (named.accessibilityIdentifier, named.accessibilityLabel) = (drawn.accessibilityIdentifier, words)
        return named
    }
}

extension UITabBarItem {
    /// How tall a tab's picture stands - UIKit's icon size for a tab - and on a tab bar made low by a phone on its side.
    static let glyphHeight = 25.0
    static let lowGlyphHeight = 18.0

    /// Shows `choice` on a bar of tabs, a tabbed view's and a picker's alike: its picture over its words, written only where
    /// they differ.
    /// Design: docs/design/host/pages.md#one-bar-of-tabs
    func show(_ choice: ShownChoice) {
        if image?.accessibilityIdentifier != choice.picture?.identity {
            image = choice.image(height: Self.glyphHeight, onABar: true)
            landscapeImagePhone = choice.image(height: Self.lowGlyphHeight, onABar: true)
        }
        let words = choice.words(beside: image != nil)
        if title != words { title = words }
        if accessibilityLabel != choice.words { accessibilityLabel = choice.words }
    }
}
#endif
