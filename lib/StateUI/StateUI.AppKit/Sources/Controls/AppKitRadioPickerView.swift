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

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    convenience init() {
        self.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 6
    }

    private var buttons: [NSButton] { arrangedSubviews.compactMap { $0 as? NSButton } }

    var itemTitles: [String] { buttons.map(\.title) }
    var indexOfSelectedItem: Int { buttons.firstIndex { $0.state == .on } ?? -1 }

    var isEnabled: Bool {
        get { buttons.first?.isEnabled ?? true }
        set { for button in buttons { button.isEnabled = newValue } }
    }

    func apply(
        items: [String], selectedIndex: Int, writeSelection: Bool, title: String?, font: NSFont, textColor: NSColor,
        tint: NSColor?, alignment: TextAlignment, enabled: Bool, open: Bool, writeOpen: Bool
    ) {
        ProgramWrite.perform {
            let write = written.write(items, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
            if let choices = write.options {
                for button in buttons { removeView(button) }
                for caption in choices {
                    addArrangedSubview(
                        NSButton(radioButtonWithTitle: caption, target: self, action: #selector(userSelected)))
                }
            }
            if write.writesSelection {
                for (place, button) in buttons.enumerated() { button.state = place == write.selectedIndex ? .on : .off }
            }
            for (place, button) in buttons.enumerated() {
                button.font = font
                button.contentTintColor = tint
                button.attributedTitle = NSAttributedString(
                    string: written.options[place], attributes: [.font: font, .foregroundColor: textColor])
            }
            self.alignment = switch alignment {
            case .start: .leading
            case .center: .centerX
            case .end: .trailing
            }
            isEnabled = enabled
        }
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
