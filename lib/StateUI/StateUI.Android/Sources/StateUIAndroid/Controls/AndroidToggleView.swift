// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A control that is on or off: one of Android's `CompoundButton`s - a `TextView`, so one with words of
/// its own shows them - whose flip reaches Swift through its `StateUIListener`.
@MainActor
class AndroidToggleView: AndroidTextualView {
    /// The view's click is its own - a switch's and a check box's turn - which a press on it leaves be.
    override var ownsClick: Bool { true }

    /// What the control does when the user turns it.
    var onToggled: ((Bool) -> Void)?

    /// The form it is made as.
    let form: ToggleForm

    init(form: ToggleForm, _ make: (_ number: Int64) -> JavaObject) {
        self.form = form
        super.init(make)
        listen(JavaAPI.setOnCheckedChangeListener)
    }

    /// Whether the control stands on.
    var isOn: Bool { Java.callBool(reference, JavaAPI.isChecked) }

    /// Turns the control on or off.
    func setOn(_ on: Bool) {
        Java.call(reference, JavaAPI.setChecked, .bool(on))
    }

    /// Its words, beside it where they stand in sight; out of sight they name it still
    /// (`MountedElement.accessibilityDescription`).
    override func setText(_ text: String) {
        words = text
        show(wordsShown ? text : "")
    }

    /// Shows `text` as its words now - none where they stand out of sight: each form its own way.
    func show(_ text: String) {
        super.setText(text)
    }

    /// Whether its words stand in sight.
    func setWordsShown(_ shown: Bool) {
        guard shown != wordsShown else { return }
        wordsShown = shown
        setText(words)
    }

    private var words = ""
    private var wordsShown = true

    /// Turns it as the user's tap does: the control flips and its listener reports the turn.
    func turnAsTheUser() {
        _ = Java.callBool(reference, JavaAPI.performClick)
    }

    override func detach() {
        super.detach()
        onToggled = nil
    }
}
