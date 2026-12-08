// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUIHost

/// A native button that stays pressed while it is on - a toggle's form on a toolbar: the system's own button that
/// changes its selection as its action, its words its title; the program's writes report nothing.
/// Design: docs/design/views/controls.md#a-toggles-form
@MainActor
final class UIKitToggleButtonView: UIButton {
    /// What the view does when the user turned it.
    var onToggled: ((Bool) -> Void)?

    /// Whether it is on, as the tree last said or the user turned it.
    var isOn: Bool { isSelected }

    private var words = ""
    private var wordsShown = true

    init() {
        super.init(frame: .zero)
        configuration = .gray()
        changesSelectionAsPrimaryAction = true
        addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.onToggled?(self.isSelected)
        }, for: .primaryActionTriggered)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitToggleButtonView is made in code")
    }

    /// Its words, its title where they stand in sight, naming it either way.
    private func showWords() {
        configuration?.title = words.isEmpty || !wordsShown ? nil : words
        accessibilityLabel = words.isEmpty ? nil : words
    }
}

extension UIKitToggleButtonView: UIKitToggling {
    var form: ToggleForm { .button }

    func setOn(_ on: Bool) {
        isSelected = on
    }

    func turnAsTheUser() {
        isSelected.toggle()
        onToggled?(isSelected)
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
    }

    func setTint(_ color: UIColor?) {
        tintColor = color
    }

    func setWords(_ text: String, look: TextLook) {
        words = text
        configuration?.titleTextAttributesTransformer = look.titleTransformer(color: tintColor)
        showWords()
    }

    func setWordsShown(_ shown: Bool) {
        wordsShown = shown
        showWords()
    }
}

#endif
