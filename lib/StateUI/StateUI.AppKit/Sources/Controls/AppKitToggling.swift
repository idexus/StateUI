// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUIHost

/// A toggle's control on the Mac, whichever form it is made as - a switch, a check box or a button: the flip it
/// reports, and what the tree writes on it.
protocol AppKitToggling: NSView {
    /// What the toggle does as the user flips it, handed whether it is on.
    var onToggled: ((Bool) -> Void)? { get set }

    /// Writes whether it is on, whether it can be flipped, its tint where its form takes one, its words - naming it
    /// whether they show or not - in their color and font, the platform's where nil, and what `face` shows of them
    /// and its pictures.
    func apply(
        on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, font: NSFont?, face: ToggleFace<NSImage>)

    /// Turns it as the user's click does: its control flips and reports the turn.
    func turnAsTheUser()

    /// The form it is made as.
    var form: ToggleForm { get }

    /// Stands `item` as its content, in place of its words; nil stands none.
    func setContent(_ item: AppKitLayoutChild?)
}

extension AppKitSwitchView: AppKitToggling {
    var form: ToggleForm { .switch }

    /// The switch takes the user's accent color, not a tint.
    func apply(
        on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, font: NSFont?, face: ToggleFace<NSImage>
    ) {
        apply(toggled: on, enabled: enabled, text: text, textColor: textColor, font: font, wordsShown: face.shown(isOn: on).text)
    }
}

extension AppKitCheckBoxView: AppKitToggling {
    var form: ToggleForm { .checkbox }

    func turnAsTheUser() {
        performClick(nil)
    }

    func apply(
        on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, font: NSFont?, face: ToggleFace<NSImage>
    ) {
        apply(checked: on, enabled: enabled, tint: tint, text: text, textColor: textColor, font: font,
              wordsShown: face.shown(isOn: on).text)
    }
}

#endif
