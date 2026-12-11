// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WebRegistrations {
    /// A Text and a Button: their words in their case, their font and color and the room around them; a text's
    /// lines, alignment, spacing and decorations; a button's picture, its lines, its spacing, its box, whether it
    /// takes a click, the press, its release and the click.
    static func words(_ registry: Registry<WebDOMView>) {
        registry.add(TextContract.self, create: { _ in WebTextView() }) { text in
            text.applies(TextMembers.members) { view, values in applyWords(view, values) }
            text.applies(LineBreakElementContract.lineBreak, TextContract.maximumLines) { view, values in
                view.setLines(breaking: values[LineBreakElementContract.lineBreak] ?? .wordWrap, maximum: values[TextContract.maximumLines])
            }
            text.property(TextAlignmentElementContract.horizontalTextAlignment) { view, alignment in
                view.setAlignment(horizontal: alignment ?? .start)
            }
            text.property(TextContract.verticalTextAlignment) { view, alignment in
                view.setAlignment(vertical: alignment ?? .start)
            }
            text.property(TextContract.isSelectable) { view, selectable in view.isSelectable = selectable ?? false }
            text.applies(
                LetterSpacingElementContract.letterSpacing, LineHeightElementContract.lineHeight,
                TextDecorationsElementContract.textDecorations) { view, values in
                var look = TextLook()
                look.letterSpacing = values[LetterSpacingElementContract.letterSpacing] ?? 0
                look.lineHeight = values[LineHeightElementContract.lineHeight]
                look.decorations = values[TextDecorationsElementContract.textDecorations] ?? []
                view.setSpacing(look)
            }
        }

        registry.add(ButtonContract.self, create: { reports in
            let button = WebButtonView(
                kind: ButtonForm.made(reports.made),
                anchors: ButtonForm.holdsAddress(made: reports.made),
                split: ButtonMenu.opening(made: reports.made) == .arrow, holdsContent: ControlContent.shows(made: reports.made))
            button.onClicked = { reports.raise(ClickElementContract.clicked) }
            button.listenForHolding(
                pressed: { reports.raise(PressElementContract.pressed) }, released: { reports.raise(PressElementContract.released) })
            return button
        }, members: { button in
            button.applies(TextMembers.members) { view, values in applyWords(view, values) }
            button.applies(
                IconElementContract.icon, IconPlacementElementContract.iconSide, IconPlacementElementContract.iconSpacing, IconPlacementElementContract.iconSize,
                ContentModeElementContract.contentMode, TextAndIconElementContract.shows) { view, values in
                // A button's words are its face, always written.
                let shown = TextAndIconArithmetic.shown(
                    values[TextAndIconElementContract.shows], hasText: true,
                    hasPicture: HostPicture(values[IconElementContract.icon], dark: false) != nil, onABar: false)
                view.setIcon(
                    shown.icon ? values[IconElementContract.icon] : nil, side: values[IconPlacementElementContract.iconSide] ?? .start,
                    spacing: values[IconPlacementElementContract.iconSpacing], size: values[IconPlacementElementContract.iconSize],
                    aspect: values[ContentModeElementContract.contentMode] ?? .fit, showsWords: shown.text)
            }
            button.property(LineBreakElementContract.lineBreak) { view, lineBreak in view.setLines(lineBreak) }
            button.property(LetterSpacingElementContract.letterSpacing) { view, spacing in
                view.style("letter-spacing", WebCSS.letterSpacing(spacing ?? 0))
            }
            button.applies(
                BackgroundElementContract.background, BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth) { view, values in
                view.setBox(
                    fill: values[BackgroundElementContract.background]?.memberValue,
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    lineWidth: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            button.property(EnabledElementContract.isEnabled) { view, enabled in view.setEnabled(enabled ?? true) }
            // Its form is read as it is made; its address is the page's own, opened by the host layer as it is chosen.
            button.property(ButtonContract.kind) { _, _ in }
            button.property(ButtonContract.address) { view, address in view.setAddress(address) }
            // The page holds a shortcut on no control - the one stated, else the role's: the window's keys reach it,
            // and assistive technology is told. The role is the document's own for the main action, a submit, and
            // the page's look for each.
            button.applies(ShortcutElementContract.keyboardShortcut, ButtonContract.role) { view, values in
                let role = values[ButtonContract.role]
                let shortcut = KeyboardShortcuts.pressing(stated: values[ShortcutElementContract.keyboardShortcut], role: role)
                view.setShortcut(shortcut.map { WebShortcuts.spelled($0, onApple: WebRelay.onApple) })
                view.setSubmits(role == .primary)
                view.attribute("data-role", role.flatMap { role in
                    switch role {
                    case .primary: "primary"
                    case .cancel: "cancel"
                    case .destructive: "destructive"
                    case .normal: nil
                    }
                })
            }
            button.declares(ClickElementContract.clicked)
            button.declares(PressElementContract.pressed)
            button.declares(PressElementContract.released)
        })
    }

    /// Puts the text tiers' members (`TextMembers`) on a view showing words.
    static func applyWords<Realized: ElementContract>(_ view: some WebWordsView, _ values: ElementValues<Realized>) {
        if let words = TextMembers.words(values) { view.setText(words) }
        if let look = TextMembers.look(values) { view.setLook(look) }
        if values.changed(PaddingElementContract.padding) { view.setPadding(values[PaddingElementContract.padding]) }
    }
}
