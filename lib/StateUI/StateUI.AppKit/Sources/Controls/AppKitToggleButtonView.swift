// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native button that stays pressed while it is on - a toggle's form on a toolbar: its words its title, a click
/// turning it, with the same one-report boundary as the switch and the check box.
/// Design: docs/design/views/controls.md#a-toggles-form
@MainActor
final class AppKitToggleButtonView: NSButton {
    var onToggled: ((Bool) -> Void)?

    /// The color of its face while it is on; nil for the platform's.
    private(set) var tint: NSColor?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setButtonType(.pushOnPushOff)
        bezelStyle = .push
        title = ""
        target = self
        action = #selector(changed(_:))
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitToggleButtonView is created in code")
    }

    /// Whether it stands pressed, whether it can be turned, its tint - its face while it is on - and its words, in
    /// their color where the tree gives one: its title where `wordsShown`, naming it either way.
    func apply(on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, wordsShown: Bool) {
        let words = wordsShown ? text : ""
        ProgramWrite.perform {
            state = on ? .on : .off
            isEnabled = enabled
            self.tint = tint
            bezelColor = on ? tint : nil
            if let textColor {
                attributedTitle = NSAttributedString(string: words, attributes: [
                    .font: NSFont.systemFont(ofSize: NSFont.systemFontSize), .foregroundColor: textColor,
                ])
            } else {
                title = words
            }
            setAccessibilityLabel(text.isEmpty ? nil : text)
        }
    }

    @objc private func changed(_ sender: NSButton) {
        guard !ProgramWrite.isWriting else { return }
        bezelColor = state == .on ? tint : nil
        onToggled?(state == .on)
    }
}

extension AppKitToggleButtonView: AppKitToggling {
    var form: ToggleForm { .button }

    func turnAsTheUser() {
        performClick(nil)
    }
}

#endif
