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

    init(form: ToggleForm, _ make: (_ number: Int64) -> StateUIObjectRef?) {
        self.form = form
        super.init(make)
    }

    /// Whether the control stands on.
    var isOn: Bool { stateui_winui_toggle_is_on(handle) }

    /// Turns the control on or off.
    func setOn(_ on: Bool) {
        stateui_winui_toggle_set_on(handle, on)
    }

    /// Turns it as the user does: the control flips through its own toggle and reports the turn.
    func turnAsTheUser() {
        stateui_winui_toggle_press(handle)
    }

    /// The words the control says - a switch's header over its track, a check box's words beside its box - and
    /// their color; nil for the platform's. Out of sight they name it still (`MountedElement.accessibilityDescription`).
    func setWords(_ words: String, color: MemberValue?) {
        self.words = (words, color)
        let argb = color?.argb
        stateui_winui_toggle_set_words(handle, wordsShown ? words : "", argb != nil, argb ?? 0)
    }

    /// Whether its words stand in sight.
    func setWordsShown(_ shown: Bool) {
        guard shown != wordsShown else { return }
        wordsShown = shown
        setWords(words.text, color: words.color)
    }

    private var words: (text: String, color: MemberValue?) = ("", nil)
    private var wordsShown = true

    /// The words the control says now, read back from WinUI.
    var text: String {
        WinUIView.words(of: handle)
    }

    override func detach() {
        super.detach()
        onToggled = nil
    }
}
