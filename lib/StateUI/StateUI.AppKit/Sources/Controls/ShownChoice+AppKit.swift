// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension ShownChoice {
    /// Its picture as a glyph beside words, `picture` resolving it, a template the system tints where `tinted`; it says the
    /// choice's words where they are out of sight. Nil where it shows none, or none stands for it.
    @MainActor
    func glyph(_ picture: ((HostPicture) -> NSImage?)?, tinted: Bool) -> NSImage? {
        let drawn = self.picture.flatMap { picture?($0) }?.glyph(tinted: tinted)
        if !showsWords { drawn?.accessibilityDescription = words }
        return drawn
    }
}

extension NSSegmentedControl {
    /// Dresses the control as a Mac's row of tabs: one selected, a pill among tabs that share the width equally. A window's
    /// row and a picker offered as a bar of tabs wear it alike.
    /// Design: docs/design/platforms/appkit/views.md#a-bar-of-tabs
    func dressAsTabs() {
        trackingMode = .selectOne
        segmentDistribution = .fillEqually
        borderShape = .capsule
    }

    /// Shows `choices`, a segment for each: its picture beside its words, or the one of them it shows.
    /// Design: docs/design/host/pages.md#one-bar-of-tabs
    func show(_ choices: [ShownChoice], picture: ((HostPicture) -> NSImage?)?) {
        segmentCount = choices.count
        for (place, choice) in choices.enumerated() {
            let glyph = choice.glyph(picture, tinted: true)
            setLabel(choice.words(beside: glyph != nil), forSegment: place)
            setImage(glyph, forSegment: place)
        }
    }
}
#endif
