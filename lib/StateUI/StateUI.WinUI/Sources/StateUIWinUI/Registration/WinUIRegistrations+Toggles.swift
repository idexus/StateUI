// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WinUIRegistrations {
    /// A toggle, a switch or a check box: whether it is on, whether it can be turned, and the turn the user makes; its color,
    /// the words it says and their color, and the keys that turn it - WinUI's own accelerator on it, which turns it as
    /// the user does.
    static func toggles(_ registry: Registry<WinUIView>) {
        // Each form is another control: the toggle is made as the one it is made with, Windows' own where unsaid.
        registry.add(ToggleContract.self, create: { reports -> WinUIToggleView in
            let holdsContent = ControlContent.shows(made: reports.made)
            let toggle: WinUIToggleView = switch ToggleForm(made: reports.made, platform: WinUIRealization.platformToggle) {
            case .switch: WinUISwitchView(holdsContent: holdsContent)
            case .checkbox: WinUICheckBoxView(holdsContent: holdsContent)
            case .button: WinUIToggleButtonView(holdsContent: holdsContent)
            }
            toggle.onToggled = { on in reports.report(ToggleElementContract.isOn, on, as: ToggleElementContract.toggled) }
            return toggle
        }, members: { (toggle: Registration<ToggleContract, WinUIToggleView>) in
            toggle.property(ToggleElementContract.isOn) { view, on in view.setOn(on ?? false) }
            toggle.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            toggle.property(TintElementContract.tint) { view, tint in view.setTint(tint?.memberValue) }
            toggle.property(ShortcutElementContract.keyboardShortcut) { view, shortcut in view.setShortcut(shortcut) }
            toggle.applies(TextMembers.captionMembers + TextMembers.captionFontMembers) { view, values in
                // A toggle showing content shows none of its words: their look stays unwritten, or its content wears
                // it - WinUI hands a control's font and color down to what stands in it.
                let dresses = view.contentLayout == nil
                view.setWords(
                    TextMembers.caption(values), color: dresses ? values[TextColorElementContract.textColor]?.memberValue : nil)
                // The words' font on the control - the platform's where the tree says none.
                guard dresses else { return }
                let look = TextMembers.captionLook(values)
                view.setFont(look)
                view.setTextScales(look.scales)
            }
            toggle.applies(
                TextAndIconElementContract.shows, IconElementContract.icon, ToggleElementContract.offIcon,
                IconPlacementElementContract.iconSize, IconPlacementElementContract.iconSide,
                IconPlacementElementContract.iconSpacing) { view, values in
                // Only a button shows a picture, and one the host finds: a switch's or a box's is never made.
                let picture = { (source: ImageSource?) in
                    view.form == .button ? HostPicture(source, dark: false).flatMap(WinUIPictures.found) : nil
                }
                (view as? WinUIToggleButtonView)?.setPlacement(
                    side: .standing(values[IconPlacementElementContract.iconSide]),
                    spacing: values[IconPlacementElementContract.iconSpacing],
                    size: values[IconPlacementElementContract.iconSize])
                view.setFace(ToggleFace(
                    said: values[TextAndIconElementContract.shows], form: view.form, hasText: true,
                    icon: picture(values[IconElementContract.icon]), offIcon: picture(values[ToggleElementContract.offIcon])))
            }
            toggle.property(PaddingElementContract.padding) { view, padding in
                (view as? WinUIToggleButtonView)?.setPadding(padding)
            }
            // A toggle's button stands in its own box as a button does; a switch and a box are drawn over the view's
            // ground, as any view.
            toggle.applies(
                BackgroundElementContract.background, BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth) { view, values in
                let background = values[BackgroundElementContract.background]?.memberValue
                guard let button = view as? WinUIToggleButtonView else {
                    return view.setBackground(HostMaterial(background).painted)
                }
                button.setBox(
                    fill: HostMaterial(background).painted, background: background,
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    lineWidth: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            toggle.declares(ToggleElementContract.toggled)
        })
    }
}
