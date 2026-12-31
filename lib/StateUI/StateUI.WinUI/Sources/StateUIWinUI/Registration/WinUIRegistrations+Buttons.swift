// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WinUIRegistrations {
    /// A Button: its caption, its picture and its look, whether it takes a press, the press, its release and the click.
    static func buttons(_ registry: Registry<WinUIView>) {
        registry.add(ButtonContract.self, create: { reports in
            // A button holding a menu is made as it opens it from the first.
            let button = WinUIButtonView(
                kind: ButtonForm.made(reports.made),
                menu: ButtonMenu.opening(made: reports.made), showsArrow: ButtonMenu.showsArrow(made: reports.made),
                holdsContent: ControlContent.shows(made: reports.made))
            button.onClicked = { reports.raise(ClickElementContract.clicked) }
            button.onPressed = { reports.raise(PressElementContract.pressed) }
            button.onReleased = { reports.raise(PressElementContract.released) }
            return button
        }, members: { button in
            // A button showing content shows none of its words: their look stays unwritten, or its content wears it.
            button.applies(TextMembers.members) { view, values in
                applyText(view, values, dressesWords: view.contentLayout == nil)
            }
            button.applies(LetterSpacingElementContract.letterSpacing, FontElementContract.fontSize) { view, values in
                guard view.contentLayout == nil else { return }
                view.setLetterSpacing(values[LetterSpacingElementContract.letterSpacing] ?? 0,
                    size: values[FontElementContract.fontSize])
            }
            button.applies(
                BackgroundElementContract.background, BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth) { view, values in
                view.setLook(
                    background: HostMaterial(values[BackgroundElementContract.background]?.memberValue).painted,
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    lineWidth: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            button.applies(
                IconElementContract.icon, IconPlacementElementContract.iconSide, IconPlacementElementContract.iconSpacing, IconPlacementElementContract.iconSize,
                ContentModeElementContract.contentMode, TextAndIconElementContract.shows) { view, values in
                // A picture the host finds none of stands nowhere: the words stand in its place.
                let picture = HostPicture(values[IconElementContract.icon], dark: false).flatMap(WinUIPictures.found)
                // A button's words are its face, always written.
                let shown = TextAndIconArithmetic.shown(
                    values[TextAndIconElementContract.shows], hasText: true, hasPicture: picture != nil, onABar: false)
                view.setIcon(
                    shown.icon ? WinUIPictures.lines(picture) : [], side: .standing(values[IconPlacementElementContract.iconSide]),
                    spacing: values[IconPlacementElementContract.iconSpacing], size: values[IconPlacementElementContract.iconSize],
                    aspect: values[ContentModeElementContract.contentMode] ?? .fit, showsWords: shown.text)
            }
            button.property(LineBreakElementContract.lineBreak) { view, lineBreak in view.setLineBreak(lineBreak) }
            // WinUI's own accelerator - the one stated, else the role's - pressing the button while its window is in
            // front, and the role's look: the accent style for the main action, a destructive one's words in the
            // theme's critical color where the tree colors them not.
            button.applies(
                ShortcutElementContract.keyboardShortcut, ButtonContract.role,
                TextColorElementContract.textColor) { view, values in
                let role = values[ButtonContract.role]
                view.setShortcut(KeyboardShortcuts.pressing(stated: values[ShortcutElementContract.keyboardShortcut], role: role))
                view.setRole(role)
                view.setCritical(
                    view.contentLayout == nil
                        && ButtonRoleLook(role, fills: false, colorsWords: values[TextColorElementContract.textColor] != nil)
                            .wordsInCritical)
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
