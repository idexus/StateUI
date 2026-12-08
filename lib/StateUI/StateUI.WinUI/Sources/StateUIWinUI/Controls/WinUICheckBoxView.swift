// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A toggle as a check box: a WinUI `CheckBox`, its words beside its box.
@MainActor
final class WinUICheckBoxView: WinUIToggleView {
    init() {
        super.init(form: .checkbox) { number in stateui_winui_check_box_make(number) }
    }
}
