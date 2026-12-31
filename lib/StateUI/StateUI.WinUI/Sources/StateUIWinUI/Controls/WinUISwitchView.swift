// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A toggle as a switch: a WinUI `ToggleSwitch`, its words its header.
@MainActor
final class WinUISwitchView: WinUIToggleView {
    init(holdsContent: Bool = false) {
        super.init(form: .switch, holdsContent: holdsContent) { number in stateui_winui_switch_make(number) }
    }
}
