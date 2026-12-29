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

    // Keep the native mark inside the moving box. Only the words extend past its opposite edge.
    override var framedReach: (left: Int32, top: Int32, right: Int32, bottom: Int32) {
        let reach = super.framedReach
        guard form != .button else { return reach }
        let markAtLeft = (form == .checkbox) == (direction == .leftToRight)
        let extra = reach.left + reach.right
        return (markAtLeft ? 0 : extra, reach.top, markAtLeft ? extra : 0, reach.bottom)
    }

    /// The layout holding the control and, over it, its content; nil for a toggle made for its words.
    /// Design: docs/design/platforms/android/controls.md#a-controls-content
    private(set) var contentHolder: AndroidControlContent?

    /// What a layout places: the holder of a toggle made for content, else the control.
    override var outermost: jobject { contentHolder?.reference ?? reference }

    /// A toggle of `form`; `holdsContent` makes it for the views it stands in place of its words.
    init(form: ToggleForm, holdsContent: Bool = false, _ make: (_ number: Int64) -> JavaObject) {
        self.form = form
        super.init(make)
        listen(JavaAPI.setOnCheckedChangeListener)
        if holdsContent { contentHolder = AndroidControlContent(face: self) }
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
        showFace()
    }

    /// What it shows of its words - and, a button, of its picture.
    func setFace(_ face: ToggleFace<HostPicture>) {
        self.face = face
        showFace()
    }

    /// The user turned it.
    func turned(_ on: Bool) {
        onToggled?(on)
    }

    /// Shows `text` as its words now - none where they stand out of sight: each form its own way.
    func show(_ text: String) {
        super.setText(text)
    }

    /// Shows `picture`, nil for none: a switch and a box show none.
    func show(picture: HostPicture?) {}

    private var words = ""
    private var face = ToggleFace<HostPicture>(said: nil, form: .button, hasText: false)
    private var shown: (text: String, picture: HostPicture?)?

    /// Its words and picture as its face shows them, each written where it changed.
    private func showFace() {
        var face = self.face
        face.hasText = !words.isEmpty
        let now = face.shown
        // Holding content it shows that in place of its words, which name it still.
        let text = now.text && contentHolder == nil ? words : ""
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

extension AndroidToggleView: AndroidContentFace {
    /// The room it keeps for its words: its padding and its switch's or box's - a switch's gap beside its thumb
    /// too, which Android keeps only where it draws words.
    var contentRoom: (left: Double, top: Double, right: Double, bottom: Double) {
        func points(_ method: jmethodID) -> Double { Double(Java.callInt(reference, method)) / density }
        var room = (left: points(JavaAPI.getCompoundPaddingLeft), top: points(JavaAPI.getCompoundPaddingTop),
                    right: points(JavaAPI.getCompoundPaddingRight), bottom: points(JavaAPI.getCompoundPaddingBottom))
        guard form == .switch else { return room }
        let gap = points(JavaAPI.getSwitchPadding)
        if Java.callInt(reference, JavaAPI.getLayoutDirection) == 1 { room.left += gap } else { room.right += gap }
        return room
    }
}
