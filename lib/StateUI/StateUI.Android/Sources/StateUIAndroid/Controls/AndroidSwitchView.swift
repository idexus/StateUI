// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A toggle as a switch: an `android.widget.Switch`, its words at its start and its thumb at its end.
@MainActor
final class AndroidSwitchView: AndroidToggleView {
    init(holdsContent: Bool = false) {
        super.init(form: .switch, holdsContent: holdsContent) { _ in Java.new(JavaAPI.switchView, JavaAPI.newSwitch, .object(AndroidRuntime.context)) }
    }
}
