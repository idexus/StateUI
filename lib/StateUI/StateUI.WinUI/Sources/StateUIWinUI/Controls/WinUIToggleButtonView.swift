// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A toggle as a button that stays pressed while it is on - its form on a toolbar: a WinUI `ToggleButton`, its words
/// its content, the picture of its state beside them or in their place as a button stands one.
@MainActor
final class WinUIToggleButtonView: WinUIToggleView {
    init() {
        super.init(form: .button) { number in stateui_winui_toggle_button_make(number) }
    }

    /// Its content, the picture with the words, as a button's; its words alone where it shows none, as written.
    override func show(picture: HostPicture?, words: String) {
        guard let picture else { return }
        stateui_winui_button_set_content(
            handle, words, WinUIStrings.lines(WinUIPictures.lines(picture)), IconSide.start.rawValue, -1,
            ContentMode.fit.rawValue, -1, false, false)
    }
}
