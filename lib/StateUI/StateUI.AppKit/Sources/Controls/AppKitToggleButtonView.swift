// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native button that stays pressed while it is on - a toggle's form on a toolbar: its words its title, its picture
/// its state's, a click turning it, with the same one-report boundary as the switch and the check box.
/// Design: docs/design/views/controls.md#a-toggles-form
@MainActor
final class AppKitToggleButtonView: NSButton, AppKitPictureResolving {
    var onToggled: ((Bool) -> Void)?

    var picture: ((HostPicture) -> NSImage?)?

    /// The color of its face while it is on; nil for the platform's.
    private(set) var tint: NSColor?

    /// What it shows of its words and pictures, on and off.
    private var face = ToggleFace<NSImage>(said: nil, form: .button, hasText: false)

    /// Its words, and the color they stand in where the tree gives one.
    private var words = (text: "", color: NSColor?.none)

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
    /// their color where the tree gives one, and pictures as `face` shows them: its words name it either way.
    func apply(on: Bool, enabled: Bool, tint: NSColor?, text: String, textColor: NSColor?, face: ToggleFace<NSImage>) {
        self.face = face
        words = (text, textColor)
        ProgramWrite.perform {
            state = on ? .on : .off
            isEnabled = enabled
            self.tint = tint
            showFace()
            setAccessibilityLabel(text.isEmpty ? nil : text)
        }
    }

    /// Its face as it stands: its tint while on, its words where they show, the picture of its state.
    private func showFace() {
        let on = state == .on
        bezelColor = on ? tint : nil
        let shown = face.shown(isOn: on)
        let title = shown.text ? words.text : ""
        if let color = words.color {
            attributedTitle = NSAttributedString(string: title, attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.systemFontSize), .foregroundColor: color,
            ])
        } else {
            self.title = title
        }
        image = shown.picture
        contentTintColor = words.color
        imageScaling = .scaleProportionallyDown
        imagePosition = shown.picture == nil ? .noImage : title.isEmpty ? .imageOnly : .imageLeading
    }

    @objc private func changed(_ sender: NSButton) {
        guard !ProgramWrite.isWriting else { return }
        showFace()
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
