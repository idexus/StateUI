// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUIHost

/// A native button that stays pressed while it is on - a toggle's form on a toolbar: the system's own button that
/// changes its selection as its action, its words its title, its picture its state's; the program's writes report
/// nothing.
/// Design: docs/design/views/controls.md#a-toggles-form
@MainActor
final class UIKitToggleButtonView: UIButton {
    /// What the view does when the user turned it.
    var onToggled: ((Bool) -> Void)?

    /// Whether it is on, as the tree last said or the user turned it.
    var isOn: Bool { isSelected }

    private var words = ""

    /// What it shows of its words and pictures, on and off.
    private var face = ToggleFace<UIImage>(said: nil, form: .button, hasText: false)

    init() {
        super.init(frame: .zero)
        configuration = .gray()
        changesSelectionAsPrimaryAction = true
        addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.showFace()
            self.onToggled?(self.isSelected)
        }, for: .primaryActionTriggered)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitToggleButtonView is made in code")
    }

    /// Its words, its title where they stand in sight, naming it either way; the picture of the state it stands in.
    private func showFace() {
        let shown = face.shown(isOn: isSelected)
        configuration?.title = words.isEmpty || !shown.text ? nil : words
        configuration?.image = shown.picture
        configuration?.imagePlacement = .leading
        configuration?.imagePadding = 8
        accessibilityLabel = words.isEmpty ? nil : words
    }
}

extension UIKitToggleButtonView: UIKitToggling {
    var form: ToggleForm { .button }

    func setOn(_ on: Bool) {
        isSelected = on
        showFace()
    }

    func turnAsTheUser() {
        isSelected.toggle()
        showFace()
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
        face.hasText = !text.isEmpty
        configuration?.titleTextAttributesTransformer = look.titleTransformer(color: tintColor)
        showFace()
    }

    func setFace(_ face: ToggleFace<UIImage>) {
        self.face = face
        self.face.hasText = !words.isEmpty
        showFace()
    }
}

#endif
