// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WinUIRegistrations {
    /// A Switch and a CheckBox: whether it is on, whether it can be turned, and the turn the user makes; its color,
    /// and the words it says and their color.
    static func toggles(_ registry: Registry<WinUIView>) {
        registry.add(SwitchContract.self, create: { reports in
            let toggle = WinUISwitchView()
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { toggle in
            toggle.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            toggle.property(TintElementContract.tint) { view, tint in view.setTint(tint?.memberValue) }
            toggle.applies(TextMembers.captionMembers) { view, values in
                view.setWords(TextMembers.caption(values), color: values[TextColorElementContract.textColor]?.memberValue)
            }
            toggle.declares(ToggleElementContract.toggled)
        })
        registry.add(CheckBoxContract.self, create: { reports in
            let box = WinUICheckBoxView()
            box.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return box
        }, members: { box in
            box.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            box.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            box.property(TintElementContract.tint) { view, tint in view.setTint(tint?.memberValue) }
            box.applies(TextMembers.captionMembers) { view, values in
                view.setWords(TextMembers.caption(values), color: values[TextColorElementContract.textColor]?.memberValue)
            }
            box.declares(ToggleElementContract.toggled)
        })
    }
}
