// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A control that is on or off - a WinUI `ToggleSwitch` or `CheckBox` - whose turn reaches Swift through the relay.
/// Design: docs/design/platforms/winui/controls.md#on-or-off
@MainActor
class WinUIToggleView: WinUIView {
    override var takesDirection: Bool { true }

    /// What the control does when the user turns it.
    var onToggled: ((Bool) -> Void)?

    /// The form it is made as.
    let form: ToggleForm

    /// The layout its content stands in, where its words stand - a switch's header, a box's or a button's content;
    /// nil for a toggle made for its words.
    /// Design: docs/design/host/layout.md#a-toggles-content
    let contentLayout: WinUISingleChildView?

    init(form: ToggleForm, holdsContent: Bool = false, _ make: (_ number: Int64) -> StateUIObjectRef?) {
        contentLayout = holdsContent ? WinUISingleChildView() : nil
        self.form = form
        super.init(make)
        if let contentLayout { stateui_winui_toggle_set_view(handle, contentLayout.handle) }
    }

    /// Whether the control stands on.
    var isOn: Bool { stateui_winui_toggle_is_on(handle) }

    /// Turns the control on or off.
    func setOn(_ on: Bool) {
        stateui_winui_toggle_set_on(handle, on)
        showFace()
    }

    /// Turns it as the user does: the control flips through its own toggle and reports the turn.
    func turnAsTheUser() {
        stateui_winui_toggle_press(handle)
    }

    /// The user turned it: its face follows the state it now stands in, then the turn is reported.
    func turned(_ on: Bool) {
        showFace()
        onToggled?(on)
    }

    /// The words the control says - a switch's header over its track, a check box's words beside its box - and
    /// their color; nil for the platform's. Out of sight they name it still (`MountedElement.accessibilityDescription`).
    func setWords(_ words: String, color: MemberValue?) {
        self.words = (words, color)
        showFace()
    }

    /// What it shows of its words - and, a button, of its pictures - on and off.
    func setFace(_ face: ToggleFace<HostPicture>) {
        self.face = face
        showFace()
    }

    /// Shows `picture` - the one of the state it stands in, nil for none - beside `words` or in their place: a switch
    /// and a box show none.
    func show(picture: HostPicture?, words: String) {}

    private var words: (text: String, color: MemberValue?) = ("", nil)
    private var face = ToggleFace<HostPicture>(said: nil, form: .button, hasText: false)
    private var shown: (words: String, argb: UInt32?, picture: HostPicture?)?

    /// Its words and picture as its face shows them standing as it stands, written where any of them changed.
    private func showFace() {
        var face = self.face
        face.hasText = !words.text.isEmpty
        let now = face.shown(isOn: isOn)
        let next = (words: now.text ? words.text : "", argb: words.color?.argb, picture: now.picture)
        if let shown, shown.words == next.words, shown.argb == next.argb, shown.picture == next.picture { return }
        shown = next
        // Holding content it shows that in place of its words and picture, which name it still.
        guard contentLayout == nil else { return }
        stateui_winui_toggle_set_words(handle, next.words, next.argb != nil, next.argb ?? 0)
        if next.picture != nil || form == .button { show(picture: next.picture, words: next.words) }
    }

    /// The words the control says now, read back from WinUI.
    var text: String {
        WinUIView.words(of: handle)
    }

    override func detach() {
        super.detach()
        onToggled = nil
    }
}
