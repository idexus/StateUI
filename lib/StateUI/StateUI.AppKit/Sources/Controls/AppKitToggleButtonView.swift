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

    /// Whether it stands pressed, whether it can be turned, its tint and its words - its title where `wordsShown`,
    /// naming it either way.
    func apply(on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, wordsShown: Bool) {
        ProgramWrite.perform {
            state = on ? .on : .off
            isEnabled = enabled
            bezelColor = tint
            title = wordsShown ? text : ""
            setAccessibilityLabel(text.isEmpty ? nil : text)
        }
    }

    @objc private func changed(_ sender: NSButton) {
        guard !ProgramWrite.isWriting else { return }
        onToggled?(state == .on)
    }
}

extension AppKitToggleButtonView: AppKitToggling {
    func turnAsTheUser() {
        performClick(nil)
    }
}

#endif
