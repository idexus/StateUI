// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker offering its values as radio buttons: a column of AppKit's radio buttons sharing one action, which
/// AppKit keeps to one turned on.
/// Design: docs/design/views/controls.md#a-pickers-kind
@MainActor
final class AppKitRadioPickerView: NSStackView, AppKitHidingContents, AppKitChoosing {
    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }
    var onSelectionChanged: ((Int) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?
    var picture: ((HostPicture) -> NSImage?)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    convenience init() {
        self.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 6
    }

    private var buttons: [NSButton] { arrangedSubviews.compactMap { $0 as? NSButton } }

    var itemTitles: [String] { buttons.map { $0.accessibilityLabel() ?? "" } }
    var indexOfSelectedItem: Int { buttons.firstIndex { $0.state == .on } ?? -1 }

    var isEnabled: Bool {
        get { buttons.first?.isEnabled ?? true }
        set { for button in buttons { button.isEnabled = newValue } }
    }

    func apply(
        items: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title: String?, font: NSFont, textColor: NSColor,
        tint: NSColor?, alignment: TextAlignment, enabled: Bool, open: Bool, writeOpen: Bool
    ) {
        ProgramWrite.perform {
            let write = written.write(items, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
            if let choices = write.options {
                for button in buttons { removeView(button) }
                for choice in choices {
                    let button = NSButton(radioButtonWithTitle: choice.words, target: self, action: #selector(userSelected))
                    button.setAccessibilityLabel(choice.words)
                    addArrangedSubview(button)
                }
            }
            if write.writesSelection {
                for (place, button) in buttons.enumerated() { button.state = place == write.selectedIndex ? .on : .off }
            }
            for (place, button) in buttons.enumerated() {
                button.font = font
                button.contentTintColor = tint
                button.attributedTitle = face(of: written.options[place], font: font, color: textColor)
            }
            self.alignment = switch alignment {
            case .start: .leading
            case .center: .centerX
            case .end: .trailing
            }
            isEnabled = enabled
        }
    }

    /// What a button says beside its circle - the button's own picture - its option's picture standing among its words.
    private func face(of option: ShownChoice, font: NSFont, color: NSColor) -> NSAttributedString {
        let face = NSMutableAttributedString()
        let glyph = option.glyph(picture, tinted: false)
        if let glyph {
            let drawn = NSTextAttachment()
            drawn.image = glyph
            // Its middle in the middle of the words' capitals.
            drawn.bounds = NSRect(origin: NSPoint(x: 0, y: (font.capHeight - glyph.size.height) / 2), size: glyph.size)
            face.append(NSAttributedString(attachment: drawn))
        }
        let words = option.words(beside: glyph != nil)
        face.append(NSAttributedString(string: glyph != nil && !words.isEmpty ? "  \(words)" : words))
        face.addAttributes([.font: font, .foregroundColor: color], range: NSRange(location: 0, length: face.length))
        return face
    }

    @objc private func userSelected(_ sender: NSButton) {
        guard let place = buttons.firstIndex(of: sender) else { return }
        onSelectionChanged?(place)
    }

    func chooseForTesting(index: Int) {
        guard buttons.indices.contains(index) else { return }
        for (place, button) in buttons.enumerated() { button.state = place == index ? .on : .off }
        userSelected(buttons[index])
    }
}
#endif
