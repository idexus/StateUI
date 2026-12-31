// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUIHost

/// A field standing in a filled box drawn around it: the ring it draws while it holds the keyboard goes round the box,
/// rounded as the box is.
@MainActor
protocol AppKitBoxedField: NSTextField {
    /// The box the field stands in, in the field's own coordinates; nil for the field's own ring.
    var ringBox: NSRect? { get set }
}

extension AppKitBoxedField {
    /// The ring's outline round `box`: the box's corners.
    func drawRing(round box: NSRect) {
        NSBezierPath(roundedRect: box, xRadius: AppKitTextEditorView.cornerRadius, yRadius: AppKitTextEditorView.cornerRadius)
            .fill()
    }
}
#endif
