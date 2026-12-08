// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AndroidRegistrations {
    /// A toggle, a switch or a check box: whether it is on, whether it can be turned, and the turn the user makes; the
    /// words it says beside it, and their color.
    static func toggles(_ registry: Registry<AndroidView>) {
        // Each form is another control: the toggle is made as the one it is made with, Android's own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> AndroidToggleView in
            let toggle: AndroidToggleView = switch ToggleForm(made: reports.made, platform: AndroidRealization.platformToggle) {
            case .switch: AndroidSwitchView()
            case .checkbox: AndroidCheckBoxView()
            case .button: AndroidToggleButtonView()
            }
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { (toggle: Registration<ToggleContract, AndroidToggleView>) in
            toggle.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            // A switch takes no tint yet: its form's record says so.
            toggle.property(TintElementContract.tint) { view, tint in (view as? AndroidCheckBoxView)?.setTint(tint?.memberValue) }
            toggle.applies(TextMembers.captionMembers) { view, values in
                view.setText(TextMembers.caption(values))
                view.setLook(TextMembers.captionLook(values))
            }
            toggle.property(TextAndIconElementContract.shows) { view, shows in
                view.setWordsShown(TextAndIconArithmetic.toggleShowsWords(shows, form: view.form))
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}
