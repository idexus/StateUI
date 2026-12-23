// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// A toggle, a switch or a check box: whether it is on, whether it can be turned, and the turn the user makes; its color,
    /// and the words it says beside it.
    static func toggles(_ registry: Registry<GTKView>) {
        // Each form is another control: the toggle is made as the one it is made with, GNOME's own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> GTKToggleView in
            let holdsContent = ControlContent.shows(made: reports.made)
            let toggle: GTKToggleView = switch ToggleForm(made: reports.made, platform: GTKRealization.platformToggle) {
            case .switch: GTKSwitchView(holdsContent: holdsContent)
            case .checkbox: GTKCheckBoxView(holdsContent: holdsContent)
            case .button: GTKToggleButtonView(holdsContent: holdsContent)
            }
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { (toggle: Registration<ToggleContract, GTKToggleView>) in
            toggle.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            toggle.property(TintElementContract.tint) { view, tint in view.setTint(tint?.memberValue) }
            toggle.applies(TextMembers.captionMembers + TextMembers.captionFontMembers) { view, values in
                view.setCaption(TextMembers.caption(values), look: TextMembers.captionLook(values))
            }
            toggle.applies(
                TextAndIconElementContract.shows, IconElementContract.icon, ToggleElementContract.offIcon,
                IconPlacementElementContract.iconSize, IconPlacementElementContract.iconSide,
                IconPlacementElementContract.iconSpacing) { view, values in
                // Only a button shows a picture, and one the host finds: a switch's or a box's is never made.
                let picture = { (source: ImageSource?) in
                    view.form == .button ? HostPicture(source, dark: false).flatMap(GTKPictures.found) : nil
                }
                (view as? GTKToggleButtonView)?.setPlacement(
                    side: .standing(values[IconPlacementElementContract.iconSide]),
                    spacing: values[IconPlacementElementContract.iconSpacing],
                    size: values[IconPlacementElementContract.iconSize])
                view.setFace(ToggleFace(
                    said: values[TextAndIconElementContract.shows], form: view.form, hasText: true,
                    icon: picture(values[IconElementContract.icon]), offIcon: picture(values[ToggleElementContract.offIcon])))
            }
            toggle.property(PaddingElementContract.padding) { view, padding in
                (view as? GTKToggleButtonView)?.setPadding(padding)
            }
            // A toggle's button stands in its own box as a button does - its fill the view's background; a switch
            // and a box draw their own control.
            toggle.applies(BorderElementContract.shape, BorderElementContract.stroke, BorderElementContract.lineWidth) {
                view, values in
                (view as? GTKToggleButtonView)?.setOutline(
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    lineWidth: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}
