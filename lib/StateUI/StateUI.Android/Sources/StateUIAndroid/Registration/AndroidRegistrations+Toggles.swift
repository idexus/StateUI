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
            let holdsContent = ControlContent.shows(made: reports.made)
            let toggle: AndroidToggleView = switch ToggleForm(made: reports.made, platform: AndroidRealization.platformToggle) {
            case .switch: AndroidSwitchView(holdsContent: holdsContent)
            case .checkbox: AndroidCheckBoxView(holdsContent: holdsContent)
            case .button: AndroidToggleButtonView(holdsContent: holdsContent)
            }
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { (toggle: Registration<ToggleContract, AndroidToggleView>) in
            toggle.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            // A switch takes no tint yet: its form's record says so.
            toggle.property(TintElementContract.tint) { view, tint in (view as? AndroidCheckBoxView)?.setTint(tint?.memberValue) }
            toggle.applies(TextMembers.captionMembers + TextMembers.captionFontMembers) { view, values in
                view.setText(TextMembers.caption(values))
                view.setLook(TextMembers.captionLook(values))
            }
            toggle.applies(
                TextAndIconElementContract.shows, IconElementContract.icon, ToggleElementContract.offIcon,
                IconPlacementElementContract.iconSize, IconPlacementElementContract.iconSide,
                IconPlacementElementContract.iconSpacing) { view, values in
                // Only a button shows a picture, and one the host finds: a switch's or a box's is never taken.
                let picture = { (source: ImageSource?) in
                    view.form == .button ? HostPicture(source, dark: false).flatMap(AndroidPictures.found) : nil
                }
                (view as? AndroidToggleButtonView)?.setPlacement(
                    side: .standing(values[IconPlacementElementContract.iconSide]),
                    spacing: values[IconPlacementElementContract.iconSpacing],
                    size: values[IconPlacementElementContract.iconSize])
                view.setFace(ToggleFace(
                    said: values[TextAndIconElementContract.shows], form: view.form, hasText: true,
                    icon: picture(values[IconElementContract.icon]), offIcon: picture(values[ToggleElementContract.offIcon])))
            }
            toggle.property(PaddingElementContract.padding) { view, padding in
                (view as? AndroidToggleButtonView)?.setPadding(padding)
            }
            // A toggle's button draws its own box as a button does; a switch and a box draw their own control.
            toggle.applies(BorderElementContract.shape, BorderElementContract.stroke, BorderElementContract.lineWidth) {
                view, values in
                (view as? AndroidToggleButtonView)?.setOutline(
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    width: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}
