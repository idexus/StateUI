// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WebRegistrations {
    /// A toggle, a switch or a check box: whether it is on, whether it can be turned, its color, and the turn the user makes;
    /// the words it says beside it and their color.
    static func toggles(_ registry: Registry<WebDOMView>) {
        // Each form is another control: the toggle is made as the one it is made with, the Web's own where unsaid.
        registry.add(ToggleContract.self, create: { reports in
            let toggle = WebToggleView(switch: ToggleForm(made: reports.made, platform: WebRealization.platformToggle) == .switch)
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { toggle in
            toggle.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            toggle.property(TintElementContract.tint) { view, tint in view.setTint(tint?.memberValue) }
            toggle.applies(TextMembers.captionMembers) { view, values in
                view.setWords(TextMembers.caption(values), color: values[TextColorElementContract.textColor]?.memberValue)
            }
            toggle.property(TextAndIconElementContract.shows) { view, shows in
                view.setWordsShown(TextAndIconArithmetic.toggleShowsWords(shows))
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}
