// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit

/// A toggle's control on the Mac, whichever form it is made as - a switch or a check box: the flip it reports, and
/// what the tree writes on it.
protocol AppKitToggling: NSView {
    /// What the toggle does as the user flips it, handed whether it is on.
    var onToggled: ((Bool) -> Void)? { get set }

    /// Writes whether it is on, whether it can be flipped, its tint where its form takes one, and its words - in sight
    /// where `wordsShown`, naming it either way.
    func apply(on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, wordsShown: Bool)

    /// Turns it as the user's click does: its control flips and reports the turn.
    func turnAsTheUser()
}

extension AppKitSwitchView: AppKitToggling {
    /// The switch takes the user's accent color, not a tint.
    func apply(on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, wordsShown: Bool) {
        apply(toggled: on, enabled: enabled, text: text, textColor: textColor, wordsShown: wordsShown)
    }
}

extension AppKitCheckBoxView: AppKitToggling {
    func turnAsTheUser() {
        performClick(nil)
    }


    func apply(on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, wordsShown: Bool) {
        apply(checked: on, enabled: enabled, tint: tint, text: text, textColor: textColor, wordsShown: wordsShown)
    }
}

#endif
