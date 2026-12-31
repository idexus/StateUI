// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AndroidRegistrations {
    /// A Button: its caption and its icon, its look, and the three moments of a press.
    static func buttons(_ registry: Registry<AndroidView>) {
        registry.add(ButtonContract.self, create: { reports in
            let button = AndroidButtonView(kind: ButtonForm.made(reports.made), holdsContent: ControlContent.shows(made: reports.made))
            button.onClicked = { reports.raise(ClickElementContract.clicked) }
            button.onPressed = { reports.raise(PressElementContract.pressed) }
            button.onReleased = { reports.raise(PressElementContract.released) }
            return button
        }, members: { button in
            button.applies(TextMembers.members) { view, values in applyText(view, values) }
            button.property(LetterSpacingElementContract.letterSpacing) { view, spacing in
                view.setLetterSpacing(spacing ?? 0)
            }
            button.applies(
                IconElementContract.icon, IconPlacementElementContract.iconSide, IconPlacementElementContract.iconSpacing, IconPlacementElementContract.iconSize,
                ContentModeElementContract.contentMode, TextAndIconElementContract.shows) { view, values in
                // A picture the host finds none of stands nowhere: the words stand in its place.
                let icon = HostPicture(values[IconElementContract.icon], dark: false).flatMap(AndroidPictures.found)
                // A button's words are its face, always written.
                let shown = TextAndIconArithmetic.shown(
                    values[TextAndIconElementContract.shows], hasText: true, hasPicture: icon != nil, onABar: false)
                view.setIcon(
                    shown.icon ? icon : nil, side: .standing(values[IconPlacementElementContract.iconSide]),
                    spacing: values[IconPlacementElementContract.iconSpacing], size: values[IconPlacementElementContract.iconSize],
                    aspect: values[ContentModeElementContract.contentMode] ?? .fit, showsWords: shown.text)
            }
            button.applies(
                BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth) { view, values in
                view.setOutline(
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    width: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            button.property(LineBreakElementContract.lineBreak) { view, breaking in
                view.setLines(breaking: breaking ?? .wordWrap, maximum: nil)
            }
            button.property(EnabledElementContract.isEnabled) { view, enabled in
                view.setEnabled(enabled ?? true)
            }
            // The role's look; its key is the window's (`KeyboardShortcuts.pressing`).
            button.property(ButtonContract.role) { view, role in view.setRole(role) }
            // Its form is read as it is made, and its address is the host layer's to open as it is chosen.
            button.property(ButtonContract.kind) { _, _ in }
            button.property(ButtonContract.address) { _, _ in }
            button.declares(ClickElementContract.clicked)
            button.declares(PressElementContract.pressed)
            button.declares(PressElementContract.released)
        })
    }
}
