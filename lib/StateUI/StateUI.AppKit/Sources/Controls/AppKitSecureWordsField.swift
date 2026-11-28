// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUIHost

/// A secure text field whose ring goes round the box it stands in.
@MainActor
final class AppKitSecureWordsField: NSSecureTextField, AppKitBoxedField {
    var ringBox: NSRect? {
        didSet { if ringBox != oldValue { noteFocusRingMaskChanged() } }
    }

    override var focusRingMaskBounds: NSRect { ringBox ?? super.focusRingMaskBounds }

    override func drawFocusRingMask() {
        guard let ringBox else { return super.drawFocusRingMask() }
        drawRing(round: ringBox)
    }
}
#endif
