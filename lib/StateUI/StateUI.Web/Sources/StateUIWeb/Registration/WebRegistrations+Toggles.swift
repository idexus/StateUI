// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WebRegistrations {
    /// A toggle, a switch or a check box: whether it is on, whether it can be turned, its color, and the turn the user makes;
    /// the words it says beside it and their color.
    static func toggles(_ registry: Registry<WebDOMView>) {
        // Each form is another control: the toggle is made as the one it is made with, the Web's own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> WebDOMView in
            let holdsContent = ControlContent.shows(made: reports.made)
            let toggle: any WebToggling = switch ToggleForm(made: reports.made, platform: WebRealization.platformToggle) {
            case .switch: WebToggleView(switch: true, holdsContent: holdsContent)
            case .checkbox: WebToggleView(switch: false, holdsContent: holdsContent)
            case .button: WebToggleButtonView(holdsContent: holdsContent)
            }
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { toggle in
            toggle.property(ToggleElementContract.isOn) { view, on in (view as! any WebToggling).setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            toggle.property(TintElementContract.tint) { view, tint in (view as! any WebToggling).setTint(tint?.memberValue) }
            toggle.applies(TextMembers.captionMembers + TextMembers.captionFontMembers) { view, values in
                (view as! any WebToggling).setWords(TextMembers.caption(values), look: TextMembers.captionLook(values))
            }
            toggle.applies(
                TextAndIconElementContract.shows, IconElementContract.icon, ToggleElementContract.offIcon,
                IconPlacementElementContract.iconSize, IconPlacementElementContract.iconSide,
                IconPlacementElementContract.iconSpacing) { view, values in
                let control = view as! any WebToggling
                // Only a button shows a picture: a switch's or a box's is never made.
                let picture = { (source: ImageSource?) in control.form == .button ? HostPicture(source, dark: false) : nil }
                (view as? WebToggleButtonView)?.setPlacement(
                    side: .standing(values[IconPlacementElementContract.iconSide]),
                    spacing: values[IconPlacementElementContract.iconSpacing],
                    size: values[IconPlacementElementContract.iconSize])
                control.setFace(ToggleFace(
                    said: values[TextAndIconElementContract.shows], form: control.form, hasText: true,
                    icon: picture(values[IconElementContract.icon]), offIcon: picture(values[ToggleElementContract.offIcon])))
            }
            toggle.property(PaddingElementContract.padding) { view, padding in
                (view as? WebToggleButtonView)?.setPadding(padding)
            }
            // A toggle's button stands in its own box as a button does; a switch and a box stand on the view's ground.
            toggle.applies(
                BackgroundElementContract.background, BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth) { view, values in
                let background = values[BackgroundElementContract.background]?.memberValue
                guard let button = view as? WebToggleButtonView else { return view.setBackground(background) }
                button.setBox(
                    fill: background, stroke: values[BorderElementContract.stroke]?.memberValue,
                    lineWidth: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}
