// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension UIKitRegistrations {
    /// A Switch and a CheckBox: whether it is on, whether it can be turned, and the turn the user makes; its color,
    /// and the words it says beside it.
    static func toggles(_ registry: Registry<UIView>) {
        // Each form is another control: the toggle is made as the one it is made with, iOS's own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> UIView in
            let toggle: any UIKitToggling = switch ToggleForm(made: reports.made, platform: UIKitRealization.platformToggle) {
            case .switch: UIKitSwitchView()
            case .checkbox: UIKitCheckBoxView()
            }
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { (toggle: Registration<ToggleContract, UIView>) in
            toggle.property(ToggleElementContract.isOn) { view, on in (view as! any UIKitToggling).setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in
                (view as! any UIKitToggling).setEnabled(enabled ?? true)
            }
            toggle.property(TintElementContract.tint) { view, tint in
                (view as! any UIKitToggling).setTint(tint.flatMap { UIColor(stateUI: $0.memberValue) })
            }
            toggle.applies(TextMembers.captionMembers) { view, values in
                (view as! any UIKitToggling).setWords(TextMembers.caption(values), look: TextMembers.captionLook(values))
            }
            toggle.declares(ToggleElementContract.toggled)
        })
        registry.add(SwitchContract.self, create: { reports in
            let toggle = UIKitSwitchView()
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { toggle in
            toggle.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            toggle.property(TintElementContract.tint) { view, tint in
                view.control.onTintColor = tint.flatMap { UIColor(stateUI: $0.memberValue) }
            }
            toggle.applies(TextMembers.captionMembers) { view, values in
                view.setCaption(
                    TextMembers.caption(values),
                    color: values[TextColorElementContract.textColor].flatMap { UIColor(stateUI: $0.memberValue) })
            }
            toggle.declares(ToggleElementContract.toggled)
        })
        registry.add(CheckBoxContract.self, create: { reports in
            let box = UIKitCheckBoxView()
            box.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return box
        }, members: { box in
            box.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            box.property(EnabledElementContract.isEnabled) { view, enabled in view.isEnabled = enabled ?? true }
            box.property(TintElementContract.tint) { view, tint in
                view.tintColor = tint.flatMap { UIColor(stateUI: $0.memberValue) }
            }
            box.applies(TextMembers.captionMembers) { view, values in
                view.setText(TextMembers.caption(values))
                view.setLook(TextMembers.captionLook(values))
            }
            box.declares(ToggleElementContract.toggled)
        })
    }
}
#endif
