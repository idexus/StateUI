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
        showFace()
    }

    /// Its words, beside it where they stand in sight; out of sight they name it still
    /// (`MountedElement.accessibilityDescription`).
    override func setText(_ text: String) {
        words = text
        showFace()
    }

    /// What it shows of its words - and, a button, of its pictures - on and off.
    func setFace(_ face: ToggleFace<HostPicture>) {
        self.face = face
        showFace()
    }

    /// The user turned it: its face follows the state it now stands in, then the turn is reported.
    func turned(_ on: Bool) {
        showFace()
        onToggled?(on)
    }

    /// Shows `text` as its words now - none where they stand out of sight: each form its own way.
    func show(_ text: String) {
        super.setText(text)
    }

    /// Shows `picture` - the one of the state it stands in, nil for none: a switch and a box show none.
    func show(picture: HostPicture?) {}

    private var words = ""
    private var face = ToggleFace<HostPicture>(said: nil, form: .button, hasText: false)
    private var shown: (text: String, picture: HostPicture?)?

    /// Its words and picture as its face shows them standing as it stands, each written where it changed.
    private func showFace() {
        var face = self.face
        face.hasText = !words.isEmpty
        let now = face.shown(isOn: isOn)
        let text = now.text ? words : ""
        if shown?.text != text { show(text) }
        if shown.map({ $0.picture != now.picture }) ?? true { show(picture: now.picture) }
        shown = (text, now.picture)
    }

    /// Turns it as the user's tap does: the control flips and its listener reports the turn.
    func turnAsTheUser() {
        _ = Java.callBool(reference, JavaAPI.performClick)
    }

    override func detach() {
        super.detach()
        onToggled = nil
    }
}
