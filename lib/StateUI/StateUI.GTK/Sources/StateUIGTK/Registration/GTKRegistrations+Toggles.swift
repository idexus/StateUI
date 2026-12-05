// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// A Switch and a CheckBox: whether it is on, whether it can be turned, and the turn the user makes; its color,
    /// and the words it says beside it.
    static func toggles(_ registry: Registry<GTKView>) {
        // Each form is another control: the toggle is made as the one it is made with, GNOME's own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> GTKToggleView in
            let toggle: GTKToggleView = switch ToggleForm(made: reports.made, platform: GTKRealization.platformToggle) {
            case .switch: GTKSwitchView()
            case .checkbox: GTKCheckBoxView()
            }
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { (toggle: Registration<ToggleContract, GTKToggleView>) in
            toggle.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            toggle.property(TintElementContract.tint) { view, tint in view.setTint(tint?.memberValue) }
            toggle.applies(TextMembers.captionMembers) { view, values in
                view.setCaption(TextMembers.caption(values), look: TextMembers.captionLook(values))
            }
            toggle.declares(ToggleElementContract.toggled)
        })
        registry.add(SwitchContract.self, create: { reports in
            let toggle = GTKSwitchView()
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { toggle in
            toggle.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            toggle.property(TintElementContract.tint) { view, tint in view.setTint(tint?.memberValue) }
            toggle.applies(TextMembers.captionMembers) { view, values in
                view.setCaption(TextMembers.caption(values), look: TextMembers.captionLook(values))
            }
            toggle.declares(ToggleElementContract.toggled)
        })
        registry.add(CheckBoxContract.self, create: { reports in
            let box = GTKCheckBoxView()
            box.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return box
        }, members: { box in
            box.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            box.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            box.property(TintElementContract.tint) { view, tint in view.setTint(tint?.memberValue) }
            box.applies(TextMembers.captionMembers) { view, values in
                view.setCaption(TextMembers.caption(values), look: TextMembers.captionLook(values))
            }
            box.declares(ToggleElementContract.toggled)
        })
    }
}
