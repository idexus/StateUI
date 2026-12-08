// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A toggle as a button that stays pressed while it is on - its form on a toolbar: a WinUI `ToggleButton`, its words
/// its content.
@MainActor
final class WinUIToggleButtonView: WinUIToggleView {
    init() {
        super.init(form: .button) { number in stateui_winui_toggle_button_make(number) }
    }
}
