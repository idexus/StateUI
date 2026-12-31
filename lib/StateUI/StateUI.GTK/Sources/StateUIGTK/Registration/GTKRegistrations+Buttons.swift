// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// A Button: its caption, its picture and their look, whether it takes a press, the press and the click.
    static func buttons(_ registry: Registry<GTKView>) {
        registry.add(ButtonContract.self, create: { reports in
            // A button holding a menu is GTK's menu button or libadwaita's split button, made so from the first.
            let button = GTKButtonView(
                kind: ButtonForm.made(reports.made),
                menu: ButtonMenu.opening(made: reports.made), holdsContent: ControlContent.shows(made: reports.made))
            button.onClicked = { reports.raise(ClickElementContract.clicked) }
            button.onPressed = { reports.raise(PressElementContract.pressed) }
            button.onReleased = { reports.raise(PressElementContract.released) }
            return button
        }, members: { button in
            button.applies(TextMembers.members) { view, values in applyText(view, values) }
            button.property(LetterSpacingElementContract.letterSpacing) { view, spacing in
                view.setLook { $0.letterSpacing = spacing ?? 0 }
            }
            button.applies(
                BackgroundElementContract.background, BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth) { view, values in
                view.setBox(
                    fill: HostMaterial(values[BackgroundElementContract.background]?.memberValue).painted,
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    lineWidth: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            button.applies(
                IconElementContract.icon, IconPlacementElementContract.iconSide, IconPlacementElementContract.iconSpacing, IconPlacementElementContract.iconSize,
                ContentModeElementContract.contentMode, TextAndIconElementContract.shows) { view, values in
                // A picture the host finds none of stands nowhere: the words stand in its place.
                let picture = HostPicture(values[IconElementContract.icon], dark: false).flatMap(GTKPictures.found)
                // A button's words are its face, always written.
                let shown = TextAndIconArithmetic.shown(
                    values[TextAndIconElementContract.shows], hasText: true, hasPicture: picture != nil, onABar: false)
                view.setPicture(
                    shown.icon ? picture : nil, side: .standing(values[IconPlacementElementContract.iconSide]),
                    spacing: values[IconPlacementElementContract.iconSpacing], size: values[IconPlacementElementContract.iconSize],
                    aspect: values[ContentModeElementContract.contentMode] ?? .fit, showsWords: shown.text)
            }
            button.property(LineBreakElementContract.lineBreak) { view, lineBreak in view.setLineBreak(lineBreak) }
            // GTK's own shortcut - the one stated, else the role's - and the role's look, libadwaita's classes for the
            // suggested action and a destructive one.
            button.applies(ShortcutElementContract.keyboardShortcut, ButtonContract.role) { view, values in
                let role = values[ButtonContract.role]
                view.setShortcut(KeyboardShortcuts.pressing(stated: values[ShortcutElementContract.keyboardShortcut], role: role))
                view.setRole(role)
            }
            button.property(EnabledElementContract.isEnabled) { view, enabled in
                view.setEnabled(enabled ?? true)
            }
            // Its form is read as it is made, and its address is the host layer's to open as it is chosen.
            button.property(ButtonContract.kind) { _, _ in }
            button.property(ButtonContract.address) { _, _ in }
            button.declares(ClickElementContract.clicked)
            button.declares(PressElementContract.pressed)
            button.declares(PressElementContract.released)
        })
    }
}
