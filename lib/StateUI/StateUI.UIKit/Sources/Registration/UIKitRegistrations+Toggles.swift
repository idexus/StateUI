// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension UIKitRegistrations {
    /// A toggle, a switch or a check box: whether it is on, whether it can be turned, and the turn the user makes; its color,
    /// and the words it says beside it.
    static func toggles(_ registry: Registry<UIView>) {
        // Each form is another control: the toggle is made as the one it is made with, iOS's own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> UIView in
            let toggle: any UIKitToggling = switch ToggleForm(made: reports.made, platform: UIKitRealization.platformToggle) {
            case .switch: UIKitSwitchView()
            case .checkbox: UIKitCheckBoxView()
            case .button: UIKitToggleButtonView()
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
            toggle.property(TextAndIconElementContract.shows) { view, shows in
                let control = view as! any UIKitToggling
                control.setWordsShown(TextAndIconArithmetic.toggleShowsWords(shows, form: control.form))
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}
#endif
