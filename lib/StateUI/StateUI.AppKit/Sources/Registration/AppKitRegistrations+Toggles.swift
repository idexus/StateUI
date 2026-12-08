// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AppKitRegistrations {
    /// A toggle, a switch or a check box: one value the user turns on, taken whole with the enabled state and the words
    /// each says beside it, in their case and color.
    static func toggles(_ registry: Registry<NSView>) {
        // Each form is another control: the toggle is made as the one it is made with, the Mac's own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> NSView in
            let toggle: any AppKitToggling = switch ToggleForm(made: reports.made, platform: AppKitRealization.platformToggle) {
            case .switch: AppKitSwitchView()
            case .checkbox: AppKitCheckBoxView()
            case .button: AppKitToggleButtonView()
            }
            toggle.onToggled = { on in
                reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled)
            }
            return toggle
        }, members: { (toggle: Registration<ToggleContract, NSView>) in
            toggle.applies(
                ToggleElementContract.isOn, EnabledElementContract.isEnabled, TintElementContract.tint,
                TextAndIconElementContract.shows, TextMembers.captionMembers) { view, values in
                let control = view as! any AppKitToggling
                control.apply(
                    on: values[ToggleElementContract.isOn] ?? false,
                    enabled: values[EnabledElementContract.isEnabled] ?? true,
                    tint: values[TintElementContract.tint].flatMap { nsColor($0.memberValue) },
                    text: TextMembers.caption(values),
                    textColor: values[TextColorElementContract.textColor].flatMap { nsColor($0.memberValue) },
                    wordsShown: TextAndIconArithmetic.toggleShowsWords(
                        values[TextAndIconElementContract.shows], form: control.form))
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}

#endif
